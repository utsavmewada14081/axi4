class axi4_virtual_sequencer extends uvm_sequencer;
    `uvm_component_utils(axi4_virtual_sequencer)

    uvm_sequencer #(axi4_transaction) wr_sequencer;
    uvm_sequencer #(axi4_transaction) rd_sequencer;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
endclass