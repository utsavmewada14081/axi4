`uvm_analysis_imp_decl(_wr);
`uvm_analysis_imp_decl(_rd);

class axi4_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(axi4_scoreboard)
    
	uvm_analysis_imp_rd #(axi4_transaction, axi4_scoreboard) rd_ap_imp;
    uvm_analysis_imp_wr #(axi4_transaction, axi4_scoreboard) wr_ap_imp;

    int unsigned wr_checked, rd_checked, data_mismatches;
	int unsigned resp_checked, resp_mismatches;
    
	axi4_config       cfg;
    axi4_excl_monitor excl;
    bit [7:0]         mem[bit [31:0]];
	
	function new(string name, uvm_component parent);
	    super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
	    super.build_phase(phase);
		if (!uvm_config_db#(axi4_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("SB", "axi4_config not set")
        excl = new();
	    wr_ap_imp = new("wr_ap_imp", this);
	    rd_ap_imp = new("rd_ap_imp", this);
    endfunction

     function void check_resp(axi4_transaction tr, axi4_resp_e got, axi4_resp_e exp,
                             bit exact, int beat);
        bit ok;
        resp_checked++;
        ok = (got == exp) ||
             (!exact && cfg.slave_error_inject_enable && got == AXI4_SLVERR);
        if (!ok) begin
            resp_mismatches++;
            `uvm_error("SB", $sformatf("response mismatch (beat %0d): expected %s got %s  [%s]",
                                       beat, exp.name(), got.name(), tr.convert2string()))
        end
    endfunction

    virtual function void write_wr(axi4_transaction tr);
        bit [31:0] lo, hi, a;
        bit [7:0]  mask;
        bit        denied, excl_path, store, exact, violating;
        axi4_resp_e exp;

        wr_checked++;
        violating = (tr.classify() != VIOL_NONE);
        tr.byte_range(lo, hi);
        denied    = cfg.slave_check_prot && !axi4_prot_allowed(tr.addr, tr.prot);
        excl_path = tr.lock && cfg.slave_supports_excl && !denied;
        exact     = 1;

        if (denied) begin
            exp = AXI4_SLVERR;  store = 0;
        end else if (excl_path) begin
            store = excl.excl_write(tr.id, lo, hi);
            exp   = store ? AXI4_EXOKAY : AXI4_OKAY;
        end else begin
            store = 1;  exact = 0;
            excl.normal_write(lo, hi);
            exp   = AXI4_OKAY;
        end

        if (store) begin
            for (int i = 0; i <= tr.len; i++) begin
                mask = tr.lane_mask(i);
                for (int l = 0; l < axi4_transaction::bus_bytes; l++)
                    if (mask[l] && tr.wstrb[i][l]) begin
                        a = tr.lane_byte_addr(i, l);
                        mem[a] = tr.wdata[i][l*8 +: 8];
                    end
            end
        end

        if (!violating && tr.resp.size() > 0) check_resp(tr, tr.resp[0], exp, exact, 0);
    endfunction

    virtual function void write_rd(axi4_transaction tr);
        bit [31:0] lo, hi, a;
        bit [7:0]  mask, expected, actual;
        bit        denied, excl_path, exact, violating;
        axi4_resp_e exp;

        rd_checked++;
        violating = (tr.classify() != VIOL_NONE);
        tr.byte_range(lo, hi);
        denied    = cfg.slave_check_prot && !axi4_prot_allowed(tr.addr, tr.prot);
        excl_path = tr.lock && cfg.slave_supports_excl && !denied;
        if (excl_path) excl.excl_read(tr.id, lo, hi);

        exp   = denied ? AXI4_SLVERR : (excl_path ? AXI4_EXOKAY : AXI4_OKAY);
        exact = denied || excl_path;

        for (int i = 0; i <= tr.len; i++) begin
            if (!violating && tr.resp.size() > i) check_resp(tr, tr.resp[i], exp, exact, i);

            // data is only meaningful for beats the slave actually served
            if (!denied && tr.resp.size() > i && tr.resp[i] != AXI4_SLVERR) begin
                mask = tr.lane_mask(i);
                for (int l = 0; l < axi4_transaction::bus_bytes; l++) begin
                    if (mask[l]) begin
                        a        = tr.lane_byte_addr(i, l);
                        expected = mem.exists(a) ? mem[a] : 8'h00;
                        actual   = tr.rdata[i][l*8 +: 8];
                        if (expected !== actual) begin
                            data_mismatches++;
                            `uvm_error("SB", $sformatf(
                                "Read data mismatch @0x%08h (beat %0d lane %0d): expected=%02h actual=%02h",
                                a, i, l, expected, actual))
                        end
                    end
                end
            end
        end
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("SB", $sformatf(
            "writes=%0d reads=%0d data_mismatches=%0d responses_checked=%0d response_mismatches=%0d",
            wr_checked, rd_checked, data_mismatches, resp_checked, resp_mismatches), UVM_LOW)
    endfunction
endclass