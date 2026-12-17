#!/bin/bash
# sim/pocket/gbafile/run.sh [CASES]: the GBA game's own save file, from the Pocket's side to the DS's (tb.sv)
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$(cd $here/../../.. && pwd); w=${W:-$(mktemp -d)}; mkdir -p $w; cd $w
python3 - $root $w <<'P'
import re, sys
from pathlib import Path
root, w = Path(sys.argv[1]), Path(sys.argv[2])
s = (root / 'rtl/ds/nds_top.sv').read_text()
i = s.index('module nds_top'); j = re.search(r'^\);', s[i:], re.M).end() + i
(w / 'ds_stub.sv').write_text(s[:j] + """
    // no DS: the slot's accesses come from the testbench, its files' words go to the VRAM port as nds_top sends them
    logic g_req = 0, g_we = 0, s_wr = 0, st = 0, rd = 0, ack = 0; logic [25:0] g_addr = 0; logic [31:0] g_wdata = 0, q = 0; logic [3:0] g_be = 0;
    logic [8:0] fc = 0; logic [8:0] vc = 0;
    assign gs_req = g_req, gs_we = g_we, gs_addr = g_addr, gs_wdata = g_wdata, gs_be = g_be, sv_wr = s_wr, save_type = 3'd4;
    assign vm_req = st, vm_we = gm_we, vm_blk = 1'b0, vm_addr = gm_addr, vm_be = gm_be, vm_wdata = gm_wdata, gm_ack = ack, gm_rdata = q;
    always_ff @(posedge clk) begin
        ack <= 0; fc <= fc + 1'b1;
        if (fc == 0) vc <= vc == 3 ? 0 : vc + 1'b1;         // (short frames: 4 lines of 512 clocks)
        if (st && vm_ack) begin st <= 0; if (gm_we) ack <= 1; else rd <= 1; end
        else if (!st && !rd && gm_req && !ack) st <= 1;
        if (rd && vm_rvalid) begin rd <= 0; q <= vm_rdata; ack <= 1; end
    end
    assign line_start = fc == 1, vcount = vc, disp_swap = 1'b1;
endmodule
""")
t = (root / 'sim/pocket_ds/run.py').read_text(); ns = {}
i = t.index('RTL = ['); exec(t[i:t.index('\n\n\ndef ', i)], {}, ns)
skip = ('ds/nds_top', 'ds/nds_vram', 'ds/nds_disp', 'ds/nds_blk', 'ds/nds_g3d', 'ds/nds_gpu3d', 'gpu', 'sound', 'sys/', 'arm/arm_', 'arm/arm9', 'arm/arm7', 'arm/cpu')
(w / 'files').write_text('\n'.join([str(root / 'rtl' / f) for f in ns['RTL'] if not f.startswith(skip)] + [str(root / f) for f in ns['SIM'] if 'tb_' not in f and 'prims_ds' not in f]))
# (the PLL model's delays in nanoseconds: Verilator 5.020 takes its picoseconds for them)
p = (root / 'sim/pocket_ds/sim_prims_ds.sv').read_text().replace('`timescale 1ps/1ps', '`timescale 1ns/1ps')
(w / 'pll.sv').write_text(re.sub(r'#(\d+)', lambda m: f'#{int(m[1]) / 1000:.3f}', p))
d = (root / 'sw/scpu/cache.bin').read_bytes(); d += bytes(-len(d) % 4)
(w / 'cache.hex').write_text(''.join('%08x\n' % int.from_bytes(d[i:i + 4], 'little') for i in range(0, len(d), 4)))
P
verilator --binary --timing -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --bbox-unsup -j 2 --top-module tb -I$root/rtl/pocket -Mdir obj $(cat files) ds_stub.sv pll.sv $here/tb.sv > log 2>&1 || { grep -A3 Error log | head -30; exit 1; }
[ "$1" = build ] && exit 0
for c in ${@:-0 1 2 3 4 5 6 7 8}; do ./obj/Vtb +case=$c | grep -v "^- " || true; done
