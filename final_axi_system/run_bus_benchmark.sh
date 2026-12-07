#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: run_bus_benchmark.sh [clock_mhz]

Run the AXI3 / Wishbone B4 RTL benchmarks and print CSV to stdout.
clock_mhz defaults to 100 and scales the measured bytes/cycle to MB/s.
Set SIMULATOR to iverilog, vcs, or xsim to override detection.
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
sources=(
    "$rtl/addrdecoder.v" "$rtl/sync_fifo.v" "$rtl/axi_id_tracker.v"
    "$rtl/axi_mm_read_path.v" "$rtl/axi_mm_write_path.v" "$rtl/axi_mm_interconnect.v"
    "$bench/benchmark_targets.sv" "$bench/tb_bus_benchmark.sv"
)
top=tb_bus_benchmark

simulator=${SIMULATOR:-}
if [[ -z "$simulator" ]]; then
    if command -v iverilog >/dev/null && command -v vvp >/dev/null; then
        simulator=iverilog
    elif command -v vcs >/dev/null; then
        simulator=vcs
    elif command -v xvlog >/dev/null && command -v xelab >/dev/null && command -v xsim >/dev/null; then
        simulator=xsim
    else
        printf 'Load Icarus Verilog, VCS, or Vivado XSim and rerun the benchmark.\n' >&2
        exit 2
    fi
fi

build_dir=$(mktemp -d "${TMPDIR:-/tmp}/bus-benchmark.XXXXXX")
trap 'rm -rf -- "$build_dir"' EXIT
cd -- "$build_dir"
case "$simulator" in
    iverilog)
        iverilog -g2012 -s "$top" -o simv "${sources[@]}" >&2
        run=(vvp simv)
        wishbone_arg=(+wishbone)
        ;;
    vcs)
        vcs -full64 -sverilog -top "$top" -o simv "${sources[@]}" >&2
        run=(./simv)
        wishbone_arg=(+wishbone)
        ;;
    xsim)
        xvlog -sv "${sources[@]}" >&2
        xelab -debug off "$top" -s benchmark_snapshot >&2
        run=(xsim benchmark_snapshot -runall)
        wishbone_arg=(-testplusarg wishbone)
        ;;
    *)
        printf 'Unknown simulator %s. Choose iverilog, vcs, or xsim.\n' "$simulator" >&2
        exit 2
        ;;
esac

run_benchmark() {
    local log=$1
    shift
    if ! "${run[@]}" "$@" > "$log" 2>&1 || ! has_pass_marker "$log"; then
        cat "$log" >&2
        return 1
    fi
}

has_pass_marker() {
    awk '/^BENCH_PASS\r?$/ { passed = 1 } END { exit !passed }' "$1"
}

run_benchmark axi.log
run_benchmark wishbone.log "${wishbone_arg[@]}"

# Validate the complete set before writing the CSV. Each group transfers
# one word or 16 words. Latency columns are per group and per master.
LC_ALL=C awk -F, -v mhz="$clock_mhz" '
    BEGIN {
        split("single_read single_write sequential_read sequential_write contended_read contended_write mixed mixed_stalled", workloads, " ")
        for (i in workloads) {
            expected["axi3_project", workloads[i]] = 1
            expected["wishbone_b4_reference", workloads[i]] = 1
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
        if (invalid || count != 16) {
            print "Benchmark did not produce all 16 valid workload results." > "/dev/stderr"
            exit 1
        }
        print "implementation,workload,active_masters,words_per_group,groups_per_master,stalls,total_cycles,read_bytes,write_bytes,read_bytes_per_cycle,write_bytes_per_cycle,total_bytes_per_cycle,clock_mhz,total_MB_per_s,m0_min_cycles,m0_mean_cycles,m0_max_cycles,m1_min_cycles,m1_mean_cycles,m1_max_cycles"
        for (i = 1; i <= count; i++) print rows[i]
    }
' axi.log wishbone.log
