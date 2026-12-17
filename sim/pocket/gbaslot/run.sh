#!/bin/bash
# sim/pocket/gbaslot/run.sh: nds_gbaslot against a model cartridge. With "replay MODE ROM SAVE WANTED TRACE..." it runs a
# game's logged cartridge accesses instead and compares the save they leave.
set -e
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d)
verilator --cc --exe --build -O3 -Wno-fatal -Wno-WIDTH --top-module nds_gbaslot -Mdir $w $here/../../../rtl/pocket/nds_gbaslot.sv $here/tb.cpp > $w/log 2>&1 || { tail -30 $w/log; exit 1; }
$w/Vnds_gbaslot "$@"
