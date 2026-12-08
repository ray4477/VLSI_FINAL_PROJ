# Innovus flow for axi_full_system with the OpenRAM SRAM macros.
#
# Run from this directory:
#     innovus -init apr_sram.tcl -log apr_sram.log
# (or, inside an Innovus session:  source apr_sram.tcl)
#
# Untested starting point: check the settings below, then run it step by step.
#
# Inputs (all in this directory):
#   gscl45nm.lef, sram_256x32_1rw1r.lef, axi_full_system.v
#   sram_256x32_1rw1r_TT_1p0V_25C.lib   (SRAM timing, used only if STD_LIB is set)
#   ../sram/macro/sram_256x32_1rw1r.gds (merged at streamOut)

# ---------------- settings ----------------
set TOP        axi_full_system_MEM_ADDR_W8
set SRAM_CELL  sram_256x32_1rw1r
set UTIL       0.50        ;# utilization over the whole core, macros included
set HALO       5           ;# um of keep-out around each macro
set MARGIN     20          ;# core-to-die margin, um
set RUN_ROUTE  1           ;# 0 = stop after power planning and macro placement

# Standard-cell timing library (.lib, NOT .db). Leave empty to run
# physical-only; then placement is not timing driven.
set STD_LIB    ""
# Optional GDS layer map for streamOut. Leave empty to skip -mapFile.
set GDS_MAP    ""

# ---------------- load design ----------------
set init_lef_file   [list gscl45nm.lef sram_256x32_1rw1r.lef]
# Do NOT add apr45nm.v here: it holds empty stub modules (INVX1, NAND2X1, ...)
# that Innovus then writes into the saved netlist, and PrimeTime binds those
# cells to the empty modules instead of the library (no timing arcs, no power).
set init_verilog    [list axi_full_system.v]
set init_top_cell   $TOP
set init_pwr_net    vdd
set init_gnd_net    gnd

if {$STD_LIB ne ""} {
    # Minimal single-corner MMMC setup, written on the fly.
    set f [open mmmc_sram.tcl w]
    puts $f "create_library_set -name lib_tt -timing \[list $STD_LIB sram_256x32_1rw1r_TT_1p0V_25C.lib\]"
    puts $f "create_constraint_mode -name cm -sdc_files \[list ../synthesis/netlist/axi_full_system.sdc\]"
    puts $f "create_delay_corner -name dc_tt -library_set lib_tt"
    puts $f "create_analysis_view -name av_tt -constraint_mode cm -delay_corner dc_tt"
    puts $f "set_analysis_view -setup av_tt -hold av_tt"
    close $f
    set init_mmmc_file mmmc_sram.tcl
}
init_design

# ---------------- floorplan ----------------
floorPlan -site CoreSite -r 1.0 $UTIL $MARGIN $MARGIN $MARGIN $MARGIN

# ---------------- power connections ----------------
globalNetConnect vdd -type pgpin -pin vdd -inst * -override
globalNetConnect gnd -type pgpin -pin gnd -inst * -override
globalNetConnect vdd -type tiehi -inst *
globalNetConnect gnd -type tielo -inst *

# ---------------- place the SRAM macros ----------------
# Find every macro instance, then put them in two rows along the bottom and
# top of the core, evenly spread, and fix them.
# -p2 = go up two levels from "cell.name" to the instance itself.
set macros [dbGet [dbGet -p2 top.insts.cell.name $SRAM_CELL].name]
set nmac [llength $macros]
if {$nmac == 0 || [lsearch -exact $macros $SRAM_CELL] >= 0} {
    puts "ERROR: could not get $SRAM_CELL instance names (got: $macros)"
    return
}
puts "found $nmac macro instance(s): $macros"

