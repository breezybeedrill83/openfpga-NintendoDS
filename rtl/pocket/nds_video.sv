// SPDX-License-Identifier: MIT
// DS screens to the APF scaler for the DS core (docs/phase2-integration.md,
// "Video"), on clk_sys (67.03 MHz). Phase 1's nds_screens with the test
// pattern replaced by the 2D engine's pixel stream.
//
// The 2D engine draws line n of both engines from the HBlank of DS line n,
// for up to one DS line (rtl/ds/nds_disp.sv), so line n is complete by the
// HBlank of line n+1. A frame starts at DS line 2 with VS, an
// HS four pixel clocks later and one black lead line (the APF scaler drops
// the first DE line after VS); the live screen's line m goes out during DS
// line m+3, from a four-line buffer. A black pad line ends every frame:
// the scaler needs an even number of DE lines per frame (openfpga-PlayStation
// EVEN_LINES: with an odd count it leaves part of a top row unwritten, the
// old red line and the random first-line pixels on #217), and the lead line
// plus 230 is odd.
// One screen, 256 x 230 (10:9, the Pocket's shape), scaler slot 0: the top screen full width and, under it, the touch
// screen's buttons, cut from the bottom screen at 1:1 (nds_combine: the Pokemon games' battles); or the bottom screen
// alone when a page of it is up (Bag, party, a double battle's targets, HeartGold's menus) or with flip (SELECT + L or R, and in touch mode). Rows 0-191 (0-143 with
// the moves up) go out live; the rest are 4,096-clock lines from DS line 195 (147). The bottom screen's lines are
// written to SDRAM (BUF_W, 128 words per line) when they are complete and read back into a two-line ring.
// The top screen is engine A if POWCNT1 bit 15 is set, else engine B
// (taken at DS line 0). In touch mode the cursor is drawn into the bottom
// screen's pixels as they arrive.
// Output: one pixel per four clk_sys (clk_vid = clk_sys / 4, same PLL): the
// outputs change once every four clocks, on the clk_sys edge midway between
// two clk_vid edges (vid_t, a clk_vid toggle, sampled here: it changes on the
// first clk_sys edge after a clk_vid edge, so the outputs change on the
// second), so core_top_ds's clk_vid output registers take each value two
// clk_sys clocks after it changes and two before the next (scripts/
// build_ds.sh: a 2-clock setup window and no same-edge hold race; #578's
// -0.573 ns hold on rgb[4] -> o_rgb[4] came from the free-running phase).
// HS is one pixel clock at each line start; DE covers 256 pixels; RGB is zero outside DE except the pixel clock after DE falls,
// which carries the APF "set scaler slot" word (RGB[23:13] = slot).
`default_nettype none
module nds_video #(parameter [23:0] BUF_W = 24'h38_0000) (
    input wire clk, reset,
    input wire vid_t,                       // toggles on every clk_vid edge (the output phase)
    input wire gen5,                        // the game is Black, White, Black 2 or White 2 (its layout), else a gen 4 one
    input wire bw2,                         // ... Black 2 or White 2 (with gen5)
    input wire [2:0] icon,                  // the game in the DS's GBA slot, a small cartridge in its colour at the picture's bottom left: 0 none (no
                                            // cartridge), 1 any other, 2 Ruby, 3 Sapphire, 4 Emerald, 5 FireRed, 6 LeafGreen
    input wire flip,                        // the other screen: the bottom one, or the top one when a page is up
    output wire page,                       // a page is up (nds_controls: what SELECT + L or R then turns)
    input wire touch, pen,
    input wire [7:0] cur_x, cur_y,
    // the DS
    input wire px_valid, px_eng,
    input wire [7:0] px_line, px_x,
    input wire [17:0] px_rgb,
    input wire line_start,
    input wire [8:0] vcount,
    input wire swap,                        // POWCNT1 bit 15
    output wire frame_pulse,                // one clock at DS line 0
    // SDRAM: bottom-screen writes (single words) and reads (quads), request held until ack
    output reg w_req = 0,
    output wire [23:0] w_addr,
    output wire [31:0] w_data,
    input wire w_ack,
    output reg w_hot = 0,                   // the bottom screen's writer is behind (core_top VW_HOT; see below)
    output reg r_req = 0,
    output wire [23:0] r_addr,
    input wire r_ack,
    input wire r_rvalid,
    input wire [31:0] r_rdata,
    output reg [15:0] underruns = 0,
    // video, valid for four clocks each
    output reg [23:0] rgb = 0,
    output reg de = 0, hs = 0, vs = 0
);
    // ---------------- DS raster (from the DS's own line starts) ----------------
    reg [12:0] hc = 0;                      // clk_sys clocks into the DS line (0..4259)
    reg [8:0] dl = 0;
    wire [1:0] cb_mode;                     // combined: what the last whole frame showed (nds_combine)
    assign page = cb_mode == 2'd3;
    wire cb_cmd, cb_sel, cb_ask, cb_no, cb_ball;
    wire [1:0] cb_kind, cb_cur;
    reg cb_page = 0, cb_moves = 0;          // ... taken for the frame being drawn (line 0) / sent (line 2)
    reg cb_page_o = 0, cb_moves_o = 0;
    reg top_a = 0;                          // engine A is the top screen at line 0 (NDS_SWAP_LINE0_MUT: the frame's)
    always @(posedge clk) begin
        if (line_start) begin hc <= 0; dl <= vcount; end
        else if (hc != 13'h1FFF) hc <= hc + 1'b1;
        if (line_start && vcount == 0) begin top_a <= swap; cb_page <= touch || ((cb_mode == 2'd3) ^ flip); cb_moves <= cb_mode == 2'd2 && !flip; end
        if (line_start && vcount == 2) begin cb_page_o <= cb_page; cb_moves_o <= cb_moves; end
        if (reset) begin hc <= 0; dl <= 0; end
    end
    assign frame_pulse = line_start && vcount == 0;

    // ---------------- pixels in ----------------
    // px_eng: 0 engine A, 1 engine B (nds_disp). POWCNT1 bit 15 puts engine A
    // on the upper screen (#72/#87 had the mapping inverted). It applies per
    // scanline, as on the DS (hwref swapline v1: a write in line n routes line
    // n and the lines after it; one in line 0 the whole frame): a line takes
    // the bit as it is at its first pixel (nds_disp draws line n in line n's
    // HBlank, both engines' pixels tagged px_line) and keeps it for that line
    // on both screens (the live one and the SDRAM bottom buffer)
    reg [7:0] sw_line = 8'hFF;              // the line whose bit is held
    reg sw_held = 0;
    wire new_px_line = px_line != sw_line;
`ifdef NDS_SWAP_LINE0_MUT
    wire top_l = top_a;                     // (mutation: the frame's bit, latched at line 0, as before)
