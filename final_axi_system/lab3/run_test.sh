#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: run_test.sh [--interconnect axi3_project|verilog_axi|wb2axip|all] [--gui] [lab3_root]

Run the Lab 3 ARM + TinyML + RAM regression over the selected AXI interconnect.
Without --gui, --interconnect defaults to all (runs axi3_project, verilog_axi,
and wb2axip). With --gui, --interconnect defaults to axi3_project.
Set SIMULATOR to iverilog or vcs to override detection.
USAGE
}

gui=false
interconnect=""
while (( $# > 0 )); do
    case "$1" in
        --help|-h)
            usage
            exit 0
            ;;
        --gui)
            gui=true
            shift
            ;;
        --interconnect|-i)
            if (( $# < 2 )); then
                printf 'Missing argument for %s.\n' "$1" >&2
                usage >&2
                exit 2
            fi
            interconnect=$2
            shift 2
            ;;
        --interconnect=*)
            interconnect=${1#*=}
            shift
            ;;
        --)
            shift
            break
            ;;
        -*)
            printf 'Unknown option %s.\n' "$1" >&2
            usage >&2
            exit 2
            ;;
        *)
            break
            ;;
    esac
done

if (( $# > 1 )); then
    usage >&2
    exit 2
fi

if [[ -z "$interconnect" ]]; then
    if [[ "$gui" == true ]]; then
        interconnect=axi3_project
    else
        interconnect=all
    fi
fi

if [[ "$gui" == true && "$interconnect" == all ]]; then
    printf 'Specify a single --interconnect when using --gui.\n' >&2
    exit 2
fi

case "$interconnect" in
    all)
        targets=(axi3_project verilog_axi wb2axip)
        ;;
    axi3_project|verilog_axi|wb2axip)
        targets=("$interconnect")
        ;;
    *)
        printf 'Unknown interconnect %s. Choose axi3_project, verilog_axi, wb2axip, or all.\n' "$interconnect" >&2
        exit 2
        ;;
esac

integration_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
lab_root=$(cd -- "${1:-$integration_dir/../../../lab3}" && pwd)

if [[ -f "$lab_root/rtl/detect_skip.v" ]]; then
    lab_rtl="$lab_root/rtl"
elif [[ -f "$lab_root/detect_skip.v" ]]; then
    lab_rtl="$lab_root"
elif [[ -f "$lab_root/partB/detect_skip.v" ]]; then
    lab_rtl="$lab_root/partB"
else
    printf 'Could not find detect_skip.v under %s (checked rtl/, ., and partB/).\n' "$lab_root" >&2
    exit 2
fi

if [[ -d "$lab_rtl/models" ]]; then
    lab_models="$lab_rtl/models"
elif [[ -d "$lab_root/models" ]]; then
    lab_models="$lab_root/models"
elif [[ -d "$lab_root/../models" ]]; then
    lab_models="$lab_root/../models"
else
    printf 'Could not find standard cell models/ directory under %s.\n' "$lab_root" >&2
    exit 2
fi

if [[ -f "$lab_root/images/mem.data" ]]; then
    mem_data="$lab_root/images/mem.data"
elif [[ -f "$lab_rtl/images/mem.data" ]]; then
    mem_data="$lab_rtl/images/mem.data"
elif [[ -f "$lab_rtl/mem.data" ]]; then
    mem_data="$lab_rtl/mem.data"
elif [[ -f "$lab_root/mem.data" ]]; then
    mem_data="$lab_root/mem.data"
else
    printf 'Could not find mem.data under %s.\n' "$lab_root" >&2
    exit 2
fi

axi_rtl="$integration_dir/../rtl"
bench_dir="$integration_dir/../benchmark"
vaxi_rtl="$integration_dir/../synthesis_comparisons/verilog_axi/rtl"
wb2_rtl="$integration_dir/../synthesis_comparisons/wb2axip/rtl"

for impl in "${targets[@]}"; do
    if [[ "$impl" == verilog_axi && ! -f "$vaxi_rtl/axi_crossbar.v" ]]; then
        printf 'Missing verilog_axi RTL at %s. Run: git submodule update --init --recursive\n' "$vaxi_rtl" >&2
        exit 2
    fi
    if [[ "$impl" == wb2axip && ! -f "$wb2_rtl/axixbar.v" ]]; then
        printf 'Missing wb2axip RTL at %s. Run: git submodule update --init --recursive\n' "$wb2_rtl" >&2
        exit 2
    fi
done

simulator=${SIMULATOR:-}
if [[ "$gui" == true ]]; then
    simulator=vcs
elif [[ -z "$simulator" ]]; then
    if command -v iverilog >/dev/null && command -v vvp >/dev/null; then
        simulator=iverilog
    elif command -v vcs >/dev/null; then
        simulator=vcs
    else
        printf 'Load Icarus Verilog or VCS (e.g. module load synopsys/2022) and rerun.\n' >&2
        exit 2
    fi
