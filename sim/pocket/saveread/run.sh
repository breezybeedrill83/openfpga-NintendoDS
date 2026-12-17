#!/bin/bash
# nds_save_read against its version of 0.5.5 (base: a commit that has it), read as the Pocket reads a save
cd "$(dirname "$0")/../../.." && o=$(mktemp -d)
git show "${BASE:-4995b7c}:rtl/pocket/nds_save_read.sv" | sed 's/module nds_save_read/module old_save_read/' > $o/old.sv
verilator --binary --timing -Wno-fatal -Wno-lint -Wno-style -O3 --top-module tb_save_read_eq --Mdir $o/obj \
  sim/pocket/saveread/tb.sv rtl/pocket/nds_cdc.sv $o/old.sv "${NEW:-rtl/pocket/nds_save_read.sv}" > $o/log 2>&1 || { tail $o/log; exit 1; }
$o/obj/Vtb_save_read_eq | grep -v '^- '; rm -rf $o
