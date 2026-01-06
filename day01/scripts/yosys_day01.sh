#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

# Export Verilog into build/day01.v
dune exec ./bin/generate.exe day01

# Run yosys synth for ECP5, emit build/day01.json
yosys -p 'read_verilog build/day01.v; synth_ecp5 -top day01 -json build/day01.json'
