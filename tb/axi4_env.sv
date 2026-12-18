class axi4_env extends uvm_env;
	`uvm_component_utils(axi4_env)

	function new(string name, uvm_component parent);
		super.new(name, parent);
	endfunction

	axi4_master_agent m_agent;
	axi4_scoreboard m_scoreboard;
	axi4_slave_agent slave_agent;
	axi4_config cfg;
	axi4_coverage coverage;

	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
		if (!uvm_config_db#(axi4_config)::get(this, "", "cfg", cfg)) `uvm_fatal("ENV", "axi4_config not set")
		m_agent = axi4_master_agent::type_id::create("m_agent", this);
		m_scoreboard = axi4_scoreboard::type_id::create("m_scoreboard", this);
		uvm_config_db#(axi4_config)::set(this, "m_scoreboard", "cfg", cfg);
		uvm_config_db#(axi4_config)::set(this, "m_agent",    "cfg", cfg);
		slave_agent = axi4_slave_agent::type_id::create("slave_agent", this);
		uvm_config_db#(axi4_config)::set(this, "slave_agent", "cfg", cfg);
		coverage = axi4_coverage::type_id::create("coverage", this);
		uvm_config_db#(axi4_config)::set(this, "coverage", "cfg", cfg);
	endfunction

	virtual function void connect_phase(uvm_phase phase);
		super.connect_phase(phase);
		m_agent.m_monitor.wr_ap.connect(m_scoreboard.wr_ap_imp);
		m_agent.m_monitor.rd_ap.connect(m_scoreboard.rd_ap_imp);
		m_agent.m_monitor.wr_ap.connect(coverage.wr_imp);
		m_agent.m_monitor.rd_ap.connect(coverage.rd_imp);
	endfunction
endclass
