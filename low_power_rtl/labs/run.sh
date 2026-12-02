#!/usr/bin/env bash
# Run one lab.
#   ./run.sh A01            → runs YOUR code   (A01_*/starter.sv)
#   ./run.sh A01 solution   → runs the answer  (A01_*/solution.sv)
#   ./run.sh all            → runs every solution (quick health check)
set -e
cd "$(dirname "$0")"

run_one () {
  local dir=$1 which=$2
  ( cd "$dir"
    files="tb.sv $which.sv"
    [ -f given.sv ] && files="$files given.sv"
    iverilog -g2012 -o sim.out $files
    vvp -n sim.out | grep -v -e '\$finish called' -e 'VCD info'
  )
}

if [ "$1" = "all" ]; then
  for d in */; do
    printf "%-24s " "${d%/}"
    run_one "$d" solution | tail -1
  done
  exit 0
fi

dir=$(ls -d "${1}"_*/ 2>/dev/null | head -1)
[ -z "$dir" ] && { echo "No lab called $1. Try: ls"; exit 1; }
echo "=== ${dir%/}  (${2:-starter}.sv) ==="
run_one "$dir" "${2:-starter}"
echo "(waveform saved to ${dir}wave.vcd — open with GTKWave or EPWave)"
