package axi4_pkg;
import uvm_pkg::*;
import axi4_attr_pkg::*;
    `include "uvm_macros.svh"
    `include "axi4_transaction.sv"
    `include "axi4_config.sv"
    `include "axi4_vsequencer.sv"
    
    `include "axi4_driver.sv"
    `include "axi4_monitor.sv"
    `include "axi4_scoreboard.sv"
    `include "axi4_coverage.sv"
    `include "axi4_master_agent.sv"
    `include "axi4_slave_driver.sv"
    `include "axi4_slave_agent.sv"
    `include "axi4_env.sv"

    `include "sequences/axi4_base_seq.sv"
    `include "sequences/axi4_stress_seq.sv"
    `include "sequences/axi4_corner_seq.sv"
    `include "sequences/axi4_negative_seq.sv"
    `include "sequences/axi4_attr_seq.sv"

    `include "tests/axi4_test_lib.sv"
endpackage