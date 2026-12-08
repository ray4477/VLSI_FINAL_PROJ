#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: run_bus_benchmark.sh [clock_mhz]

Run the bus RTL benchmarks across axi3_project, verilog_axi, wb2axip, and
wishbone_b4_reference and print CSV to stdout.
clock_mhz defaults to 100 and scales the measured bytes/cycle to MB/s.
Set SIMULATOR to iverilog, vcs, or xsim to override detection.
Set IMPLS to a space-separated subset of:
  axi3_project verilog_axi wb2axip wishbone_b4_reference
USAGE
}

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    usage
    exit 0
fi

clock_mhz=${1:-100}
if (( $# > 1 )) || [[ ! "$clock_mhz" =~ ^[0-9]+([.][0-9]+)?$ ]] ||
        ! LC_ALL=C awk -v mhz="$clock_mhz" 'BEGIN { exit !(mhz > 0) }'; then
    usage >&2
    exit 2
fi

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
rtl="$project_dir/rtl"
bench="$project_dir/benchmark"
vaxi_rtl="$project_dir/synthesis_comparisons/verilog_axi/rtl"
wb2_rtl="$project_dir/synthesis_comparisons/wb2axip/rtl"
top=tb_bus_benchmark

impls_str=${IMPLS:-"axi3_project verilog_axi wb2axip wishbone_b4_reference"}
read -r -a requested_impls <<< "$impls_str"
if (( ${#requested_impls[@]} == 0 )); then
    printf 'IMPLS must name at least one implementation.\n' >&2
    exit 2
fi

run_axi3_project=false
run_verilog_axi=false
run_wb2axip=false
run_wishbone=false
for impl in "${requested_impls[@]}"; do
    case "$impl" in
        axi3_project)          run_axi3_project=true ;;
        verilog_axi)           run_verilog_axi=true ;;
        wb2axip)               run_wb2axip=true ;;
        wishbone_b4_reference) run_wishbone=true ;;
        *)
            printf 'Unknown implementation %s.\n' "$impl" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ "$run_verilog_axi" == true && ! -f "$vaxi_rtl/axi_crossbar.v" ]]; then
    printf 'Missing verilog_axi RTL at %s. Run: git submodule update --init --recursive\n' "$vaxi_rtl" >&2
    exit 2
fi
if [[ "$run_wb2axip" == true && ! -f "$wb2_rtl/axixbar.v" ]]; then
    printf 'Missing wb2axip RTL at %s. Run: git submodule update --init --recursive\n' "$wb2_rtl" >&2
    exit 2
fi

simulator=${SIMULATOR:-}
if [[ -z "$simulator" ]]; then
    if command -v iverilog >/dev/null && command -v vvp >/dev/null; then
        simulator=iverilog
    elif command -v vcs >/dev/null; then
        simulator=vcs
    elif command -v xvlog >/dev/null && command -v xelab >/dev/null && command -v xsim >/dev/null; then
        simulator=xsim
    else
        printf 'Load Icarus Verilog, VCS (e.g. module load synopsys/2022), or Vivado XSim and rerun.\n' >&2
        exit 2
    fi
fi

build_dir=$(mktemp -d "${TMPDIR:-/tmp}/bus-benchmark.XXXXXX")
trap 'rm -rf -- "$build_dir"' EXIT

has_pass_marker() {
    awk '/^BENCH_PASS\r?$/ { passed = 1 } END { exit !passed }' "$1"
}

compile_variant() {
    local variant_dir=$1
    local define_macro=$2
    shift 2
    local sources=("$@")

    mkdir -p -- "$variant_dir"
    (
        cd -- "$variant_dir"
        case "$simulator" in
            iverilog)
                local defs=()
                if [[ -n "$define_macro" ]]; then defs=(-D"$define_macro"); fi
                iverilog -g2012 ${defs[@]+"${defs[@]}"} -s "$top" -o simv "${sources[@]}" >&2
                ;;
            vcs)
                local defs=()
                if [[ -n "$define_macro" ]]; then defs=("+define+$define_macro"); fi
                vcs -full64 -sverilog -timescale=1ns/1ps ${defs[@]+"${defs[@]}"} -top "$top" -o simv "${sources[@]}" >&2
                ;;
            xsim)
                local defs=()
                if [[ -n "$define_macro" ]]; then defs=(-d "$define_macro"); fi
                xvlog -sv ${defs[@]+"${defs[@]}"} "${sources[@]}" >&2
                xelab -debug off "$top" -s benchmark_snapshot >&2
                ;;
            *)
                printf 'Unknown simulator %s. Choose iverilog, vcs, or xsim.\n' "$simulator" >&2
                exit 2
                ;;
        esac
    )
}

run_variant() {
    local variant_dir=$1
    local log=$2
    local is_wishbone=$3

    (
        cd -- "$variant_dir"
        local run=()
        local extra=()
        case "$simulator" in
            iverilog)
                run=(vvp simv)
                if [[ "$is_wishbone" == true ]]; then extra=(+wishbone); fi
                ;;
            vcs)
                run=(./simv)
                if [[ "$is_wishbone" == true ]]; then extra=(+wishbone); fi
                ;;
            xsim)
                run=(xsim benchmark_snapshot -runall)
                if [[ "$is_wishbone" == true ]]; then extra=(-testplusarg wishbone); fi
                ;;
        esac
        if ! "${run[@]}" ${extra[@]+"${extra[@]}"} > "$log" 2>&1 || ! has_pass_marker "$log"; then
            cat "$log" >&2
            exit 1
        fi
    )
}

