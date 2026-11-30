# OpenRAM config: per-slave memory for axi3_slave with MEM_ADDR_W = 8
#   256 words x 32 bits, 8-bit write mask (matches WSTRB)
#   port 0 = read/write (used for AXI writes), port 1 = read-only (AXI reads)
# Generate (from a local, non-sshfs directory):
#   python3 $OPENRAM_ROOT/sram_compiler.py sram_256x32.py
word_size = 32
num_words = 256
write_size = 8

num_rw_ports = 1
num_r_ports = 1
num_w_ports = 0

tech_name = "freepdk45"
use_nix = False           # skip Nix toolchain bootstrap (only needed for DRC/LVS/SPICE tools)
nominal_corner_only = True
process_corners = ["TT"]
supply_voltages = [1.0]
temperatures = [25]

route_supplies = "ring"   # vdd/gnd ring around the macro for APR power hookup
check_lvsdrc = False      # no DRC/LVS tools needed
analytical_delay = True   # analytical timing model, no SPICE run
perimeter_pins = True     # signal pins on the macro edge, easier to route to

output_name = "sram_256x32_1rw1r"
output_path = "macro"
