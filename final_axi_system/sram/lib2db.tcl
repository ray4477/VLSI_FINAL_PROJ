# Convert the OpenRAM .lib to a Synopsys .db (needed by Design Compiler).
# Run once on the ECE servers, from final_axi_system/sram/:
#     lc_shell -f lib2db.tcl
read_lib macro/sram_256x32_1rw1r_TT_1p0V_25C.lib
write_lib sram_256x32_1rw1r_TT_1p0V_25C_lib -format db -output macro/sram_256x32_1rw1r.db
exit
