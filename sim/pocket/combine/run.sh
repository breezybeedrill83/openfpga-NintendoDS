#!/bin/bash
# sim/pocket/combine/run.sh gen4|gen5 FRAMES_DIR: nds_video's one-screen picture against that generation's model, every
# pixel of every frame. FRAMES_DIR holds 256x384 PPMs (top screen over bottom) of consecutive frames (frames.py makes
# some; recordings of the games are not kept in the repository).
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$here/../../..; w=$(mktemp -d); mkdir $w/out
verilator --cc --exe --build -O3 -Wno-fatal -Wno-WIDTH --top-module nds_video -Mdir $w/obj $root/rtl/pocket/nds_combine.sv $root/rtl/pocket/nds_combine_map.sv $root/rtl/pocket/nds_msg_rom.sv $root/rtl/pocket/nds_video.sv $here/tb.cpp > $w/build.log 2>&1 || { tail -30 $w/build.log; exit 1; }
$w/obj/Vnds_video $([ $1 = gen5 ] && echo 1 || echo 0) 0 $w/out "$2"/*.ppm > $w/run.log
python3 $here/check.py "$2" $w/out $w/run.log $1
rm -rf $w
