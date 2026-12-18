`include "uvm_macros.svh"
import uvm_pkg::*;
`include "axi4_pkg.sv"
import axi4_pkg::*;
`include "axi4_if.sv"

module axi4_tb_top_no_dut;
    localparam ADDR_WIDTH = 32;
    localparam DATA_WIDTH = 64;
    localparam ID_WIDTH   = 4;

    logic clk = 0;
    logic rst_n;
    always #5 clk = ~clk;

    axi4_if #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH))
        vif (.clk(clk), .rst_n(rst_n));

    bind axi4_tb_top_no_dut axi4_assertions #(
        .ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ID_WIDTH(ID_WIDTH)
    ) u_axi4_checker (.vif(vif));

    initial begin
        rst_n = 0;
        #40 rst_n = 1;
    end

    initial begin
        uvm_config_db#(virtual axi4_if)::set(null, "*", "vif", vif);
        run_test("axi4_base_test");
    end

    initial begin
        $dumpfile("../sim/waveform_no_dut.vcd");
        $dumpvars(0, axi4_tb_top_no_dut);
    end
endmodule