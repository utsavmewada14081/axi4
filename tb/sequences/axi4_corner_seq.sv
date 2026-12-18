class axi4_alignment_seq extends axi4_base_seq;
    `uvm_object_utils(axi4_alignment_seq)
    int unsigned num_txns = 60;

    function new(string name = "axi4_alignment_seq");
        super.new(name);
    endfunction

    task body();
        repeat (num_txns) begin
            axi4_transaction tr = axi4_transaction::type_id::create("tr");
            void'(tr.randomize() with {
                dir == AXI4_WRITE;
                inject_violation == VIOL_NONE;
                burst != AXI4_WRAP;                       // legal WRAP must start aligned
                size > 0;                                 // a 1-byte transfer can't be unaligned
                (addr & ((1 << size) - 1)) != 0;          // unaligned to the TRANSFER size
            });
            start_item(tr); finish_item(tr);
        end
    endtask
endclass

class axi4_4kb_boundary_seq extends axi4_base_seq;
    `uvm_object_utils(axi4_4kb_boundary_seq)
    int unsigned num_txns = 40;

    function new(string name = "axi4_4kb_boundary_seq");
        super.new(name);
    endfunction

    task body();
        repeat (num_txns) begin
            axi4_transaction tr = axi4_transaction::type_id::create("tr");
            void'(tr.randomize() with {
                dir == AXI4_WRITE;
                inject_violation == VIOL_NONE;
                burst == AXI4_INCR;
                addr[11:0] inside {[12'hF00 : 12'hFFF]};
            });
            start_item(tr); finish_item(tr);
        end
    endtask
endclass

class axi4_max_burst_outstanding_seq extends axi4_base_seq;
    `uvm_object_utils(axi4_max_burst_outstanding_seq)
    int unsigned num_txns = 30;

    function new(string name = "axi4_max_burst_outstanding_seq");
        super.new(name);
    endfunction

    task body();
        repeat (num_txns) begin
            axi4_transaction tr = axi4_transaction::type_id::create("tr");
            void'(tr.randomize() with {
                dir == AXI4_WRITE;
                inject_violation == VIOL_NONE;
                burst == AXI4_INCR;
                len == 255;
            });
            start_item(tr); finish_item(tr);
        end
    endtask
endclass
