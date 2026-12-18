//=============================================================================
// axi4_base_seq.sv
//=============================================================================
class axi4_base_seq extends uvm_sequence #(axi4_transaction);
    `uvm_object_utils(axi4_base_seq)

    function new(string name = "axi4_base_seq");
        super.new(name);
    endfunction

    virtual task body();
    endtask

    protected function axi4_transaction make_txn(axi4_dir_e dir);
        axi4_transaction tr = axi4_transaction::type_id::create("tr");
        void'(tr.randomize() with { dir == local::dir; inject_violation == VIOL_NONE; });
        return tr;
    endfunction
endclass

//=============================================================================
// axi4_smoke_seq.sv
// Core functionality (read/write, burst, ID, outstanding). This is a
// VIRTUAL sequence: it needs to send both write and read items, which
// (since each direction now has its own sequencer) means it must be
// started on the agent's virtual sequencer (env.agent.vseqr), not on
// env.agent.sequencer directly. It forks one loop per direction, each
// targeting its own real sequencer through p_sequencer.
//=============================================================================
class axi4_smoke_seq extends uvm_sequence #(axi4_transaction);
    `uvm_object_utils(axi4_smoke_seq)
    `uvm_declare_p_sequencer(axi4_virtual_sequencer)

    int unsigned num_wr = 25;
    int unsigned num_rd = 25;

    function new(string name = "axi4_smoke_seq");
        super.new(name);
    endfunction

    protected function axi4_transaction make_txn(axi4_dir_e dir);
        axi4_transaction tr = axi4_transaction::type_id::create("tr");
        void'(tr.randomize() with { dir == local::dir; inject_violation == VIOL_NONE; });
        return tr;
    endfunction

    task body();
        fork
            repeat (num_wr) begin
                axi4_transaction tr = make_txn(AXI4_WRITE);
                start_item(tr, -1, p_sequencer.wr_sequencer);
                finish_item(tr);
            end
            repeat (num_rd) begin
                axi4_transaction tr = make_txn(AXI4_READ);
                start_item(tr, -1, p_sequencer.rd_sequencer);
                finish_item(tr);
            end
        join
    endtask
endclass