`else
    // Each consumer already gates its write with px_valid.
    wire top_l = new_px_line ? swap : sw_held;
`endif
    always @(posedge clk) if (px_valid && new_px_line) begin sw_line <= px_line; sw_held <= swap; end
    wire bot_px = px_eng == top_l;
    wire live_eng = cb_page ? top_l : !top_l;     // the engine the live screen shows
    // the cursor (2026-11-15): a white cross (arms 5 px) with a 1 px black outline and the
    // centre pixel left transparent; with the pen down the colours swap. The offsets are 9-bit, so
    // the cross stops at the screen's edges (an 8-bit offset wrapped a cursor at x 251-255 onto x 0-4)
    // CURSOR_BEGIN
    wire [8:0] sx = {1'b0, px_x} - {1'b0, cur_x}, sy = {1'b0, px_line} - {1'b0, cur_y};
    wire ax0 = sx == 9'd0, ay0 = sy == 9'd0;
    wire ax1 = sx <= 9'd1 || sx >= 9'd511, ay1 = sy <= 9'd1 || sy >= 9'd511;
    wire ax5 = sx <= 9'd5 || sx >= 9'd507, ay5 = sy <= 9'd5 || sy >= 9'd507;
    wire ax6 = sx <= 9'd6 || sx >= 9'd506, ay6 = sy <= 9'd6 || sy >= 9'd506;
    wire cur_core = (ay0 && ax5) || (ax0 && ay5);           // the white cross
    wire cur_area = ((ay1 && ax6) || (ax1 && ay6)) && !(ax0 && ay0);     // the cross and its outline, not the centre
    // CURSOR_END
    wire cursor = touch && bot_px && cur_area;
    wire [17:0] pix = cursor ? ((cur_core ^ pen) ? 18'h3FFFF : 18'h00000) : px_rgb;     // white / black

    // live screen: four lines
    reg [17:0] live [0:1023];
    always @(posedge clk) if (px_valid && px_eng == live_eng) live[{px_line[1:0], px_x}] <= pix;

    nds_combine combine (.clk(clk), .reset(reset), .gen5(gen5), .bw2(bw2), .frame_end(line_start && vcount == 9'd193),
        .px_valid(px_valid), .bot_px(bot_px), .px_line(px_line), .px_x(px_x), .px_rgb(px_rgb),
        .mode(cb_mode), .cmd(cb_cmd), .ask(cb_ask), .kind(cb_kind), .sel(cb_sel), .cur(cb_cur), .sel_no(cb_no), .ball(cb_ball));

    // ---------------- the bottom screen to SDRAM ----------------
    // two-line stage of RGB565 pairs; a line is written once its x = 255 is in
    reg [31:0] stage [0:255];
    reg [15:0] even_pix = 0;
    wire [15:0] p565 = {pix[5:1], pix[11:6], pix[17:13]};
    reg [7:0] w_line = 0, w_next = 0;
    reg [6:0] wi = 0;
    reg w_busy = 0, w_pend = 0, w_rd = 0;
    reg [31:0] stage_q = 0;
    // a request's address and data are its counters' and the stage RAM's output, held until it's taken
    // (the buffer's base has no bits below the line: no adders)
    assign w_addr = {BUF_W[23:15], w_line, wi};
    assign w_data = stage_q;
    always @(posedge clk) begin
        if (px_valid && bot_px) begin
            if (!px_x[0]) even_pix <= p565;
            else stage[{px_line[0], px_x[7:1]}] <= {p565, even_pix};
        end
        stage_q <= stage[{w_line[0], wi}];
    end
    always @(posedge clk) begin
        if (w_ack) w_req <= 0;
        if (reset) begin w_busy <= 0; w_pend <= 0; w_req <= 0; end
        else begin
            if (px_valid && bot_px && px_x == 8'd255) begin
                if (w_busy) begin w_pend <= 1; w_next <= px_line; end
                else begin w_busy <= 1; w_line <= px_line; wi <= 0; w_rd <= 1; end
            end
            if (w_busy) begin
                if (w_rd) w_rd <= 0;                        // stage_q follows {w_line, wi}
                else if (!w_req) begin
                    w_req <= 1;
                end else if (w_ack) begin
                    if (wi == 7'd127) begin
                        if (w_pend) begin w_pend <= 0; w_line <= w_next; wi <= 0; w_rd <= 1; end
                        else w_busy <= 0;
                    end else begin wi <= wi + 1'b1; w_rd <= 1; end
                end
            end
        end
    end

    // The writer is behind once a later bottom line's pixels arrive, or a second line waits, while a line is still
    // being copied; it stays so until a line ends with none pending. Behind, the line copy is overtaken: the stage holds
    // two lines, so line n + 2's pixels overwrite line n's words not yet copied (core_top VW_HOT: then the 3D ring adds
    // no blocks to the write FIFO and the SDRAM controller runs the chain before waiting ports)
    always @(posedge clk)
        if (reset || !w_busy) w_hot <= 1'b0;
        else if (w_ack && wi == 7'd127) w_hot <= w_pend;
        else if (w_pend || (px_valid && bot_px && px_line != w_line)) w_hot <= 1'b1;

    // ---------------- the bottom screen from SDRAM ----------------
    reg [31:0] ring [0:255];
    reg [7:0] ready_line = 8'hFF;
    reg [4:0] fq = 0;
    reg [1:0] fw = 0;
    reg fetching = 0;
    reg obuf = 0;
    reg [7:0] k = 0;
    reg [11:0] lc = 0;                      // clk_sys clocks into a buffered line (0..4095)
    wire buf_start = obuf && lc == 0;
    // combined: each line is put together from up to three source rows (seg: FIGHT, BAG and POKeMON, RUN), a whole
    // row fetched for each and only the words that show written, to their place in the line (nds_combine_map)
    reg [1:0] seg = 0;
    reg [6:0] f_k = 0;                      // combined: the line being fetched
    wire [7:0] cb_row;
    wire [6:0] cb_dst;
    wire cb_we;
    wire [7:0] last_k = cb_moves_o ? 8'd86 : 8'd38;    // the pad line
    nds_combine_map cmap (.clk(clk), .gen5(gen5), .bw2(bw2), .ball(cb_ball), .moves(cb_moves_o || cb_ask), .k(f_k[6:0]), .seg(cb_ask && !cb_moves_o ? cb_kind : seg), .word({fq, fw}), .seg_start(r_req && fq == 0), .take(r_rvalid),
        .row(cb_row), .dst(cb_dst), .we(cb_we));
    wire cb_begin = line_start && vcount == (cb_moves_o ? 9'd146 : 9'd194);
    wire cb_fetch = cb_moves_o || (cb_cmd && !cb_page_o);   // neither: black lines, nothing to fetch
    assign r_addr = {BUF_W[23:15], cb_row, fq, 2'b00};
    always @(posedge clk) begin
        if (r_ack) r_req <= 0;
        if (r_rvalid) begin
            if (cb_we) ring[{f_k[0], cb_dst}] <= r_rdata;
            fw <= fw + 1'b1;
            if (fw == 2'd3) begin
                if (fq == 5'd31) begin
                    if (!cb_moves_o && !cb_ask && seg != 2'd2) begin seg <= seg + 1'b1; fq <= 0; r_req <= 1; end
                    else begin fetching <= 0; ready_line <= {1'b0, f_k}; end
                end
                else begin fq <= fq + 1'b1; r_req <= 1; end
            end
        end
        if (reset) begin fetching <= 0; r_req <= 0; ready_line <= 8'hFF; end
        else if (cb_fetch && (cb_begin || (buf_start && k < last_k - 1'b1))) begin
            f_k <= buf_start ? k[6:0] + 1'b1 : 7'd0; seg <= 0; fq <= 0; fw <= 0; fetching <= 1;
            r_req <= 1;
        end
        if (buf_start && k != last_k && cb_fetch && (fetching || ready_line != k)) underruns <= underruns + 1'b1;
    end
    always @(posedge clk) begin
        if (reset) begin obuf <= 0; k <= 0; lc <= 0; end
        else if (line_start && vcount == (cb_moves_o ? 9'd147 : 9'd195)) begin obuf <= 1; k <= 0; lc <= 0; end
        else if (obuf) begin
            lc <= lc + 1'b1;
            if (lc == 12'hFFF) begin
                if (k == last_k) obuf <= 0; else k <= k + 1'b1;                // the last: the pad line
            end
        end
    end

    // ---------------- output (one pixel per four clocks) ----------------
    reg vt_s = 0, vt_d = 0;
    always @(posedge clk) begin vt_s <= vid_t; vt_d <= vt_s; end
    wire ph = vt_s != vt_d;                 // the clock after the one that saw a clk_vid edge
    wire live_line = dl >= 3 && dl <= (cb_moves_o ? 9'd146 : 9'd194);
    wire [7:0] m = dl[7:0] - 8'd3;
    // the pixel counters' subtractions, two bits wider: their top bits are the 256-pixel DE windows
    // (lc 240..1263, hc 400..1423), so no compares
    wire [9:0] buf_d = lc[11:2] - 10'd60;
    wire [10:0] live_d = hc[12:2] - 11'd100;
`ifdef NDS_VIDEO_WIN_MUT
    wire hc_win = live_d[9:8] == 2'd0;                  // (mutant: one window bit dropped)
`else
    wire hc_win = live_d[10:8] == 3'd0;
`endif
    wire buf_de = obuf && buf_d[9:8] == 2'd0;
    wire [8:0] buf_x = buf_d[8:0];
    wire live_de = live_line && hc_win;
    wire [8:0] live_x = live_d[8:0];
    // VS on DS line 2, its HS four pixels later (APF: HS at least 3 clocks
    // after VS; on the same clock openfpga-PlayStation saw a stray row above the
    // picture), then one black lead DE line: the APF scaler drops the first
    // DE line after VS (openfpga-PlayStation LEAD_LINE), and without it the top row was
    // lost and a coloured row showed at the top (#65 green, #72/#87 red)
    wire lead_line = dl == 2;
    wire lead_de = lead_line && hc_win;
    wire de0 = buf_de || live_de || lead_de;
    wire hs0 = (obuf && lc < 4) || (lead_line ? hc >= 16 && hc < 20 : hc < 4 && live_line);
    wire vs0 = lead_line && hc < 4;
    reg [31:0] ring_q = 0;
    reg [17:0] live_q = 0;
    reg de1 = 0, hs1 = 0, vs1 = 0, buf1 = 0, half1 = 0, lead1 = 0, hl1 = 0;
    // the combined layout marks the chosen button itself: the game's own corners round it are not in the cut. Gen 4: FIGHT
    // or a prompt's; gen 5: the command the cursor is on. Its place in the strip (sim/pocket/combine/gen5.py TILE)
    reg [7:0] t_a, t_z;
    always @* case (cb_cur)
        2'd0: begin t_a = 8'd0;   t_z = bw2 ? 8'd87 : 8'd75;  end
        2'd1: begin t_a = bw2 ? 8'd88 : 8'd76;  t_z = bw2 ? 8'd137 : 8'd127; end
        2'd2: begin t_a = bw2 ? 8'd138 : 8'd128; t_z = bw2 ? 8'd189 : 8'd179; end
        default: begin t_a = bw2 ? 8'd190 : 8'd180; t_z = 8'd255; end
    endcase
    wire [8:0] t_d = buf_x - {1'b0, t_a}, t_e = {1'b0, t_z} - buf_x;
    wire hl = !cb_moves_o && cb_sel && (cb_ask
        ? (k >= 8'd19) == cb_no && (buf_x < 9'd2 || buf_x > 9'd253 || k < 8'd2 || k == 8'd18 || k == 8'd19 || k == 8'd20 || k == 8'd37)
        : !t_d[8] && !t_e[8] && (t_d < 9'd2 || t_e < 9'd2 || k < 8'd2 || k > 8'd35));
    // the cartridge: x 2-27, rows 212-227 of the picture's 230 in every view (k 20-35, with the moves up 68-83: the same low four bits).
    // A digit a pixel: 0 black, 1 the case's light edge, 2 the case, 3 its dark edge, 4 the label's frame, 5 the label
    reg [77:0] ic_r;
    always @* case (k[3:0])
        4'd4: ic_r = 78'o00011111111111111111111000;
        4'd5: ic_r = 78'o01122222222222222222222330;
        4'd6: ic_r = 78'o12222222222222222222222223;
        4'd7: ic_r = 78'o12223333333333333333332223;
        4'd8: ic_r = 78'o12223222222222222222232223;
        4'd9: ic_r = 78'o12223333333333333333332223;
        4'd10: ic_r = 78'o12222222222222222222222223;
        4'd11: ic_r = 78'o12244444444444444444444223;
        4'd12: ic_r = 78'o12245555555555555555554223;
        4'd13: ic_r = 78'o12245222255555555555554223;
        4'd14: ic_r = 78'o12245222255555555555554223;
        4'd15: ic_r = 78'o03345555555555555555554330;
        4'd0: ic_r = 78'o01245555555555555555554230;
        4'd1: ic_r = 78'o01244444444444444444444230;
        4'd2: ic_r = 78'o01222222222222222222222230;
        4'd3: ic_r = 78'o03333333333333333333333330;
    endcase
    wire [6:0] ic_k = k[6:0] - (cb_moves_o ? 7'd68 : 7'd20);
    wire [8:0] ic_x = 9'd27 - buf_x;
    reg ic1 = 0;
    reg [2:0] ic_c = 0;
    reg [23:0] ic_rgb;
    always @* if (ic_c[2]) ic_rgb = ic_c[0] ? 24'hC8C8D0 : 24'hF0F0E8; else case ({icon, ic_c[1:0]})
        5'd5: ic_rgb = 24'hB0B0C8;    // any
        5'd6: ic_rgb = 24'h80809A;    // any
        5'd7: ic_rgb = 24'h4C4C62;    // any
        5'd9: ic_rgb = 24'hF07088;    // Ruby
        5'd10: ic_rgb = 24'hC01838;    // Ruby
        5'd11: ic_rgb = 24'h700820;    // Ruby
        5'd13: ic_rgb = 24'h78A8F8;    // Sapphire
        5'd14: ic_rgb = 24'h2050D0;    // Sapphire
        5'd15: ic_rgb = 24'h102878;    // Sapphire
        5'd17: ic_rgb = 24'h60E0A0;    // Emerald
        5'd18: ic_rgb = 24'h109058;    // Emerald
        5'd19: ic_rgb = 24'h085030;    // Emerald
        5'd21: ic_rgb = 24'hFFA070;    // FireRed
        5'd22: ic_rgb = 24'hE84818;    // FireRed
        5'd23: ic_rgb = 24'h902808;    // FireRed
        5'd25: ic_rgb = 24'hC8F078;    // LeafGreen
        5'd26: ic_rgb = 24'h70C030;    // LeafGreen
        5'd27: ic_rgb = 24'h407018;    // LeafGreen
        default: ic_rgb = 24'h000000;
    endcase
    always @(posedge clk) begin
        ic1 <= icon != 3'd0 && ic_k[6:4] == 3'd0 && ic_x[8:5] == 4'd0 && ic_x[4:0] < 5'd26;
        ic_c <= ic_r[7'(ic_x[4:0]) * 7'd3 +: 3];
        hl1 <= hl;
        ring_q <= ring[{k[0], buf_x[7:1]}];
        live_q <= live[{m[1:0], live_x[7:0]}];
        de1 <= de0; hs1 <= hs0; vs1 <= vs0; buf1 <= buf_de; half1 <= buf_x[0];
        lead1 <= lead_de || (buf_de && (k == last_k || !cb_fetch));
        if (ph) begin
            de <= de1; hs <= hs1; vs <= vs1;
            if (de1) begin
                if (buf1 && ic1) rgb <= ic_rgb;
                else if (lead1) rgb <= 24'h0;
                else if (buf1 && hl1) rgb <= 24'hFFFFFF;
                else if (buf1) begin
                    reg [15:0] c;
                    c = half1 ? ring_q[31:16] : ring_q[15:0];
                    rgb <= {c[15:11], c[15:13], c[10:5], c[10:9], c[4:0], c[4:2]};
                end else
                    rgb <= {live_q[5:0], live_q[5:4], live_q[11:6], live_q[11:10], live_q[17:12], live_q[17:16]};
            end else rgb <= 24'h0;         // (the scaler slot word too: slot 0, the only one)
        end
    end
endmodule
`default_nettype wire
