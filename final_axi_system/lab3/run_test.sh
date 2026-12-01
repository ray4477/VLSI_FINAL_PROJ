#!/usr/bin/env bash
set -euo pipefail

gui=false
if [[ ${1:-} == --gui ]]; then
    gui=true
    shift
fi

integration_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
lab_root=$(cd -- "${1:-$integration_dir/../../../lab3}" && pwd)
lab_rtl="$lab_root/rtl"
axi_rtl="$integration_dir/../rtl"
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/lab3-axi.XXXXXX")
trap 'rm -rf -- "$build_dir"' EXIT

arm_files=(
    detect_skip forward exc din dout ar ir aop bop count getregfromlist
    getreg regfile_struct decode_addresses regfile mapaluops aluflags
    arm_alu shift_carry shift arm_ctrl_struct arm_ctrl_comb arm_dp arm
)
course_sources=()
for module in "${arm_files[@]}"; do
    course_sources+=("$lab_rtl/$module.v")
done

cp -- "$lab_root/images/mem.data" "$build_dir/mem.data"
cd -- "$build_dir"

sources=(
    "$integration_dir/tb_lab3_axi_soc.sv"
    "${course_sources[@]}"
    "$lab_rtl/fifo.sv" "$lab_rtl/mac.sv"
    "$axi_rtl/addrdecoder.v" "$axi_rtl/sync_fifo.v" "$axi_rtl/axi_id_tracker.v"
    "$axi_rtl/axi_mm_read_path.v" "$axi_rtl/axi_mm_write_path.v"
    "$axi_rtl/axi_mm_interconnect.v" "$axi_rtl/master.v" "$axi_rtl/slave.v"
    "$integration_dir/arm_bus_bridge.v" "$integration_dir/axi_tinyml.v"
    "$integration_dir/lab3_tinyml_core.sv" "$integration_dir/lab3_axi_soc.v"
)

simulator=${SIMULATOR:-}
if [[ "$gui" == true ]]; then
    simulator=vcs
elif [[ -z "$simulator" ]]; then
    if command -v iverilog >/dev/null && command -v vvp >/dev/null; then
        simulator=iverilog
    else
        simulator=vcs
    fi
fi

case "$simulator" in
    iverilog)
        iverilog -g2012 -I "$lab_rtl" -y "$lab_rtl/models" -Y .v \
            -s tb_lab3_axi_soc -o simv "${sources[@]}"
        vvp simv | tee run.log
        ;;
    vcs)
        vcs_debug=()
        if [[ "$gui" == true ]]; then
            vcs_debug=(-debug_access+all -kdb)
        fi
        vcs -full64 -sverilog -timescale=1ns/1ps "+incdir+$lab_rtl" \
            -y "$lab_rtl/models" +libext+.v -top tb_lab3_axi_soc -o simv \
            "${vcs_debug[@]}" "${sources[@]}"
        if [[ "$gui" == true ]]; then
            trap - EXIT
            printf 'VCS GUI build directory: %s\n' "$build_dir"
            ./simv -gui
            exit
        fi
        ./simv | tee run.log
        ;;
    *)
        printf 'Unknown simulator %s. Choose iverilog or vcs.\n' "$simulator" >&2
        exit 2
        ;;
esac
grep -qF 'PASS: ARM boot, TinyML results, and AXI RAM store/load' run.log
