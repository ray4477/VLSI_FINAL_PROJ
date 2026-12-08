# PrimeTime post-APR timing for axi_full_system_MEM_ADDR_W8.
# Run from this directory:   pt_shell -f apr_pt.tcl | tee apr_pt.log
#
# Needs the standard-cell .db on link_path (from your PrimeTime setup file).
# The SRAM .db is added below. SRAM timing is the analytical placeholder
# model, so paths through the macro are optimistic.

set DESIGN   axi_full_system_MEM_ADDR_W8
set SRAM_DB  ../sram/macro/sram_256x32_1rw1r.db

suppress_message {RC-004 RC-009}
set power_enable_analysis true

lappend link_path $SRAM_DB
# _apr_clean.v = Innovus netlist with the empty apr45nm.v stub modules removed
# (see apr_sram.tcl). Without this, INVX1/NAND2X1/NAND3X1/AOI22X1 have no timing.
read_verilog ${DESIGN}_apr.v
current_design $DESIGN
link_design $DESIGN

# Same constraints as synthesis: real clock on AXI_ACLK, input/output delays
# on every port. (preapr/postapr.script used a virtual clock with no output
# delay, which leaves every path unconstrained.)
source ../synthesis/netlist/axi_full_system.sdc

# Reset is not buffered in this flow (one port drives ~1200 flop pins), so its
# net has an unrealistic 10+ ns delay. Treat it as ideal: zero delay and
# transition on the reset net itself. -no_propagate stops the ideal treatment at
# the first gate, so logic after reset is still timed and recovery/removal
# checks still happen. State this assumption in the report.
set_ideal_network -no_propagate [get_ports AXI_ARESETn]
# Stricter alternative that also drops reset-launched paths and recovery/removal:
#   set_false_path -from [get_ports AXI_ARESETn]

# fixed.spef = Innovus SPEF with the empty *CAP headers removed (PrimeTime
# rejects them: SPFP-107). The LEF has no layer capacitance, so this SPEF has
# wire resistance only; wire capacitance is zero.
read_parasitics -format spef fixed.spef

check_timing -verbose
update_timing -full

report_timing -delay_type max -max_paths 5 -slack_lesser_than 1000 -significant_digits 4 > apr_pt_setup.rpt
report_timing -delay_type min -max_paths 5 -slack_lesser_than 1000 -significant_digits 4 > apr_pt_hold.rpt
report_constraint -all_violators -significant_digits 4          > apr_pt_violators.rpt
report_global_timing                                            > apr_pt_global.rpt
report_clock_timing -type skew -clock clk                       > apr_pt_clock.rpt
report_qor                                                      > apr_pt_qor.rpt

# ---------------- power ----------------
# Vectorless estimate: assumed toggle rate on the inputs, propagated through the
# design. Edit the rate or read a VCD/SAIF for a workload-specific number.
set_switching_activity -static_probability 0.5 -toggle_rate 0.2 -base_clock clk \
    [remove_from_collection [all_inputs] [get_ports AXI_ACLK]]
report_power -hierarchy > apr_pt_power.rpt
