"""gba-slot with one screen only (the combined picture, or the bottom screen): run in the repository after gba-slot.patch.
Edits: @file, then #FROM TO N and the N lines that replace lines FROM..TO, last first. The result is checked."""
import hashlib
E = r"""
@rtl/pocket/core_top_ds.sv
#902 903 1
        .underruns(underruns), .rgb(s_rgb), .de(s_de), .hs(s_hs), .vs(s_vs));
#894 895 1
    nds_video video (.clk(clk_sys), .reset(rst_sys), .vid_t(vid_t), .flip(layout_sel == 2'd2 || touch), .touch(cursor), .pen(pen),
#889 890 1
    wire [1:0] layout = layout_sel;
#677 678 1
    wire [1:0] screen_rotation = 2'd0;
#668 669 0
#666 667 0
@rtl/pocket/nds_controls.sv
#146 150 1
            if ((c_next && !combo_d[1]) || l3_up || (c_prev && !combo_d[2])) flip <= !flip;
#144 145 1
            flip <= 0; touch_on <= 0;
#139 140 0
#104 105 3
    reg flip = 0;
    assign layout = {1'b1, !flip};
    wire top_only = 1'b0;                   // (both show the touch screen: one screen turns to it in touch mode)
#86 87 1
    output wire [1:0] layout,               // 3 one screen (combined), 2 the bottom screen (SELECT + L or R, each way)
@rtl/pocket/nds_settings.svh
#3 5 0
@rtl/pocket/nds_video.sv
#298 299 1
            end else rgb <= 24'h0;         // (the scaler slot word too: slot 0, the only one)
#285 287 2
        de1 <= de0; hs1 <= hs0; vs1 <= vs0; buf1 <= buf_de; half1 <= buf_x[0];
        lead1 <= lead_de || (buf_de && (k == last_k || !cb_fetch));
#274 281 1
    wire hl = !cb_moves_o && cb_sel && buf_x < 9'd76 && (buf_x < 9'd2 || buf_x > 9'd73 || k < 8'd2 || k > 8'd35);
#272 273 1
    reg de1 = 0, hs1 = 0, vs1 = 0, buf1 = 0, half1 = 0, lead1 = 0, hl1 = 0;
#269 270 0
#266 268 2
    wire de0 = buf_de || live_de || lead_de;
    wire hs0 = (obuf && lc < 4) || (lead_line ? hc >= 16 && hc < 20 : hc < 4 && live_line);
#263 265 0
#242 243 1
    wire live_line = dl >= 3 && dl <= (cb_moves_o ? 9'd146 : 9'd194);
#231 235 4
            lc <= lc + 1'b1;
            if (lc == 12'hFFF) begin
                if (k == last_k) obuf <= 0; else k <= k + 1'b1;                // the last: the pad line
            end
#228 230 1
        else if (line_start && vcount == (cb_moves_o ? 9'd147 : 9'd195)) begin obuf <= 1; k <= 0; lc <= 0; end
#224 225 1
        if (buf_start && k != last_k && cb_fetch && (fetching || ready_line != k)) underruns <= underruns + 1'b1;
#215 221 1
        else if (cb_fetch && (cb_begin || (buf_start && k < last_k - 1'b1))) begin
#208 210 2
                    if (!cb_moves_o && seg != 2'd2) begin seg <= seg + 1'b1; fq <= 0; r_req <= 1; end
                    else begin fetching <= 0; ready_line <= {1'b0, f_k}; end
#204 205 1
            if (cb_we) ring[{f_k[0], cb_dst}] <= r_rdata;
#198 201 3
    wire cb_begin = line_start && vcount == (cb_moves_o ? 9'd146 : 9'd194);
    wire cb_fetch = cb_moves_o || (cb_cmd && !cb_page_o);   // neither: black lines, nothing to fetch
    assign r_addr = {BUF_W[23:15], cb_row, fq, 2'b00};
#195 196 1
    wire [7:0] last_k = cb_moves_o ? 8'd86 : 8'd38;    // the pad line
#186 187 1
    reg [11:0] lc = 0;                      // clk_sys clocks into a buffered line (0..4095)
#180 181 1
    reg [7:0] ready_line = 8'hFF;
#178 179 1
    // ---------------- the bottom screen from SDRAM ----------------
#160 161 1
            if (px_valid && bot_px && px_x == 8'd255) begin
#136 137 1
    // ---------------- the bottom screen to SDRAM ----------------
#134 135 0
#131 132 1
    nds_combine combine (.clk(clk), .reset(reset), .en(1'b1), .frame_end(line_start && vcount == 9'd193),
#111 112 1
    wire live_eng = cb_page ? top_l : !top_l;     // the engine the live screen shows
#86 88 2
        if (line_start && vcount == 0) begin top_a <= swap; cb_page <= cb_mode == 2'd3 || flip; cb_moves <= cb_mode == 2'd2 && !flip; end
        if (line_start && vcount == 2) begin cb_page_o <= cb_page; cb_moves_o <= cb_moves; end
#82 83 0
#69 70 0
#43 48 1
    input wire flip,                        // the bottom screen in place of the combined picture
#14 26 6
// plus 230 is odd.
// One screen, 256 x 230 (10:9, the Pocket's shape), scaler slot 0: the top screen full width and, under it, the touch
// screen's buttons, cut from the bottom screen at 1:1 (nds_combine: Pokemon Platinum's battles); or the bottom screen
// alone when a page of it is up (Bag, party) or with flip (SELECT + L or R, and in touch mode). Rows 0-191 (0-143 with
// the moves up) go out live; the rest are 4,096-clock lines from DS line 195 (147). The bottom screen's lines are
// written to SDRAM (BUF_W, 128 words per line) when they are complete and read back into a two-line ring.
#7 8 1
// HBlank of line n+1. A frame starts at DS line 2 with VS, an
@tools/ds/package.py
#144 158 0
#142 143 1
    # nds_video: one screen, square pixels, the Pocket's own 10:9
@tools/ds/settings.py
#79 81 2
        'Screen Toggle': 'SELECT_LR', 'Cursor Toggle': 'SELECT_ABXY'}
CHECKS = set()   # APF 'check' variables (ids)
#38 49 1
    # (one screen: no Screen Rotation, id 8, nor Fill Single Screen, id 15)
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
assert h.hexdigest() == "bbd33f6bed6f4887d30753f37f603e8e5f5246ce390a570998ce76b09e48a6b8", "one-screen: not the expected result"
for f, t in out.items():
    open(f, "w").write("\n".join(t))
