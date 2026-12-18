//=============================================================================
// axi4_attr_seq.sv
// Directed + constrained-random sequences for AxCACHE / AxPROT / AxLOCK /
// AxQOS / AxREGION. All are VIRTUAL sequences (start them on
// env.agent.vseqr): a read-back or an exclusive pair needs both channels in a
// defined order, and each send() completes (finish_item returns after
// item_done) before the next item starts.
// Expected results come from the scoreboard's model, not from these
// sequences, so a scenario that does not play out exactly as intended (e.g. a
// stale reservation) is still checked correctly.
//=============================================================================

class axi4_vseq_base extends uvm_sequence #(axi4_transaction);
    `uvm_object_utils(axi4_vseq_base)
    `uvm_declare_p_sequencer(axi4_virtual_sequencer)

    function new(string name = "axi4_vseq_base");
        super.new(name);
    endfunction

    function axi4_transaction new_item();
        return axi4_transaction::type_id::create("tr");
    endfunction

    // send on the sequencer that matches the item's direction
    task send(axi4_transaction tr);
        uvm_sequencer_base s = (tr.dir == AXI4_WRITE) ? p_sequencer.wr_sequencer
                                                      : p_sequencer.rd_sequencer;
        start_item(tr, -1, s);
        finish_item(tr);
    endtask
endclass

class axi4_raw_seq extends axi4_vseq_base;      // axi4_vseq_base is in axi4_attr_seq.sv
    `uvm_object_utils(axi4_raw_seq)

    int unsigned iterations = 200;

    function new(string name = "axi4_raw_seq");
        super.new(name);
    endfunction

    task body();
        axi4_transaction w, r;
        repeat (iterations) begin
            bit [31:0]   a;
            bit [7:0]    l;
            bit [2:0]    sz;
            axi4_burst_e bu;

            w = new_item();
            if (!w.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b0; })
                `uvm_fatal(get_type_name(), "write randomize failed")
            a = w.addr;  l = w.len;  sz = w.size;  bu = w.burst;
            send(w);                                  // returns after the B response

            r = new_item();
            if (!r.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b0;
                                      addr == local::a; len == local::l;
                                      size == local::sz; burst == local::bu; })
                `uvm_fatal(get_type_name(), "read randomize failed")
            send(r);
        end
    endtask
endclass

//-----------------------------------------------------------------------------
// AxCACHE: every legal encoding on both channels, read back to check the data
//-----------------------------------------------------------------------------
class axi4_cache_seq extends axi4_vseq_base;
    `uvm_object_utils(axi4_cache_seq)

    function new(string name = "axi4_cache_seq");
        super.new(name);
    endfunction

    task body();
        axi4_transaction w, r;
        for (int c = 0; c < 16; c++) begin
            bit [3:0]    cv = c;
            bit [31:0]   a;
            bit [7:0]    l;
            bit [2:0]    sz;
            axi4_burst_e bu;
            if (!axi4_cache_legal(cv)) continue;          // reserved encodings belong to the negative test

            w = new_item();
            if (!w.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE;
                                      lock == 1'b0; cache == local::cv; })
                `uvm_fatal(get_type_name(), "write randomize failed")
            a = w.addr;  l = w.len;  sz = w.size;  bu = w.burst;
            send(w);

            r = new_item();
            if (!r.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE;
                                      lock == 1'b0; cache == local::cv;
                                      addr == local::a; len == local::l;
                                      size == local::sz; burst == local::bu; })
                `uvm_fatal(get_type_name(), "read randomize failed")
            send(r);
        end
    endtask
endclass

//-----------------------------------------------------------------------------
// AxPROT x region: every PROT value against every region.
//   write(p) and read(p) are given the SAME PROT, so both are accepted or
//   both answered SLVERR; a third read with a PROT the region accepts then
//   proves a denied write left memory untouched and an accepted one stored it.
//-----------------------------------------------------------------------------
class axi4_prot_seq extends axi4_vseq_base;
    `uvm_object_utils(axi4_prot_seq)

    function new(string name = "axi4_prot_seq");
        super.new(name);
    endfunction

    task body();
        axi4_transaction w, r1, r2;
        for (int rg = 0; rg < 4; rg++)
            for (int p = 0; p < 8; p++) begin
                bit [1:0]    rgv = rg;
                bit [2:0]    pv  = p;
                bit [31:0]   a;
                bit [7:0]    l;
                bit [2:0]    sz;
                axi4_burst_e bu;

                w = new_item();
                w.prot_free = 1;                                    // keep the PROT even if the region rejects it
                if (!w.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b0;
                                          addr[31:30] == local::rgv; prot == local::pv; })
                    `uvm_fatal(get_type_name(), "write randomize failed")
                a = w.addr;  l = w.len;  sz = w.size;  bu = w.burst;
                send(w);

                r1 = new_item();
                r1.prot_free = 1;
                if (!r1.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b0;
                                           addr == local::a; len == local::l; size == local::sz;
                                           burst == local::bu; prot == local::pv; })
                    `uvm_fatal(get_type_name(), "read randomize failed")
                send(r1);

                r2 = new_item();                                     // prot_free = 0: PROT made acceptable
                if (!r2.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b0;
                                           addr == local::a; len == local::l; size == local::sz;
                                           burst == local::bu; })
                    `uvm_fatal(get_type_name(), "read-back randomize failed")
                send(r2);
            end
    endtask
endclass

