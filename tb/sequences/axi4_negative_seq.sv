class axi4_negative_base_seq extends axi4_base_seq;
    `uvm_object_utils(axi4_negative_base_seq)
    axi4_violation_e target_violation = VIOL_NONE;

    function new(string name = "axi4_negative_base_seq");
        super.new(name);
    endfunction

    task body();
        axi4_transaction tr = axi4_transaction::type_id::create("tr");
        if (!tr.randomize() with {
            dir == AXI4_WRITE;
            inject_violation == local::target_violation;
        })
            `uvm_fatal(get_type_name(), $sformatf("randomize failed for %s", target_violation.name()))
        start_item(tr);
        finish_item(tr);
    endtask
endclass

class axi4_negative_4kb_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_4kb_seq)
    function new(string name = "axi4_negative_4kb_seq");
        super.new(name);
        target_violation = VIOL_4KB_CROSS;
    endfunction
endclass

class axi4_negative_wrap_len_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_wrap_len_seq)
    function new(string name = "axi4_negative_wrap_len_seq");
        super.new(name);
        target_violation = VIOL_WRAP_BAD_LEN;
    endfunction
endclass

class axi4_negative_size_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_size_seq)
    function new(string name = "axi4_negative_size_seq");
        super.new(name);
        target_violation = VIOL_SIZE_TOO_LARGE;
    endfunction
endclass

class axi4_negative_wlast_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_wlast_seq)
    function new(string name = "axi4_negative_wlast_seq");
        super.new(name);
        target_violation = VIOL_WLAST_EARLY;
    endfunction
endclass

class axi4_negative_valid_drop_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_valid_drop_seq)
    function new(string name = "axi4_negative_valid_drop_seq");
        super.new(name);
        target_violation = VIOL_VALID_DROP;
    endfunction
endclass

class axi4_negative_cache_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_cache_seq)
    function new(string name = "axi4_negative_cache_seq");
        super.new(name);
        target_violation = VIOL_CACHE_RESERVED;
    endfunction
endclass

class axi4_negative_excl_align_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_excl_align_seq)
    function new(string name = "axi4_negative_excl_align_seq");
        super.new(name);
        target_violation = VIOL_EXCL_ALIGN;
    endfunction
endclass

class axi4_negative_excl_len_seq extends axi4_negative_base_seq;
    `uvm_object_utils(axi4_negative_excl_len_seq)
    function new(string name = "axi4_negative_excl_len_seq");
        super.new(name);
        target_violation = VIOL_EXCL_LEN;
    endfunction
endclass

class axi4_negative_all_seq extends axi4_base_seq;
    `uvm_object_utils(axi4_negative_all_seq)

    function new(string name = "axi4_negative_all_seq");
        super.new(name);
    endfunction

    task body();
        axi4_violation_e cats[] = '{VIOL_4KB_CROSS, VIOL_WRAP_BAD_LEN,
                                     VIOL_SIZE_TOO_LARGE, VIOL_WLAST_EARLY,
                                     VIOL_VALID_DROP, VIOL_CACHE_RESERVED,
                                     VIOL_EXCL_ALIGN, VIOL_EXCL_LEN};
        foreach (cats[i]) begin
            axi4_negative_base_seq seq = axi4_negative_base_seq::type_id::create("seq");
            seq.target_violation = cats[i];
            seq.start(m_sequencer);
        end
    endtask
endclass
