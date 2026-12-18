`define uvm_error_wrapper(MSG) \
    uvm_pkg::uvm_report_error("AXI4_SVA", MSG, uvm_pkg::UVM_NONE)

module axi4_assertions #(
    parameter int ADDR_WIDTH = 32,
    parameter int DATA_WIDTH = 64,
    parameter int ID_WIDTH   = 4
) (
    axi4_if.CHECKER vif
);
import axi4_attr_pkg::*;

    localparam int STRB_WIDTH = DATA_WIDTH/8;

    property p_valid_stable(logic valid, logic ready);
        @(posedge vif.clk) disable iff (!vif.rst_n)
        valid && !ready |=> valid;
    endproperty
    a_valid_stable_aw: assert property (p_valid_stable(vif.awvalid, vif.awready)) else `uvm_error_wrapper("AWVALID deasserted before AWREADY (VIOL_VALID_DROP)");
    a_valid_stable_w:  assert property (p_valid_stable(vif.wvalid,  vif.wready)) else `uvm_error_wrapper("WVALID deasserted before WREADY (VIOL_VALID_DROP)");
    a_valid_stable_ar: assert property (p_valid_stable(vif.arvalid, vif.arready)) else `uvm_error_wrapper("ARVALID deasserted before ARREADY (VIOL_VALID_DROP)");

    property p_wrap_len_legal;
        @(posedge vif.clk) disable iff (!vif.rst_n)
        (vif.awvalid && vif.awready && vif.awburst == 2'b10) |->
            vif.awlen inside {1, 3, 7, 15};   // WRAP = 2/4/8/16 beats; len 0 is illegal
    endproperty
    a_wrap_len_legal: assert property (p_wrap_len_legal)
        else `uvm_error_wrapper("WRAP burst with illegal length (VIOL_WRAP_BAD_LEN)");

    property p_size_legal;
        @(posedge vif.clk) disable iff (!vif.rst_n)
        (vif.awvalid && vif.awready) |-> (1 << vif.awsize) <= STRB_WIDTH;
    endproperty
    a_size_legal: assert property (p_size_legal) else `uvm_error_wrapper("AWSIZE exceeds data bus width (VIOL_SIZE_TOO_LARGE)");

    property p_no_4kb_cross;
        @(posedge vif.clk) disable iff (!vif.rst_n)
        (vif.awvalid && vif.awready && vif.awburst == 2'b01) |->   // INCR only
            ( (((32'(vif.awaddr[11:0]) >> vif.awsize) << vif.awsize)
               + ((32'(vif.awlen) + 32'd1) << vif.awsize)) <= 32'd4096 );
    endproperty
    a_no_4kb_cross: assert property (p_no_4kb_cross) else `uvm_error_wrapper("Write burst crosses 4KB boundary (VIOL_4KB_CROSS)");

    int unsigned w_beat_cnt;
    logic [7:0]  cur_awlen;
    always_ff @(posedge vif.clk or negedge vif.rst_n) begin
        if (!vif.rst_n) begin
            w_beat_cnt <= 0;
            cur_awlen  <= 0;
        end else begin
            if (vif.awvalid && vif.awready) cur_awlen <= vif.awlen;
            if (vif.wvalid && vif.wready) begin
                if (vif.wlast) w_beat_cnt <= 0;
                else           w_beat_cnt <= w_beat_cnt + 1;
            end
        end
    end
    property p_wlast_correct;
        @(posedge vif.clk) disable iff (!vif.rst_n)
        (vif.wvalid && vif.wready && vif.wlast) |-> (w_beat_cnt == cur_awlen);
    endproperty
    a_wlast_correct: assert property (p_wlast_correct)
        else `uvm_error_wrapper("WLAST asserted on wrong beat (VIOL_WLAST_EARLY)");

    // -------- No X on valid signals once out of reset --------
    // NOTE: these previously had no `else` clause, so a failure produced only
    // the simulator's default assertion message and was NOT counted as a
    // UVM_ERROR / not grep-able alongside the other violation categories.
    // Fixed here to match every other assertion in this file.
    property p_no_x_on_valid(logic v);
        @(posedge vif.clk) disable iff (!vif.rst_n) !$isunknown(v);
    endproperty
    a_no_x_awvalid: assert property (p_no_x_on_valid(vif.awvalid))
        else `uvm_error_wrapper("AWVALID is X/Z after reset deassertion");
    a_no_x_wvalid:  assert property (p_no_x_on_valid(vif.wvalid))
        else `uvm_error_wrapper("WVALID is X/Z after reset deassertion");
    a_no_x_arvalid: assert property (p_no_x_on_valid(vif.arvalid))
        else `uvm_error_wrapper("ARVALID is X/Z after reset deassertion");

    localparam int MAX_WAIT = 256;
    property p_ready_eventually(logic valid, logic ready);
        @(posedge vif.clk) disable iff (!vif.rst_n)
        valid |-> ##[0:MAX_WAIT] ready;
    endproperty
    a_awready_eventually: assert property (p_ready_eventually(vif.awvalid, vif.awready))
        else `uvm_error_wrapper("AWREADY did not assert within MAX_WAIT -- possible deadlock");

endmodule