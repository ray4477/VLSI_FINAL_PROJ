# Design Compiler area sweep for our axi_mm_interconnect (interconnect only, no masters/slaves).
#
# Run from this directory (final_axi_system/synthesis_comparisons/):
#     dc_shell -f syn_ours.tcl | tee syn_ours.log
#
# Configs are MASTERS x SLAVES . Outputs, one set per config, overwritten each run:
#     reports/ours_<M>x<S>_area.rpt / _timing.rpt / _qor.rpt
#     netlist/ours_<M>x<S>.v
#     reports/ours_area_summary.rpt   (one line per config)
#
# Requires ~/.synopsys_dc.setup (gscl45nm .db as target/link library).

# ---------------- settings ----------------
set CLK_PERIOD 10
set ADDR_W     32
set DATA_W     32
set ID_W       4
# {masters slaves} pairs
set CONFIGS {{1 2} {2 1} {2 2} {2 4} {4 4}}

set RTL ../rtl

file mkdir work reports netlist
define_design_lib WORK -path ./work

# ---------------- read design (once) ----------------
# Leaf modules first, wrapper last. Stop on any analyze failure.
set ok [analyze -library WORK -format verilog [list \
  $RTL/addrdecoder.v $RTL/sync_fifo.v $RTL/axi_id_tracker.v \
  $RTL/axi_mm_read_path.v $RTL/axi_mm_write_path.v $RTL/axi_mm_interconnect.v ]]
if {$ok == 0} { echo "ERROR: analyze failed"; exit 1 }

set summary [open reports/ours_area_summary.rpt w]
puts $summary [format "%-8s %14s %14s %14s" config total_area comb_area noncomb_area]

foreach cfg $CONFIGS {
  lassign $cfg NM NS
  set tag "${NM}x${NS}"
  puts "=================== ours $tag ==================="

  remove_design -all
  elaborate axi_mm_interconnect -library WORK -parameters \
    "NM=$NM,NS=$NS,AXI_ADDR_WIDTH=$ADDR_W,AXI_DATA_WIDTH=$DATA_W,AXI_ID_WIDTH=$ID_W"
  # elaborate leaves the new parameterized design as current_design
  link
  check_design > reports/ours_${tag}_check_design.rpt

  # ---------------- constraints ----------------
  set_operating_conditions -library gscl45nm typical
  remove_wire_load_model
  create_clock -name clk -period $CLK_PERIOD [get_ports AXI_ACLK]
  set_input_delay  1 -clock clk [remove_from_collection [all_inputs] [get_ports AXI_ACLK]]
  set_output_delay 1 -clock clk [all_outputs]

  # ---------------- compile ----------------
  compile -map_effort medium

  # ---------------- outputs ----------------
  report_area -hierarchy > reports/ours_${tag}_area.rpt
  report_timing          > reports/ours_${tag}_timing.rpt
  report_qor             > reports/ours_${tag}_qor.rpt

  # Pull the area numbers out of the report we just wrote.
  set tot ""; set comb ""; set nonc ""
  set fh [open reports/ours_${tag}_area.rpt r]
  while {[gets $fh line] >= 0} {
    if {[regexp {^Total cell area:\s+([0-9.eE+-]+)} $line -> v]}              {set tot  $v}
    if {[regexp {^Combinational area:\s+([0-9.eE+-]+)} $line -> v]}           {set comb $v}
    if {[regexp {^Noncombinational area:\s+([0-9.eE+-]+)} $line -> v]}        {set nonc $v}
  }
  close $fh
  puts $summary [format "%-8s %14s %14s %14s" $tag $tot $comb $nonc]
  flush $summary

  change_names -rules verilog -hierarchy
  write -hierarchy -format verilog -output netlist/ours_${tag}.v
}

close $summary
# exit
