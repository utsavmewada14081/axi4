//=============================================================================
// axi4_stress_seq.sv
// axi4_backpressure_seq and axi4_random_latency_seq are single-direction --
// they're started directly on the relevant real sequencer by the test
// (sequencer for writes, rd_sequencer for reads -- see axi4_test_lib.sv).
// axi4_concurrent_rw_seq is a virtual sequence (like axi4_smoke_seq) since
// it drives both directions at once.
//=============================================================================
class axi4_backpressure_seq extends axi4_base_seq;
    `uvm_object_utils(axi4_backpressure_seq)
    int unsigned num_txns = 100;

    function new(string name = "axi4_backpressure_seq");
        super.new(name);
    endfunction

    // Start this on env.agent.sequencer (write-only). Relies on
    // cfg.backpressure_enable=1 with wide bready/rready delay ranges,
    // set by axi4_stress_backpressure_test before starting.
    task body();
        repeat (num_txns) begin
            axi4_transaction tr = make_txn(AXI4_WRITE);
            start_item(tr); finish_item(tr);
        end
    endtask
endclass

class axi4_random_latency_seq extends axi4_base_seq;
    `uvm_object_utils(axi4_random_latency_seq)
    int unsigned num_txns = 100;

    function new(string name = "axi4_random_latency_seq");
        super.new(name);
    endfunction

    // Start this on env.agent.rd_sequencer (read-only).
    task body();
        repeat (num_txns) begin
            axi4_transaction tr = make_txn(AXI4_READ);
            start_item(tr); finish_item(tr);
        end
    endtask
endclass

class axi4_concurrent_rw_seq extends uvm_sequence #(axi4_transaction);
    `uvm_object_utils(axi4_concurrent_rw_seq)
    `uvm_declare_p_sequencer(axi4_virtual_sequencer)

    int unsigned num_txns = 100;

    function new(string name = "axi4_concurrent_rw_seq");
        super.new(name);
    endfunction

    protected function axi4_transaction make_txn(axi4_dir_e dir);
        axi4_transaction tr = axi4_transaction::type_id::create("tr");
        void'(tr.randomize() with { dir == local::dir; inject_violation == VIOL_NONE; });
        return tr;
    endfunction

    // Start this on env.agent.vseqr. The write loop and read loop run as
    // independent forked processes, each targeting its own real sequencer,
    // so writes and reads are genuinely concurrent -- neither loop can
    // block or steal an item from the other.
    task body();
        fork
            repeat (num_txns) begin
                axi4_transaction tr = make_txn(AXI4_WRITE);
                start_item(tr, -1, p_sequencer.wr_sequencer);
                finish_item(tr);
            end
            repeat (num_txns) begin
                axi4_transaction tr = make_txn(AXI4_READ);
                start_item(tr, -1, p_sequencer.rd_sequencer);
                finish_item(tr);
            end
        join
    endtask
endclass
