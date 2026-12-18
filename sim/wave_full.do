onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /axi4_tb_top_no_dut/vif/clk
add wave -noupdate /axi4_tb_top_no_dut/vif/rst_n
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awvalid
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awready
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awaddr
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awid
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awlen
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awsize
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awburst
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awlock
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awcache
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awprot
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awqos
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/awregion
add wave -noupdate -expand -group AW -color Gold /axi4_tb_top_no_dut/vif/rlast
add wave -noupdate -expand -group W -color {Lime Green} /axi4_tb_top_no_dut/vif/wvalid
add wave -noupdate -expand -group W -color {Lime Green} /axi4_tb_top_no_dut/vif/wready
add wave -noupdate -expand -group W -color {Lime Green} /axi4_tb_top_no_dut/vif/wdata
add wave -noupdate -expand -group W -color {Lime Green} /axi4_tb_top_no_dut/vif/wstrb
add wave -noupdate -expand -group W -color {Lime Green} /axi4_tb_top_no_dut/vif/wlast
add wave -noupdate -expand -group B /axi4_tb_top_no_dut/vif/bvalid
add wave -noupdate -expand -group B /axi4_tb_top_no_dut/vif/bready
add wave -noupdate -expand -group B /axi4_tb_top_no_dut/vif/bresp
add wave -noupdate -expand -group B /axi4_tb_top_no_dut/vif/bid
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arvalid
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arready
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arid
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arlen
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arsize
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arburst
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arlock
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arcache
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arprot
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arqos
add wave -noupdate -expand -group AR -color Gold /axi4_tb_top_no_dut/vif/arregion
add wave -noupdate /axi4_tb_top_no_dut/vif/araddr
add wave -noupdate /axi4_tb_top_no_dut/vif/rvalid
add wave -noupdate /axi4_tb_top_no_dut/vif/rready
add wave -noupdate /axi4_tb_top_no_dut/vif/rdata
add wave -noupdate /axi4_tb_top_no_dut/vif/rid
add wave -noupdate /axi4_tb_top_no_dut/vif/rresp
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {661323 ns} 0}
quietly wave cursor active 1
configure wave -namecolwidth 228
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ns
update
WaveRestoreZoom {604665 ns} {605617 ns}
