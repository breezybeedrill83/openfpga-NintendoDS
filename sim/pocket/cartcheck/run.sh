#!/bin/bash
# sim/pocket/cartcheck/run.sh: a cartridge pulled out and pushed in with the Pocket's menu open (tb.cpp)
set -e
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d)
verilator --cc --exe --build -O3 -CFLAGS -O2 -Wno-fatal -Wno-WIDTH -Wno-lint --top-module nds_gba_cart -Mdir $w $here/../../../rtl/pocket/nds_gba_cart.sv $here/tb.cpp > $w/log 2>&1 || { tail -20 $w/log; exit 1; }
for s in 1 2 3 4 5 6; do $w/Vnds_gba_cart $s; done
