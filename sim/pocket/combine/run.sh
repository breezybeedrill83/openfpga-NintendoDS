#!/bin/bash
# sim/pocket/combine/run.sh FRAMES_DIR: nds_video's one-screen picture against model.py, every pixel of every
# frame. FRAMES_DIR holds 256x384 PPMs (top screen over bottom) of consecutive frames; none are kept in the repository.
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$here/../../..; w=$(mktemp -d); mkdir $w/out
verilator --cc --exe --build -O3 -Wno-fatal -Wno-WIDTH --top-module nds_video -Mdir $w/obj $root/rtl/pocket/nds_combine.sv $root/rtl/pocket/nds_combine_map.sv $root/rtl/pocket/nds_video.sv $here/tb.cpp > $w/build.log 2>&1 || { tail -30 $w/build.log; exit 1; }
$w/obj/Vnds_video 0 $w/out "$1"/*.ppm > $w/run.log
echo "output in $w"
python3 $here/check.py "$1" $w/out $w/run.log