logs=()

if [[ "$run_axi3_project" == true || "$run_wishbone" == true ]]; then
    axi3_sources=(
        "$rtl/addrdecoder.v" "$rtl/sync_fifo.v" "$rtl/axi_id_tracker.v"
        "$rtl/axi_mm_read_path.v" "$rtl/axi_mm_write_path.v" "$rtl/axi_mm_interconnect.v"
        "$bench/benchmark_targets.sv" "$bench/tb_bus_benchmark.sv"
    )
    compile_variant "$build_dir/axi3_project" "" "${axi3_sources[@]}"
    if [[ "$run_axi3_project" == true ]]; then
        run_variant "$build_dir/axi3_project" "$build_dir/axi3_project.log" false
        logs+=("$build_dir/axi3_project.log")
    fi
fi

if [[ "$run_verilog_axi" == true ]]; then
    vaxi_sources=(
        "$vaxi_rtl/priority_encoder.v" "$vaxi_rtl/arbiter.v"
        "$vaxi_rtl/axi_crossbar_addr.v"
        "$vaxi_rtl/axi_register_wr.v" "$vaxi_rtl/axi_register_rd.v"
        "$vaxi_rtl/axi_crossbar_wr.v" "$vaxi_rtl/axi_crossbar_rd.v"
        "$vaxi_rtl/axi_crossbar.v"
        "$bench/verilog_axi_interconnect_adapter.v"
        "$bench/benchmark_targets.sv" "$bench/tb_bus_benchmark.sv"
    )
    compile_variant "$build_dir/verilog_axi" "BENCH_INTERCONNECT_VERILOG_AXI" "${vaxi_sources[@]}"
    run_variant "$build_dir/verilog_axi" "$build_dir/verilog_axi.log" false
    logs+=("$build_dir/verilog_axi.log")
fi

if [[ "$run_wb2axip" == true ]]; then
    wb2_sources=(
        "$wb2_rtl/skidbuffer.v" "$wb2_rtl/addrdecode.v" "$wb2_rtl/axixbar.v"
        "$bench/wb2axip_interconnect_adapter.v"
        "$bench/benchmark_targets.sv" "$bench/tb_bus_benchmark.sv"
    )
    compile_variant "$build_dir/wb2axip" "BENCH_INTERCONNECT_WB2AXIP" "${wb2_sources[@]}"
    run_variant "$build_dir/wb2axip" "$build_dir/wb2axip.log" false
    logs+=("$build_dir/wb2axip.log")
fi

if [[ "$run_wishbone" == true ]]; then
    run_variant "$build_dir/axi3_project" "$build_dir/wishbone.log" true
    logs+=("$build_dir/wishbone.log")
fi

# Validate the complete set before writing the CSV. Each group transfers
# one word or 16 words. Latency columns are per group and per master.
LC_ALL=C awk -F, -v mhz="$clock_mhz" -v impls_str="$impls_str" '
    BEGIN {
        n_workloads = split("single_read single_write sequential_read sequential_write contended_read contended_write mixed mixed_stalled", workloads, " ")
        n_impls = split(impls_str, impls, " ")
        expected_total = 0
        for (j = 1; j <= n_impls; j++) {
            if (impls[j] == "" || seen_impl[impls[j]]++) continue
            for (i = 1; i <= n_workloads; i++) {
                expected[impls[j], workloads[i]] = 1
                expected_total++
            }
        }
    }
    $1 == "BENCH" {
        key = $2 SUBSEP $3
        if (!(key in expected) || seen[key]++ || NF != 16 ||
            ($4 != 1 && $4 != 2) || $6 <= 0 || $8 <= 0 ||
            $9 + $10 != $4 * $5 * $6 * 4 || $11 <= 0 || ($4 == 2 && $14 <= 0)) {
            invalid = 1
            next
        }
        m1 = $4 == 2 ? sprintf("%d,%.3f,%d", $14, $15 / $6, $16) : ",,"
        rows[++count] = sprintf("%s,%s,%d,%d,%d,%d,%d,%d,%d,%.6f,%.6f,%.6f,%.6f,%.3f,%d,%.3f,%d,%s",
            $2, $3, $4, $5, $6, $7, $8, $9, $10, $9 / $8, $10 / $8,
            ($9 + $10) / $8, mhz, ($9 + $10) / $8 * mhz, $11, $12 / $6, $13, m1)
    }
    END {
        if (invalid || count != expected_total) {
            printf("Benchmark did not produce all %d valid workload results (got %d).\n", expected_total, count) > "/dev/stderr"
            exit 1
        }
        print "implementation,workload,active_masters,words_per_group,groups_per_master,stalls,total_cycles,read_bytes,write_bytes,read_bytes_per_cycle,write_bytes_per_cycle,total_bytes_per_cycle,clock_mhz,total_MB_per_s,m0_min_cycles,m0_mean_cycles,m0_max_cycles,m1_min_cycles,m1_mean_cycles,m1_max_cycles"
        for (i = 1; i <= count; i++) print rows[i]
    }
' "${logs[@]}"
