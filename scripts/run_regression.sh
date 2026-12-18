#!/bin/bash
# Runs every test in axi4_test_lib.sv across N seeds, collecting functional
# coverage (UCDB), assertion coverage, and code coverage, then merges the
# per-run UCDBs into one regression-wide database.
#
# Usage: ./run_regression.sh [num_seeds] [dut|no_dut]
set -e
cd "$(dirname "$0")/../sim"

NUM_SEEDS=${1:-5}
MODE=${2:-dut}

if [ "$MODE" = "no_dut" ]; then
  FILELIST="../scripts/files_no_dut.f"
  TOP="axi4_tb_top_no_dut"
  TESTS=(axi4_label_sweep_test axi4_smoke_no_dut_test axi4_cache_test axi4_prot_test axi4_excl_test axi4_qos_test axi4_region_test)
else
  FILELIST="../scripts/files.f"
  TOP="axi4_tb_top"
  TESTS=(
    axi4_smoke_test
    axi4_stress_backpressure_test
    axi4_stress_latency_test
    axi4_concurrent_rw_test
    axi4_corner_alignment_test
    axi4_corner_4kb_test
    axi4_corner_max_burst_test
    axi4_negative_test
  )
fi

vlib work
vmap work work

vlog -sv -mfcu -f "${FILELIST}" -cover bcst -l compile.log

for test in "${TESTS[@]}"; do
  for seed in $(seq 1 "$NUM_SEEDS"); do
    run_name="${test}_seed${seed}"
    echo ">>> Running ${run_name}"
    vopt "${TOP}" -o "${run_name}_opt" +acc -cover bcst -l "vopt_${run_name}.log"
    vsim "${run_name}_opt" -c \
         +UVM_TESTNAME="${test}" \
         -sv_seed "${seed}" \
         -coverage \
         -do "run -all; coverage save -onexit ${run_name}.ucdb; quit" \
         -l "sim_${run_name}.log"
    grep -E "UVM_ERROR|UVM_FATAL" "sim_${run_name}.log" || true
  done
done

vcover merge -out regression_merged.ucdb *.ucdb
vcover report -html -htmldir cov_report regression_merged.ucdb
echo "Merged coverage report: sim/cov_report/index.html"
