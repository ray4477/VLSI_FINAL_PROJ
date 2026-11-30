# Design Compiler synthesis script for axi_full_system
#
# Run from this directory (final_axi_system/synthesis/):
#     dc_shell -f syn.tcl | tee syn.log
#
# All outputs land here and are overwritten each run:
#     work/      analyzed design library (.syn, .pvl, .mr)
#     reports/   area / timing / qor / check_design
#     netlist/   gate-level verilog + ddc + sdc
#     syn.log, command.log, filenames.log, default.svf
#
# Requires a .synopsys_dc.setup (in ~ or this directory) that sets
# target_library / link_library to the gscl45nm .db.

# ---------------- settings ----------------
# Slave memory depth for synthesis (2**MEM_ADDR_W words per slave).
set MEM_ADDR_W 8
set CLK_PERIOD 10

# 1 = each slave's memory is the OpenRAM sram_256x32_1rw1r hard macro
#     (needs MEM_ADDR_W = 8 and ../sram/macro/sram_256x32_1rw1r.db,
#      made once with:  cd ../sram && lc_shell -f lib2db.tcl)
# 0 = memory synthesized from flip-flops (slow: ~16 min, ~238k cells)
set USE_SRAM_MACRO 1

set RTL  ../rtl
set SRAM ../sram/macro

file mkdir work reports netlist
define_design_lib WORK -path ./work

if {$USE_SRAM_MACRO} {
    if {$MEM_ADDR_W != 8} {
        echo "ERROR: USE_SRAM_MACRO needs MEM_ADDR_W = 8 (macro is 256 x 32)"
        exit 1
    }
    set SRAM_DB $SRAM/sram_256x32_1rw1r.db
    if {![file exists $SRAM_DB]} {
        echo "ERROR: $SRAM_DB not found. Run: cd ../sram && lc_shell -f lib2db.tcl"
        exit 1
    }
    set link_library [concat $link_library $SRAM_DB]
    set DEFINE_OPT [list -define USE_SRAM_MACRO]
} else {
    set DEFINE_OPT [list]
}

# ---------------- read design ----------------
set RTL_FILES [list \
  $RTL/addrdecoder.v $RTL/sync_fifo.v $RTL/axi_id_tracker.v \
  $RTL/axi_mm_read_path.v $RTL/axi_mm_write_path.v $RTL/axi_mm_interconnect.v \
  $RTL/master.v $RTL/slave_mem.v $RTL/slave.v $RTL/axi_full_system.v ]
eval analyze -library WORK -format verilog $DEFINE_OPT [list $RTL_FILES]
elaborate axi_full_system -library WORK -parameters "MEM_ADDR_W=$MEM_ADDR_W"
link
check_design > reports/check_design.rpt

if {$USE_SRAM_MACRO} {
    # Hard macros: never resized/optimized by DC
    set_dont_touch [get_cells -hierarchical -filter "ref_name == sram_256x32_1rw1r"]
}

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
report_reference -hierarchy > reports/reference.rpt
change_names -rules verilog -hierarchy
write -hierarchy -format verilog -output netlist/axi_full_system.v
write -hierarchy -format ddc     -output netlist/axi_full_system.ddc
write_sdc netlist/axi_full_system.sdc

# exit