//-----------------------------------------------------------------------------
// AxLOCK: exclusive scenarios
//   A  load-exclusive then store-exclusive, same ID/range   -> EXOKAY, EXOKAY, data stored
//   B  load-exclusive, normal write over it, store-exclusive -> store fails: OKAY, memory unchanged
//   C  store-exclusive with no load                          -> OKAY
//   D  load-exclusive (ID x), store-exclusive from another ID -> OKAY
//-----------------------------------------------------------------------------
class axi4_excl_seq extends axi4_vseq_base;
    `uvm_object_utils(axi4_excl_seq)

    int unsigned iterations = 20;

    function new(string name = "axi4_excl_seq");
        super.new(name);
    endfunction

    task body();
        axi4_transaction xr, xw, nw, rb;
        repeat (iterations) begin
            bit [3:0]  xid, ca;
            bit [31:0] a;
            bit [7:0]  l;
            bit [2:0]  sz, pr;

            //---------------- A: successful pair ----------------
            xr = new_item();
            if (!xr.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b1; })
                `uvm_fatal(get_type_name(), "A: load-exclusive randomize failed")
            xid = xr.id;  a = xr.addr;  l = xr.len;  sz = xr.size;  ca = xr.cache;  pr = xr.prot;
            send(xr);

            xw = new_item();
            if (!xw.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b1;
                                       id == local::xid; addr == local::a; len == local::l; size == local::sz;
                                       cache == local::ca; prot == local::pr; })
                `uvm_fatal(get_type_name(), "A: store-exclusive randomize failed")
            send(xw);

            rb = new_item();
            if (!rb.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b0;
                                       addr == local::a; len == local::l; size == local::sz;
                                       burst == AXI4_INCR; })
                `uvm_fatal(get_type_name(), "A: read-back randomize failed")
            send(rb);

            //---------------- B: reservation killed by a normal write ----------------
            xr = new_item();
            if (!xr.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b1; })
                `uvm_fatal(get_type_name(), "B: load-exclusive randomize failed")
            xid = xr.id;  a = xr.addr;  l = xr.len;  sz = xr.size;  ca = xr.cache;  pr = xr.prot;
            send(xr);

            nw = new_item();
            if (!nw.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b0;
                                       addr == local::a; len == local::l; size == local::sz;
                                       burst == AXI4_INCR; })
                `uvm_fatal(get_type_name(), "B: normal write randomize failed")
            send(nw);

            xw = new_item();
            if (!xw.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b1;
                                       id == local::xid; addr == local::a; len == local::l; size == local::sz;
                                       cache == local::ca; prot == local::pr; })
                `uvm_fatal(get_type_name(), "B: store-exclusive randomize failed")
            send(xw);                                           // expected OKAY, memory keeps the normal write's data

            rb = new_item();
            if (!rb.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b0;
                                       addr == local::a; len == local::l; size == local::sz;
                                       burst == AXI4_INCR; })
                `uvm_fatal(get_type_name(), "B: read-back randomize failed")
            send(rb);

            //---------------- C: store-exclusive without a load ----------------
            xw = new_item();
            if (!xw.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b1; })
                `uvm_fatal(get_type_name(), "C: store-exclusive randomize failed")
            send(xw);

            //---------------- D: store-exclusive from a different ID ----------------
            xr = new_item();
            if (!xr.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b1; })
                `uvm_fatal(get_type_name(), "D: load-exclusive randomize failed")
            xid = xr.id;  a = xr.addr;  l = xr.len;  sz = xr.size;  ca = xr.cache;  pr = xr.prot;
            send(xr);

            xw = new_item();
            if (!xw.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b1;
                                       id != local::xid; addr == local::a; len == local::l; size == local::sz;
                                       cache == local::ca; prot == local::pr; })
                `uvm_fatal(get_type_name(), "D: store-exclusive randomize failed")
            send(xw);
        end
    endtask
endclass

//-----------------------------------------------------------------------------
// AxQOS: all 16 values on both channels
//-----------------------------------------------------------------------------
class axi4_qos_seq extends axi4_vseq_base;
    `uvm_object_utils(axi4_qos_seq)

    function new(string name = "axi4_qos_seq");
        super.new(name);
    endfunction

    task body();
        axi4_transaction t;
        for (int q = 0; q < 16; q++)
            for (int d = 0; d < 2; d++) begin
                bit [3:0]   qv = q;
                axi4_dir_e  dv = d ? AXI4_READ : AXI4_WRITE;
                t = new_item();
                if (!t.randomize() with { dir == local::dv; inject_violation == VIOL_NONE; qos == local::qv; })
                    `uvm_fatal(get_type_name(), "randomize failed")
                send(t);
            end
    endtask
endclass

//-----------------------------------------------------------------------------
// AxREGION: addresses in every region, write then read back
//-----------------------------------------------------------------------------
class axi4_region_seq extends axi4_vseq_base;
    `uvm_object_utils(axi4_region_seq)

    int unsigned per_region = 3;

    function new(string name = "axi4_region_seq");
        super.new(name);
    endfunction

    task body();
        axi4_transaction w, r;
        for (int rg = 0; rg < 4; rg++)
            repeat (per_region) begin
                bit [1:0]    rgv = rg;
                bit [31:0]   a;
                bit [7:0]    l;
                bit [2:0]    sz;
                axi4_burst_e bu;

                w = new_item();
                if (!w.randomize() with { dir == AXI4_WRITE; inject_violation == VIOL_NONE; lock == 1'b0;
                                          addr[31:30] == local::rgv; })
                    `uvm_fatal(get_type_name(), "write randomize failed")
                a = w.addr;  l = w.len;  sz = w.size;  bu = w.burst;
                send(w);

                r = new_item();
                if (!r.randomize() with { dir == AXI4_READ; inject_violation == VIOL_NONE; lock == 1'b0;
                                          addr == local::a; len == local::l; size == local::sz;
                                          burst == local::bu; })
                    `uvm_fatal(get_type_name(), "read randomize failed")
                send(r);
            end
    endtask
endclass