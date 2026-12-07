# Idealized max-clock-frequency sweep for all three interconnects.
#
# Run from this directory (final_axi_system/synthesis_comparisons/):
#     dc_shell -f syn_fmax.tcl | tee syn_fmax.log
#
# Method: compile each design/config against an aggressive clock target so DC
# keeps optimizing, then take the worst REGISTER-TO-REGISTER setup slack.
#     Tmin  = TARGET_PERIOD - worst_reg2reg_slack
#     fmax  = 1000 / Tmin  (MHz)
# No I/O delays are set, and input->output feedthrough paths are ignored, so
# this is an idealized internal-logic limit (ideal clock, no skew/uncertainty,
# no wires). If a design MEETS the target (slack >= 0) the result is only a
# lower bound; lower TARGET_PERIOD and rerun.
#
# Outputs:
#     reports/fmax_summary.rpt              one line per design/config
#     reports/fmax_<design>_<M>x<S>_reg2reg.rpt   the worst path

# ---------------- settings ----------------
set TARGET_PERIOD 1.0
set ADDR_W 8
set DATA_W 32
set ID_W   4
set CONFIGS {{1 2} {2 1} {2 2} {2 4} {4 4}}

# name / top module / clock port / reset-free parameter string builder
set OURS_RTL ../rtl
set DESIGNS {
  {ours  axi_mm_interconnect AXI_ACLK}
  {vaxi  verilog_axi_wrap    clk}
  {wb2   wb2axip_wrap        clk}
}

file mkdir work reports
define_design_lib WORK -path ./work

# ---------------- read all designs (once) ----------------
foreach grp [list \
  [list $OURS_RTL/addrdecoder.v $OURS_RTL/sync_fifo.v $OURS_RTL/axi_id_tracker.v \
        $OURS_RTL/axi_mm_read_path.v $OURS_RTL/axi_mm_write_path.v $OURS_RTL/axi_mm_interconnect.v] \
  [list verilog_axi/rtl/priority_encoder.v verilog_axi/rtl/arbiter.v \
        verilog_axi/rtl/axi_crossbar_addr.v verilog_axi/rtl/axi_register_wr.v \
        verilog_axi/rtl/axi_register_rd.v verilog_axi/rtl/axi_crossbar_wr.v \
        verilog_axi/rtl/axi_crossbar_rd.v verilog_axi/rtl/axi_crossbar.v verilog_axi_wrap.v] \
  [list wb2axip/rtl/skidbuffer.v wb2axip/rtl/addrdecode.v wb2axip/rtl/axixbar.v wb2axip_wrap.v]] {
  set ok [analyze -library WORK -format verilog $grp]
  if {$ok == 0} { echo "ERROR: analyze failed for $grp"; exit 1 }
}

set summary [open reports/fmax_summary.rpt w]
puts $summary [format "%-6s %-6s %8s %10s %9s %10s %6s" design config target slack Tmin_ns fmax_MHz met]

foreach d $DESIGNS {
  lassign $d name top clkport
  foreach cfg $CONFIGS {
    lassign $cfg NM NS
    set tag "${NM}x${NS}"
    puts "=================== $name $tag ==================="

    remove_design -all
    if {$name eq "ours"} {
      set params "NM=$NM,NS=$NS,AXI_ADDR_WIDTH=$ADDR_W,AXI_DATA_WIDTH=$DATA_W,AXI_ID_WIDTH=$ID_W"
    } else {
      set params "NM=$NM,NS=$NS,ADDR_W=$ADDR_W,DATA_W=$DATA_W,ID_W=$ID_W"
    }
    elaborate $top -library WORK -parameters $params
    link

    set_operating_conditions -library gscl45nm typical
    remove_wire_load_model
    create_clock -name clk -period $TARGET_PERIOD [get_ports $clkport]

    compile -map_effort medium

    set regs_q [all_registers -clock_pins]
    set regs_d [all_registers -data_pins]
    set rpt reports/fmax_${name}_${tag}_reg2reg.rpt
    report_timing -from $regs_q -to $regs_d > $rpt

    set paths [get_timing_paths -from $regs_q -to $regs_d -max_paths 1]
    if {[sizeof_collection $paths] == 0} {
      puts $summary [format "%-6s %-6s %8s %10s %9s %10s %6s" $name $tag $TARGET_PERIOD n/a n/a n/a n/a]
    } else {
      set slack [get_attribute $paths slack]
      set tmin  [expr {$TARGET_PERIOD - $slack}]
      set fmax  [expr {1000.0 / $tmin}]
      set met   [expr {$slack >= 0 ? "yes(LB)" : "no"}]
      puts $summary [format "%-6s %-6s %8.3f %10.3f %9.3f %10.1f %6s" \
                      $name $tag $TARGET_PERIOD $slack $tmin $fmax $met]
    }
    flush $summary
  }
}
close $summary
# exit
