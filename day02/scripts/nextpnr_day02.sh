#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

# Place-and-route with nextpnr (no pin constraints by default).
nextpnr-ecp5 --um5g-85k --package CABGA381 --speed 8 \
  --json build/day02.json \
  --textcfg build/day02.config \
  --lpf scripts/constraints.lpf --lpf-allow-unconstrained
  