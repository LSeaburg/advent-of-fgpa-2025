#!/usr/bin/env bash
set -euo pipefail

verilator -Wall --cc day01.sv --exe tb_day01.cpp
make -C obj_dir -f Vday01.mk Vday01
./obj_dir/Vday01
