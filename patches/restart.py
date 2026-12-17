"""Restart Game in the menu: run after yes-no.py (one-screen.py's edit format)."""
import hashlib
E = r"""
@rtl/pocket/core_top_ds.sv
#447 448 1
    always @(posedge clk_74a) if (rst_74 || rs_on) info_sent <= 0; else if (sizes_valid) info_sent <= 1;
#429 430 1
        .restart(rs_on), .idle(host_idle), .f_wr(f_wr), .f_data(f_wdata), .fc_recv(fc_recv), .fc_data(fc_data74), .fc_slot(fc_slot74),
#358 359 1
        if (!clk_ok) rst_3d_s <= 1'b1; else rst_3d_s <= rst_sys_s[1];
#356 357 1
        if (!clk_ok) rst_3d_s <= 1'b1; else rst_3d_s <= rst_sys_s[2];   // (mutant: released a clock late)
#354 355 1
    always @(posedge clk_sys or negedge clk_ok)
#345 351 6
    always @(posedge clk_bus or negedge clk_ok)
        if (!clk_ok) rst_bus_s <= 3'b111; else rst_bus_s <= {rst_bus_s[1:0], 1'b0};
    always @(posedge clk_mem or negedge clk_ok)
        if (!clk_ok) rst_mem_s <= 3'b111; else rst_mem_s <= {rst_mem_s[1:0], 1'b0};
    always @(posedge clk_sys or negedge clk_ok)
        if (!clk_ok) rst_sys_s <= 3'b111; else rst_sys_s <= {rst_sys_s[1:0], 1'b0};
#344 344 14
    // Restart Game (a menu action, bridge write to 0x50000034): everything but the APF side through its power-on reset.
    // The loaded files and the save stay in SDRAM (its rows outlive the few microseconds without refresh). The reset
    // lasts until the host has been without a ROM-cache command for 512 clocks, so nothing of an old fetch can meet a
    // new one; 512 clocks after it the ROM's size is sent again, which starts the ROM cache and then the DS.
    reg rs_on = 0, rs_rst = 0;
    reg [9:0] rs_n = 0;
    wire host_idle;
    always @(posedge clk_74a) begin
        rs_rst <= rs_on && !rs_n[9];
        if (!rs_on) begin rs_n <= 0; rs_on <= bridge_wr && bridge_addr == 32'h5000_0034; end
        else if (!rs_n[9] && !host_idle) rs_n <= 0;
        else begin rs_n <= rs_n + 1'b1; if (&rs_n) rs_on <= 0; end
    end
    wire clk_ok = pll_locked && !rs_rst;
@rtl/pocket/nds_apf_host.sv
#209 209 1
    assign idle = tst == T_IDLE && !fc_pending;
#162 162 1
        else if (restart) save_loaded <= 21'h10_0000;   // nds_cart must not erase past the loaded file again
#150 151 1
            default: ;                          // (none, or a restart's first moment: as it was)
#77 77 2
    input wire restart,                         // the DS starts over (Restart Game): the save in memory is the save
    output wire idle,                           // no fetch command under way
@tools/ds/settings.py
#86 86 2
    # an action, the last entry: core_top_ds's restart (0x50000034)
    out.append({'name': 'Restart Game', 'id': 19, 'type': 'action', 'enabled': True, 'address': '0x50000034', 'value': 1})
"""
h, f, L = hashlib.sha256(), None, E.strip("\n").split("\n")
out = {}
while L:
    x = L.pop(0)
    if x[0] == "@":
        f = x[1:]; out[f] = open(f).read().split("\n")
    else:
        i, j, n = map(int, x[1:].split()); out[f][i:j] = L[:n]; del L[:n]
for f, t in out.items():
    h.update("\n".join(t).encode())
assert h.hexdigest() == "5b0a05dca80ab8b482987da758f633e5de7ea1cf4a5da3fd52e98a2e55da7db6", "restart: not the expected result"
for f, t in out.items():
    open(f, "w").write("\n".join(t))
