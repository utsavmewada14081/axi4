class axi4_base_test extends uvm_test;
    `uvm_component_utils(axi4_base_test)

    axi4_env    env;
    axi4_config cfg;

    function new(string name = "axi4_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        cfg = axi4_config::type_id::create("cfg");
        if (!uvm_config_db#(virtual axi4_if)::get(this, "", "vif", cfg.vif))
            `uvm_fatal("TEST", "virtual axi4_if not set")
        configure(cfg);
        axi4_transaction::bus_bytes = cfg.data_width / 8;
        uvm_config_db#(axi4_config)::set(this, "env", "cfg", cfg);
        env = axi4_env::type_id::create("env", this);
    endfunction

    virtual function void configure(axi4_config c);
        c.is_active = UVM_ACTIVE;
    endfunction
endclass

//------------------------------------------------------------------ smoke
// Virtual sequence -- started on the virtual sequencer (vseqr), since it
// drives both write and read streams concurrently.
class axi4_smoke_test extends axi4_base_test;
    `uvm_component_utils(axi4_smoke_test)
    function new(string name = "axi4_smoke_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        axi4_smoke_seq seq = axi4_smoke_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass

class axi4_raw_test extends axi4_base_test;
    `uvm_component_utils(axi4_raw_test)
    function new(string name = "axi4_raw_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.has_dut = 0;
    endfunction

    task run_phase(uvm_phase phase);
        axi4_raw_seq seq = axi4_raw_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #100ns;
        phase.drop_objection(this);
    endtask
endclass

//------------------------------------------------------------ backpressure
// Write-only sequence -- started on the write sequencer directly.
class axi4_stress_backpressure_test extends axi4_base_test;
    `uvm_component_utils(axi4_stress_backpressure_test)
    function new(string name = "axi4_stress_backpressure_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.backpressure_enable = 1;
        c.bready_delay_min = 4;  c.bready_delay_max = 20;
        c.rready_delay_min = 4;  c.rready_delay_max = 20;
    endfunction

    task run_phase(uvm_phase phase);
        axi4_backpressure_seq seq = axi4_backpressure_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.wr_sequencer);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass

//---------------------------------------------------------- random latency
// Read-only sequence -- started on the read sequencer directly.
class axi4_stress_latency_test extends axi4_base_test;
    `uvm_component_utils(axi4_stress_latency_test)
    function new(string name = "axi4_stress_latency_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.random_latency_enable = 1;
        c.inter_txn_delay_min = 0; c.inter_txn_delay_max = 40;
    endfunction

    task run_phase(uvm_phase phase);
        axi4_random_latency_seq seq = axi4_random_latency_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.rd_sequencer);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass

//---------------------------------------------------------- concurrent r/w
// Virtual sequence -- started on the virtual sequencer (vseqr).
class axi4_concurrent_rw_test extends axi4_base_test;
    `uvm_component_utils(axi4_concurrent_rw_test)
    function new(string name = "axi4_concurrent_rw_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.concurrent_rw_enable = 1;
        c.max_outstanding_wr = 8;
        c.max_outstanding_rd = 8;
    endfunction

    task run_phase(uvm_phase phase);
        axi4_concurrent_rw_seq seq = axi4_concurrent_rw_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass

//----------------------------------------------------------------- corner
// All three below are write-only -- started on env.agent.sequencer.
class axi4_corner_alignment_test extends axi4_base_test;
    `uvm_component_utils(axi4_corner_alignment_test)
    function new(string name = "axi4_corner_alignment_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.allow_unaligned_addr = 1;
    endfunction

    task run_phase(uvm_phase phase);
        axi4_alignment_seq seq = axi4_alignment_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.wr_sequencer);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass

class axi4_corner_4kb_test extends axi4_base_test;
    `uvm_component_utils(axi4_corner_4kb_test)
    function new(string name = "axi4_corner_4kb_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        axi4_4kb_boundary_seq seq = axi4_4kb_boundary_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.wr_sequencer);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass

class axi4_corner_max_burst_test extends axi4_base_test;
    `uvm_component_utils(axi4_corner_max_burst_test)
    function new(string name = "axi4_corner_max_burst_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.allow_max_burst    = 1;
        c.max_outstanding_wr = 16;
        c.max_outstanding_rd = 16;
    endfunction

    task run_phase(uvm_phase phase);
        axi4_max_burst_outstanding_seq seq = axi4_max_burst_outstanding_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.wr_sequencer);
        #500ns;
        phase.drop_objection(this);
    endtask
endclass

//---------------------------------------------------------------- negative
// Write-only -- started on env.m_agent.sequencer.
class axi4_negative_test extends axi4_base_test;
    `uvm_component_utils(axi4_negative_test)
    function new(string name = "axi4_negative_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.negative_test_enable = 1;
    endfunction

    task run_phase(uvm_phase phase);
        axi4_negative_all_seq seq = axi4_negative_all_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.wr_sequencer);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass

//------------------------------------------------------- no-DUT smoke test
// Same smoke sequence as axi4_smoke_test, but sets has_dut = 0 so the env
// also builds a slave_agent -- run this against axi4_tb_top_no_dut.sv
// (scripts/files_no_dut.f) instead of the real-DUT top.
class axi4_smoke_no_dut_test extends axi4_smoke_test;
    `uvm_component_utils(axi4_smoke_no_dut_test)
    function new(string name = "axi4_smoke_no_dut_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.has_dut = 0;
    endfunction
endclass

//=============================================================================
// Attribute tests (AxCACHE / AxPROT / AxLOCK / AxQOS / AxREGION).
// Run against the no-DUT top: the slave agent implements the permission check,
// the exclusive monitor and the region check. With a real DUT, switch the
// slave_* attribute knobs in axi4_config to what the DUT implements.
//=============================================================================
class axi4_attr_base_test extends axi4_base_test;
    `uvm_component_utils(axi4_attr_base_test)
    function new(string name = "axi4_attr_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void configure(axi4_config c);
        super.configure(c);
        c.has_dut = 0;
    endfunction
endclass

class axi4_cache_test extends axi4_attr_base_test;
    `uvm_component_utils(axi4_cache_test)
    function new(string name = "axi4_cache_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        axi4_cache_seq seq = axi4_cache_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #100ns;
        phase.drop_objection(this);
    endtask
endclass

class axi4_prot_test extends axi4_attr_base_test;
    `uvm_component_utils(axi4_prot_test)
    function new(string name = "axi4_prot_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        axi4_prot_seq seq = axi4_prot_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #100ns;
        phase.drop_objection(this);
    endtask
endclass

class axi4_excl_test extends axi4_attr_base_test;
    `uvm_component_utils(axi4_excl_test)
    function new(string name = "axi4_excl_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        axi4_excl_seq seq = axi4_excl_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #100ns;
        phase.drop_objection(this);
    endtask
endclass

class axi4_qos_test extends axi4_attr_base_test;
    `uvm_component_utils(axi4_qos_test)
    function new(string name = "axi4_qos_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        axi4_qos_seq seq = axi4_qos_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #100ns;
        phase.drop_objection(this);
    endtask
endclass

class axi4_region_test extends axi4_attr_base_test;
    `uvm_component_utils(axi4_region_test)
    function new(string name = "axi4_region_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        axi4_region_seq seq = axi4_region_seq::type_id::create("seq");
        phase.raise_objection(this);
        seq.start(env.m_agent.vseqr);
        #100ns;
        phase.drop_objection(this);
    endtask
endclass

//=============================================================================
// Constraint self-check. Needs no DUT traffic: it only randomizes items.
// For every violation label it draws 500 items; transaction.post_randomize()
// raises a [TXN] UVM_ERROR whenever an item's label disagrees with what its
// fields classify as. PASS = no [TXN] errors, every label solved 500/500, and
// some legal (VIOL_NONE) exclusive items seen. Run this FIRST after any change
// to the constraints.
//=============================================================================
class axi4_label_sweep_test extends axi4_base_test;
    `uvm_component_utils(axi4_label_sweep_test)
    function new(string name = "axi4_label_sweep_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        axi4_violation_e labels[$] = '{VIOL_NONE, VIOL_4KB_CROSS, VIOL_WRAP_BAD_LEN,
                                       VIOL_SIZE_TOO_LARGE, VIOL_WLAST_EARLY, VIOL_VALID_DROP,
                                       VIOL_CACHE_RESERVED, VIOL_EXCL_ALIGN, VIOL_EXCL_LEN};
        phase.raise_objection(this);
        foreach (labels[i]) begin
            axi4_violation_e lab = labels[i];
            int unsigned solved = 0, legal_excl = 0;
            repeat (500) begin
                axi4_transaction t = axi4_transaction::type_id::create("t");
                if (t.randomize() with { inject_violation == local::lab; }) begin
                    solved++;
                    if (lab == VIOL_NONE && t.lock) legal_excl++;
                end
            end
            `uvm_info("SWEEP", $sformatf("%-22s solved %0d/500%s", lab.name(), solved,
                      (lab == VIOL_NONE) ? $sformatf("  legal exclusive items: %0d", legal_excl) : ""), UVM_LOW)
            if (solved != 500)
                `uvm_error("SWEEP", $sformatf("%s: constraints unsatisfiable for %0d of 500 draws",
                                              lab.name(), 500 - solved))
        end
        phase.drop_objection(this);
    endtask
endclass
