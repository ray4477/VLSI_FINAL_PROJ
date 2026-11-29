# Design Compiler synthesis script for axi_full_system
#
# Run from this directory (final_axi_system/synthesis/):
#     dc_shell -f syn.tcl | tee syn.log
#
# All outputs land here and are overwritten each run:
#     work/      analyzed design library (.syn, .pvl, .mr)
#     reports/   area / timing / qor / check_design
#     netlist/   gate-level verilog + ddc
#     syn.log, command.log, filenames.log, default.svf
#
# Requires a .synopsys_dc.setup (in ~ or this directory) that sets
# target_library / link_library to the gscl45nm .db.

# ---------------- settings ----------------
# Slave memory depth for synthesis (2**MEM_ADDR_W words per slave).
set MEM_ADDR_W 8
set CLK_PERIOD 10
set RTL ../rtl

file mkdir work reports netlist
define_design_lib WORK -path ./work

# ---------------- read design ----------------
analyze -library WORK -format verilog [list \
  $RTL/addrdecoder.v $RTL/sync_fifo.v $RTL/axi_id_tracker.v \
  $RTL/axi_mm_read_path.v $RTL/axi_mm_write_path.v $RTL/axi_mm_interconnect.v \
  $RTL/master.v $RTL/slave.v $RTL/axi_full_system.v ]
elaborate axi_full_system -library WORK -parameters "MEM_ADDR_W=$MEM_ADDR_W"
link
check_design > reports/check_design.rpt

# ---------------- constraints ----------------
set_operating_conditions -library gscl45nm typical
remove_wire_load_model

create_clock -name clk -period $CLK_PERIOD [get_ports AXI_ACLK]
set_input_delay  1 -clock clk [remove_from_collection [all_inputs] [get_ports AXI_ACLK]]
set_output_delay 1 -clock clk [all_outputs]

# ---------------- compile ----------------
compile -map_effort medium

# ---------------- outputs ----------------
report_area -hierarchy > reports/area.rpt
report_timing          > reports/timing.rpt
report_timing -delay_type min -max_paths 10 > reports/hold_timing.rpt
report_qor             > reports/qor.rpt
change_names -rules verilog -hierarchy
write -hierarchy -format verilog -output netlist/axi_full_system.v
write -hierarchy -format ddc     -output netlist/axi_full_system.ddc

# exit
