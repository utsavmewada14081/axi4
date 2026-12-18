//=============================================================================
// axi4_slave_driver.sv
// Reactive responder -- never calls start_item/finish_item, since a slave
// doesn't initiate anything. It just watches the request channels (via
// slv_cb, sampled) and drives the ready/response side (also via slv_cb,
// driven), servicing writes into an internal memory model and reads back
// out of it. This is what lets the VIP run "master vs. slave, no real DUT"
// for bring-up or VIP self-test.
//
// Architecturally this mirrors axi4_dummy_slave.sv's RTL behavior, but as
// a class-based UVM component so it's config-driven the same way the
// master driver is (ready delays, response codes, error injection) instead
// of being a fixed always-OKAY RTL stub.
//=============================================================================
class axi4_slave_driver extends uvm_component;
    `uvm_component_utils(axi4_slave_driver)

    virtual axi4_if vif;
    axi4_config cfg;

    bit [7:0] mem[bit [31:0]];
    axi4_excl_monitor excl;

    int unsigned prot_denied, excl_store_ok, excl_store_fail, excl_loads, region_mismatches;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        excl = new();
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axi4_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("SLVDRV", "axi4_config not set")
        vif = cfg.vif;
    endfunction

    task run_phase(uvm_phase phase);
        drive_idle_defaults();
        wait_reset_done();
        fork
            write_responder();
            read_responder();
        join
    endtask

    function bit [31:0] get_beat_addr(bit [31:0] start_addr, bit [7:0] len, bit [2:0] size, bit [1:0] burst_type, int beat_idx);
        int num_bytes;
        int burst_length;
        bit [31:0] aligned_addr;
        bit [31:0] wrap_boundary;
        bit [31:0] current_addr;

        num_bytes = 1<<size;
        burst_length = len + 1;
        aligned_addr = start_addr & ~(num_bytes - 1);
        if(beat_idx == 0) begin
            return aligned_addr;
        end

        case (burst_type)
            2'b00: begin
                current_addr = start_addr;
            end
            2'b01: begin
                current_addr = aligned_addr + (beat_idx*num_bytes);
            end
            2'b10: begin
                bit [31:0] wrap_mask = (num_bytes* burst_length) - 1;
                wrap_boundary = start_addr & ~wrap_mask;

                current_addr = aligned_addr + (beat_idx * num_bytes);

                if(current_addr >= (wrap_boundary + (num_bytes*burst_length))) begin
                    current_addr = current_addr - (num_bytes*burst_length);
                end
            end
            default: current_addr = start_addr;
        endcase

        return current_addr;
    endfunction

    task drive_idle_defaults();
        vif.slv_cb.awready <= 1'b0;
        vif.slv_cb.wready  <= 1'b0;
        vif.slv_cb.bvalid  <= 1'b0;
	    vif.slv_cb.bid <= '0;
        vif.slv_cb.bresp   <= 2'b00;
        vif.slv_cb.arready <= 1'b0;
        vif.slv_cb.rvalid  <= 1'b0;
        vif.slv_cb.rid     <= '0;
        vif.slv_cb.rdata   <= '0;
        vif.slv_cb.rresp   <= 2'b00;
        vif.slv_cb.rlast   <= 1'b0;
    endtask

    task wait_reset_done();
        @(posedge vif.rst_n);
        @(vif.slv_cb);
        `uvm_info("SLVDRV", "reset done, starting responders", UVM_LOW)
    endtask

    function void check_region(bit [31:0] addr, bit [3:0] region, string ch);
        if (cfg.slave_check_region && region != axi4_region_of(addr)) begin
            region_mismatches++;
            `uvm_error("SLVDRV", $sformatf("%s region %0d does not match the address map (%0d) for 0x%08h",
                                           ch, region, axi4_region_of(addr), addr))
        end
    endfunction

    //-------------------------------------------------------------------
    // Write responder: accept one AW beat, accept LEN+1 W beats writing
    // into mem[], then issue one B response.
    //-------------------------------------------------------------------
    task write_responder();
        forever begin
            bit [3:0] id, region;
            bit [31:0] addr, lo, hi;
            bit [7:0]  len, mask;
            bit [2:0]  size, prot;
            bit [1:0]  burst, resp;
            bit lock, denied, excl_path, do_store;
            int unsigned d, bpb;

            // ---- accept AW ----
            vif.slv_cb.awready <= 1'b0;
            if(cfg.slave_backpressure_enable) begin
                d = $urandom_range(cfg.awready_delay_max, cfg.awready_delay_min);
                repeat(d) @(vif.slv_cb);
            end
            vif.slv_cb.awready <= 1'b1;
            `uvm_info("SLVDRV", "waiting for AWVALID", UVM_LOW)
            do @(vif.slv_cb); while (!vif.slv_cb.awvalid);
	        id = vif.slv_cb.awid;
            addr  = vif.slv_cb.awaddr;
            len   = vif.slv_cb.awlen;
            size  = vif.slv_cb.awsize;
            burst = vif.slv_cb.awburst;
            lock   = vif.slv_cb.awlock;
            prot   = vif.slv_cb.awprot;
            region = vif.slv_cb.awregion;
            vif.slv_cb.awready <= 1'b0;

            axi4_burst_range(addr, len, size, burst, lo, hi);
            check_region(addr, region, "AW");
            denied    = cfg.slave_check_prot && !axi4_prot_allowed(addr, prot);
            excl_path = lock && cfg.slave_supports_excl && !denied;
            if (denied) begin
                resp = 2'b10;  do_store = 0;  prot_denied++;           // SLVERR, no write, no side effects
            end else if (excl_path) begin
                do_store = excl.excl_write(id, lo, hi);                // consumes the reservation either way
                resp     = do_store ? 2'b01 : 2'b00;                   // EXOKAY if stored, OKAY if not
                if (do_store) excl_store_ok++; else excl_store_fail++;
            end else begin
                do_store = 1;
                excl.normal_write(lo, hi);                             // any write kills overlapping reservations
                resp     = pick_resp();
            end

            // 1. Assert wready ONCE before the burst begins

            for (int i = 0; i <= len; i++) begin
                bit [31:0] current_beat_addr;

                vif.slv_cb.wready <= 1'b0; 
                if(cfg.slave_backpressure_enable) begin
                    d = $urandom_range(cfg.wready_delay_max, cfg.wready_delay_min);
                    repeat(d) @(vif.slv_cb);
                end
                
                vif.slv_cb.wready <= 1'b1; 
                // 2. Synchronous wait for valid data
                do @(vif.slv_cb); while (!vif.slv_cb.wvalid);
                
                if (do_store) begin
                    mask = axi4_transaction::calc_lane_mask(addr, len, size, burst, i);
                    for (int l = 0; l < axi4_transaction::bus_bytes; l++)
                        if (mask[l] && vif.slv_cb.wstrb[l])
                            mem[axi4_transaction::calc_lane_byte_addr(addr, len, size, burst, i, l)]
                                = vif.slv_cb.wdata[l*8 +: 8];
                end

                vif.slv_cb.wready <= 1'b0; 
            end

            // 5. De-assert wready immediately after the final beat
            vif.slv_cb.wready <= 1'b0;

            // ---- issue B ----
            if(cfg.slave_backpressure_enable) begin
            d = $urandom_range(cfg.bvalid_delay_max, cfg.bvalid_delay_min);
            repeat(d) @(vif.slv_cb);
            end

            vif.slv_cb.bid <= id;
            vif.slv_cb.bresp  <= pick_resp();
            `uvm_info("SLVDRV", $sformatf("write complete, issuing BRESP=%2b", vif.slv_cb.bresp), UVM_LOW)
            vif.slv_cb.bvalid <= 1'b1;
            do @(vif.slv_cb); while (!vif.slv_cb.bready);
            vif.slv_cb.bvalid <= 1'b0;
        end
    endtask

    //-------------------------------------------------------------------
    // Read responder: accept one AR beat, then drive LEN+1 R beats read
    // back out of mem[], asserting RLAST on the final beat.
    //-------------------------------------------------------------------
    task read_responder();
        forever begin
            bit [3:0]  id, region;
            bit [31:0] addr, lo, hi;
            bit [7:0]  len, mask;
            bit [2:0]  size, prot;
            bit [1:0]  burst, beat_resp;
            bit        lock, denied, excl_path;
            int unsigned d;

            vif.slv_cb.arready <= 1'b0;   
            if(cfg.slave_backpressure_enable) begin
                d = $urandom_range(cfg.arready_delay_max, cfg.arready_delay_min);
                repeat(d) @(vif.slv_cb);
            end
	    
            vif.slv_cb.arready <= 1'b1;
            do @(vif.slv_cb); while (!vif.slv_cb.arvalid);
            id     = vif.slv_cb.arid;
            addr   = vif.slv_cb.araddr;
            len    = vif.slv_cb.arlen;
            size   = vif.slv_cb.arsize;
            burst  = vif.slv_cb.arburst;
            lock   = vif.slv_cb.arlock;
            prot   = vif.slv_cb.arprot;
            region = vif.slv_cb.arregion;
            vif.slv_cb.arready <= 1'b0;

            axi4_burst_range(addr, len, size, burst, lo, hi);
            check_region(addr, region, "AR");
            denied    = cfg.slave_check_prot && !axi4_prot_allowed(addr, prot);
            excl_path = lock && cfg.slave_supports_excl && !denied;
            if (denied)         prot_denied++;
            else if (excl_path) begin excl.excl_read(id, lo, hi); excl_loads++; end

            for (int i = 0; i <= len; i++) begin
                bit [63:0] beat_data = '0;
                if (!denied) begin
                    mask = axi4_transaction::calc_lane_mask(addr, len, size, burst, i);
                    for (int l = 0; l < axi4_transaction::bus_bytes; l++) begin
                        bit [31:0] a = axi4_transaction::calc_lane_byte_addr(addr, len, size, burst, i, l);
                        if (mask[l]) beat_data[l*8 +: 8] = mem.exists(a) ? mem[a] : 8'h00;
                    end
                end
                beat_resp = denied ? 2'b10 : (excl_path ? 2'b01 : pick_resp());

                if (cfg.slave_backpressure_enable) begin
                    d = $urandom_range(cfg.rvalid_delay_max, cfg.rvalid_delay_min);
                    repeat (d) @(vif.slv_cb);
                end
                vif.slv_cb.rid    <= id;
                vif.slv_cb.rdata  <= beat_data;
                vif.slv_cb.rresp  <= beat_resp;
                vif.slv_cb.rlast  <= (i == len);
                vif.slv_cb.rvalid <= 1'b1;
                do @(vif.slv_cb); while (!vif.slv_cb.rready);
                vif.slv_cb.rvalid <= 1'b0;
                vif.slv_cb.rlast  <= 1'b0;
            end
        end
    endtask

    function bit [1:0] pick_resp();
        if (cfg.slave_error_inject_enable && $urandom_range(99, 0) < cfg.slave_error_inject_pct)
            return 2'b10; // SLVERR
        return 2'b00;     // OKAY
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("SLVDRV", $sformatf(
            "prot_denied=%0d excl_loads=%0d excl_store_ok=%0d excl_store_fail=%0d region_mismatches=%0d",
            prot_denied, excl_loads, excl_store_ok, excl_store_fail, region_mismatches), UVM_LOW)
    endfunction
endclass
