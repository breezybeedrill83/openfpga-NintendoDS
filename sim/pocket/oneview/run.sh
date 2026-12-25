#!/bin/bash
# sim/pocket/oneview/run.sh: nds_controls' view switch (tb.cpp)
set -e
here=$(cd "$(dirname "$0")" && pwd); r=$here/../../../rtl/pocket; w=$(mktemp -d)
verilator --cc --exe --build -GFW=1 -Wno-fatal -Wno-WIDTH -Wno-lint --top-module nds_controls -Mdir $w $r/psx_pocket_pad_combo.sv $r/nds_controls.sv $here/tb.cpp > $w/log 2>&1 || { tail -20 $w/log; exit 1; }
$w/Vnds_controls
