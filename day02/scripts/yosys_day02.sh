#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

# Export Verilog into build/day02.v
dune exec ./bin/generate.exe day02

# Run yosys synth for ECP5, emit build/day02.json
yosys -p 'read_verilog build/day02.v; synth_ecp5 -top day02 -json build/day02.json'