set core [lindex [dbGet top.fPlan.coreBox] 0]
lassign $core cx0 cy0 cx1 cy1
set mw [dbGet [dbGet -p head.libCells.name $SRAM_CELL].size_x]
set mh [dbGet [dbGet -p head.libCells.name $SRAM_CELL].size_y]
set coreW [expr {$cx1 - $cx0}]
set coreH [expr {$cy1 - $cy0}]
set perRow [expr {int(ceil($nmac / 2.0))}]
if {$perRow * ($mw + 2*$HALO) > $coreW || 2 * $mh + 4*$HALO > $coreH} {
    puts "ERROR: macros do not fit in the core ($coreW x $coreH um). Lower UTIL."
    return
}
set gap [expr {($coreW - $perRow * $mw) / ($perRow + 1)}]

set i 0
foreach m $macros {
    set row [expr {$i % 2}]            ;# 0 = bottom, 1 = top
    set col [expr {$i / 2}]
    set x [expr {$cx0 + $gap + $col * ($mw + $gap)}]
    if {$row == 0} {
        set y $cy0 ; set orient R0
    } else {
        set y [expr {$cy1 - $mh}] ; set orient MX
    }
    placeInstance $m $x $y $orient -fixed
    addHaloToBlock $HALO $HALO $HALO $HALO $m
    puts "placed $m at ($x, $y) $orient"
    incr i
}

# ---------------- power grid ----------------
# Macros use metal1-4 internally, so rings go around the core and the
# stripes that cross macros are on metal5 and up.
addRing -nets {vdd gnd} -type core_rings -follow core \
    -layer {top metal1 bottom metal1 left metal2 right metal2} \
    -width 0.5 -spacing 0.3 -offset 1.8 -center 1
addStripe -nets {vdd gnd} -layer metal6 -direction vertical \
    -width 1 -spacing 1 -set_to_set_distance 40 -start_from left
addStripe -nets {vdd gnd} -layer metal5 -direction horizontal \
    -width 1 -spacing 1 -set_to_set_distance 40 -start_from bottom
sroute -connect {blockPin corePin floatingStripe} -nets {vdd gnd} \
    -blockPinTarget nearestTarget -allowJogging 1 -allowLayerChange 1

saveDesign ${TOP}_floorplan.enc
if {!$RUN_ROUTE} { return }

# ---------------- place and route ----------------
placeDesign
assignIoPins -pin *
placeDesign -incremental
if {$STD_LIB ne ""} {
    optDesign -preCTS
}
routeDesign
if {$STD_LIB ne ""} {
    optDesign -postRoute
}
addFiller -cell {FILL} -prefix FILL   ;# edit to your filler cell name(s)

# Metal2 always has a DRC issue, doing this fixes it, usually...
ecoRoute
placeDesign -wireOpt

# ---------------- checks ----------------
verifyConnectivity -type all -report ${TOP}_conn.rpt
verifyGeometry     -report ${TOP}_geom.rpt
verify_drc         -report ${TOP}_drc.rpt

# ---------------- area report ----------------
# Core area, standard-cell area, macro area and utilization.
summaryReport -noHtml -outfile ${TOP}_summary.rpt

# ---------------- parasitics for PrimeTime ----------------
# Without a QRC tech file this uses LEF-based RC values (approximate).
extractRC
rcOut -spef ${TOP}.spef

# ---------------- power (needs timing libraries, so only with STD_LIB) ----------------
# Vectorless estimate: assumed toggle activity on inputs and flops. Replace
# the activity numbers, or read a VCD/SAIF, for something closer to your workload.
if {$STD_LIB ne ""} {
    set_default_switching_activity -input_activity 0.2 -seq_activity 0.2
    report_power -outfile ${TOP}_power.rpt
}
rcOut -spef ${TOP}.spf

# ---------------- output ----------------
saveDesign ${TOP}_final.enc
saveNetlist ${TOP}_apr.v
if {$GDS_MAP ne ""} {
    streamOut ${TOP}.gds -merge [list ../sram/macro/sram_256x32_1rw1r.gds] -mapFile $GDS_MAP -mode ALL
} else {
    streamOut ${TOP}.gds -merge [list ../sram/macro/sram_256x32_1rw1r.gds] -mode ALL
}
