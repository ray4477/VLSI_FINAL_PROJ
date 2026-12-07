# Design Compiler area sweep for the verilog-axi crossbar (via verilog_axi_wrap).
#
# Run from this directory (final_axi_system/synthesis_comparisons/):
#     dc_shell -f syn_interconnectonly.tcl | tee syn_interconnectonly.log
#
# Configs are MASTERS x SLAVES (our naming; verilog-axi calls masters "slave
# interfaces"). Outputs, one set per config, overwritten each run:
#     reports/vaxi_<M>x<S>_area.rpt / _timing.rpt / _qor.rpt
#     netlist/vaxi_<M>x<S>.v
#     reports/vaxi_area_summary.rpt   (one line per config)
#
# Requires ~/.synopsys_dc.setup (gscl45nm .db as target/link library).

# ---------------- settings ----------------
set CLK_PERIOD 10
set ADDR_W     32
set DATA_W     32
set ID_W       4
# 0 = bypass verilog-axi's optional register/skid stages (closest to our datapath),
# 1 = keep verilog-axi's stock defaults
set KEEP_REG   0
# {masters slaves} pairs
set CONFIGS {{1 2} {2 1} {2 2} {2 4} {4 4}}

set RTL verilog_axi/rtl

file mkdir work reports netlist
define_design_lib WORK -path ./work

# ---------------- read design (once) ----------------
# Leaf modules first, wrapper last. Stop on any analyze failure.
set ok [analyze -library WORK -format verilog [list \
  $RTL/priority_encoder.v $RTL/arbiter.v \
  $RTL/axi_crossbar_addr.v \
  $RTL/axi_register_wr.v $RTL/axi_register_rd.v \
  $RTL/axi_crossbar_wr.v $RTL/axi_crossbar_rd.v \
  $RTL/axi_crossbar.v \
  verilog_axi_wrap.v ]]
if {$ok == 0} { echo "ERROR: analyze failed"; exit 1 }

set summary [open reports/vaxi_area_summary.rpt w]
puts $summary [format "%-8s %14s %14s %14s" config total_area comb_area noncomb_area]

foreach cfg $CONFIGS {
  lassign $cfg NM NS
  set tag "${NM}x${NS}"
  puts "=================== verilog-axi $tag ==================="

  remove_design -all
  elaborate verilog_axi_wrap -library WORK -parameters \
    "NM=$NM,NS=$NS,ADDR_W=$ADDR_W,DATA_W=$DATA_W,ID_W=$ID_W,KEEP_REG=$KEEP_REG"
  # elaborate leaves the new parameterized design as current_design
  link
  check_design > reports/vaxi_${tag}_check_design.rpt

  # ---------------- constraints ----------------
  set_operating_conditions -library gscl45nm typical
  remove_wire_load_model
  create_clock -name clk -period $CLK_PERIOD [get_ports clk]
  set_input_delay  1 -clock clk [remove_from_collection [all_inputs] [get_ports clk]]
  set_output_delay 1 -clock clk [all_outputs]

  # ---------------- compile ----------------
  compile -map_effort medium

  # ---------------- outputs ----------------
  report_area -hierarchy > reports/vaxi_${tag}_area.rpt
  report_timing          > reports/vaxi_${tag}_timing.rpt
  report_qor             > reports/vaxi_${tag}_qor.rpt

  # Pull the area numbers out of the report we just wrote.
  set tot ""; set comb ""; set nonc ""
  set fh [open reports/vaxi_${tag}_area.rpt r]
  while {[gets $fh line] >= 0} {
    if {[regexp {^Total cell area:\s+([0-9.eE+-]+)} $line -> v]}              {set tot  $v}
    if {[regexp {^Combinational area:\s+([0-9.eE+-]+)} $line -> v]}           {set comb $v}
    if {[regexp {^Noncombinational area:\s+([0-9.eE+-]+)} $line -> v]}        {set nonc $v}
  }
  close $fh
  puts $summary [format "%-8s %14s %14s %14s" $tag $tot $comb $nonc]
  flush $summary

  change_names -rules verilog -hierarchy
  write -hierarchy -format verilog -output netlist/vaxi_${tag}.v
}

close $summary
# exit