fi

arm_files=(
    detect_skip forward exc din dout ar ir aop bop count getregfromlist
    getreg regfile_struct decode_addresses regfile mapaluops aluflags
    arm_alu shift_carry shift arm_ctrl_struct arm_ctrl_comb arm_dp arm
)
course_sources=()
for module in "${arm_files[@]}"; do
    course_sources+=("$lab_rtl/$module.v")
done

common_sources=(
    "$integration_dir/tb_lab3_axi_soc.sv"
    "${course_sources[@]}"
    "$lab_rtl/fifo.sv" "$lab_rtl/mac.sv"
    "$axi_rtl/master.v" "$axi_rtl/slave.v"
    "$integration_dir/arm_bus_bridge.v" "$integration_dir/axi_tinyml.v"
    "$integration_dir/lab3_tinyml_core.sv" "$integration_dir/lab3_axi_soc.v"
)

root_build_dir=$(mktemp -d "${TMPDIR:-/tmp}/lab3-axi.XXXXXX")
trap 'rm -rf -- "$root_build_dir"' EXIT

run_one() {
    local impl=$1
    local build_dir="$root_build_dir/$impl"
    local define_macro=""
    local ic_sources=()

    case "$impl" in
        axi3_project)
            ic_sources=(
                "$axi_rtl/addrdecoder.v" "$axi_rtl/sync_fifo.v" "$axi_rtl/axi_id_tracker.v"
                "$axi_rtl/axi_mm_read_path.v" "$axi_rtl/axi_mm_write_path.v"
                "$axi_rtl/axi_mm_interconnect.v"
            )
            ;;
        verilog_axi)
            define_macro="LAB3_INTERCONNECT_VERILOG_AXI"
            ic_sources=(
                "$vaxi_rtl/priority_encoder.v" "$vaxi_rtl/arbiter.v"
                "$vaxi_rtl/axi_crossbar_addr.v"
                "$vaxi_rtl/axi_register_wr.v" "$vaxi_rtl/axi_register_rd.v"
                "$vaxi_rtl/axi_crossbar_wr.v" "$vaxi_rtl/axi_crossbar_rd.v"
                "$vaxi_rtl/axi_crossbar.v"
                "$bench_dir/verilog_axi_interconnect_adapter.v"
            )
            ;;
        wb2axip)
            define_macro="LAB3_INTERCONNECT_WB2AXIP"
            ic_sources=(
                "$wb2_rtl/skidbuffer.v" "$wb2_rtl/addrdecode.v" "$wb2_rtl/axixbar.v"
                "$bench_dir/wb2axip_interconnect_adapter.v"
            )
            ;;
    esac

    local sources=("${common_sources[@]}" "${ic_sources[@]}")

    mkdir -p -- "$build_dir"
    cp -- "$mem_data" "$build_dir/mem.data"

    printf '=== Running Lab 3 regression with %s (%s) ===\n' "$impl" "$simulator"
    (
        cd -- "$build_dir"
        case "$simulator" in
            iverilog)
                local defs=()
                if [[ -n "$define_macro" ]]; then defs=(-D"$define_macro"); fi
                iverilog -g2012 ${defs[@]+"${defs[@]}"} -I "$lab_rtl" -y "$lab_models" -Y .v \
                    -s tb_lab3_axi_soc -o simv "${sources[@]}"
                vvp simv | tee run.log
                ;;
            vcs)
                local defs=()
                if [[ -n "$define_macro" ]]; then defs=("+define+$define_macro"); fi
                local vcs_debug=()
                if [[ "$gui" == true ]]; then
                    vcs_debug=(-debug_access+all -kdb)
                fi
                vcs -full64 -sverilog -timescale=1ns/1ps ${defs[@]+"${defs[@]}"} \
                    "+incdir+$lab_rtl" -y "$lab_models" +libext+.v \
                    -top tb_lab3_axi_soc -o simv \
                    ${vcs_debug[@]+"${vcs_debug[@]}"} "${sources[@]}"
                if [[ "$gui" == true ]]; then
                    printf 'VCS GUI build directory: %s\n' "$build_dir"
                    ./simv -gui
                    exit 0
                fi
                ./simv | tee run.log
                ;;
            *)
                printf 'Unknown simulator %s. Choose iverilog or vcs.\n' "$simulator" >&2
                exit 2
                ;;
        esac
        grep -qF 'PASS: ARM boot, TinyML results, and AXI RAM store/load' run.log
    )
}

if [[ "$gui" == true ]]; then
    trap - EXIT
    run_one "${targets[0]}"
    exit 0
fi

for impl in "${targets[@]}"; do
    run_one "$impl"
done

if (( ${#targets[@]} > 1 )); then
    printf '\n=== Lab 3 regression summary ===\n'
    for impl in "${targets[@]}"; do
        grep -F 'PASS: ARM boot, TinyML results, and AXI RAM store/load' "$root_build_dir/$impl/run.log"
    done
fi
