// SPDX-License-Identifier: GPL-3.0-or-later
// The combined layout (nds_video): which touch-screen panel a Pokemon battle has up, told from a few pixels of the
// finished picture (nds_combine_map.sv: where each shown pixel is cut from). nds_combine4: Diamond, Pearl, Platinum,
// HeartGold and SoulSilver; nds_combine5: Black and White, and with bw2 Black 2 and White 2. gen5 (the ROM's game code, nds_apf_host) picks one; the other
// is held in reset. The panels' colours and places were first measured by FullDex (https://github.com/mamesj/fulldex,
// GPLv3, frontend/main.cpp gen4BattleInput, frontend/bw1.h BattleStripClassic); Black's shades in DSperate, White 2's in melonDS.
// Reference models: sim/pocket/combine/gen4.py, gen5.py (sim/pocket/combine/run.sh compares every pixel).
`default_nettype none
module nds_combine4 (
    input wire clk, reset, en,
    input wire frame_end,                   // both screens are drawn
    input wire px_valid, bot_px,
    input wire [7:0] px_line, px_x,
    input wire [17:0] px_rgb,               // {b, g, r}
    output reg [1:0] mode = 0,              // 0 top screen, 1 commands, 2 moves, 3 a touch-screen page (Bag, party)
    output wire cmd,                        // the commands are up (mode 1)
    output reg ask = 0,                     // ... and they are one full-width strip:
    output reg [1:0] kind = 0,              // 1 a prompt's two buttons (YES/NO, "Use next Pokemon" ...), 2 the first battle's
                                            // FIGHT, the only button there, 3 HeartGold's and SoulSilver's YES/NO outside battles
    output reg sel = 0,                     // FIGHT, or one of the prompt's, is the chosen one
    output reg sel_no = 0,                  // ... the prompt's lower one
    output reg ball = 0                     // FIGHT's button says BALL (Safari Zone, Pal Park): no icon, its label in the middle
);
    wire [5:0] r = px_rgb[5:0], g = px_rgb[11:6], b = px_rgb[17:12];
    // Diamond and Pearl draw the same panels with darker insides, always the same shades: FIGHT and YES {38, 20, 20},
    // RUN and CANCEL {10, 20, 28}, NO {8, 16, 20}.
    wire red    = (r >= 6'd46 && g < 6'd30 && b < 6'd30) || (r[5:2] == 4'd9 && g[5:2] == 4'd5 && b[5:2] == 4'd5);
    // (little red in either: the plain touch screens of Diamond and Pearl's overworld {26, 38, 44} and party {24, 36, 46},
    // and of the introduction's help pages {26, 28, 60}, are no buttons)
    wire blue   = r < 6'd16 && ((b >= 6'd38 && g >= 6'd23 && g < 6'd50) || (r[5:2] == 4'd2 && g[5:3] == 3'd2 && b[5:4] == 2'd1 && b[3:2] != 2'd0));
    wire white  = r >= 6'd59 && g >= 6'd59 && b >= 6'd59;
    wire [6:0] rg = {1'b0, r} - {1'b0, g} + 7'd2, rb = {1'b0, r} - {1'b0, b} + 7'd2;
    wire grey   = r >= 6'd23 && r < 6'd50 && rg < 7'd5 && rb < 7'd5;
    reg s_red = 0, s_r2 = 0, s_b0 = 0, s_b1 = 0, s_b2 = 0, s_sel = 0, s_g0 = 0, s_g1 = 0, s_w = 0, s_ob = 0, s_y = 0, s_n = 0, s_gap = 0,
        s_c0 = 0, s_c1 = 0, s_mark = 0, s_green = 0, s_q0 = 0, s_q1 = 0, s_ball = 0, s_k = 0;
    // A battle's Bag and party dim the message box to 9/16, {35, 35, 35}, and keep it; the battle's end fades it to black
    // in 16 steps of two frames, two of them in 32-39 (pokeplatinum battle_display.c). So: this grey for 8 frames.
    wire mid  = grey && r[5:3] == 3'd4;
    wire dark = r < 6'd4 && g < 6'd4 && b < 6'd4;
    reg [2:0] gc = 0;
    // Outside battles, HeartGold and SoulSilver: their menu is on the touch screen, at rest {6, 50, 28} at its left; while it
    // is in use a curtain {56, 58, 58} covers the top screen's foot. A message that waits for the touch screen has a mark
    // {62, 46, 48} in its box, on for 48 frames and off for 16 (Diamond, Pearl and Platinum too: the introduction, names).
    wire curtain = r[5:1] == 5'd28 && g[5:1] == 5'd29 && b[5:1] == 5'd29;
    wire pink    = r[5:2] == 4'd15 && g[5:2] == 4'd11 && b[5:2] == 4'd12;
    wire rest    = r[5:2] == 4'd1 && g[5:1] == 5'd25 && b[5:2] == 4'd7;
    reg look = 0;                           // the menu or what it opened is up, until it is at rest again
    reg [4:0] mk = 0;                       // frames since the mark was on, from 17
    reg mk2 = 0;                            // ... and it has come on again: no panel that is known is up with it
    reg [6:0] hold = 0;                     // frames after a panel or page in which a page may open
    always @(posedge clk) if (px_valid) begin
        if (bot_px) case ({px_line, px_x})
            {8'd27, 8'd2}:    s_sel <= red;
            {8'd60, 8'd128}:  s_red <= red;
            {8'd130, 8'd40}:  s_ob <= blue;
            {8'd60, 8'd48}:   s_r2 <= red;      // (the Bag's Poke Ball, outside battles, is red at x 128 alone)
            {8'd83, 8'd113}:  s_ball <= red;    // the F of FIGHT
            {8'd85, 8'd20}:   s_q0 <= grey;     // the lower halves of the white YES and NO
            {8'd133, 8'd20}:  s_q1 <= grey;
            {8'd100, 8'd10}:  s_green <= rest;
            {8'd50, 8'd124}:  s_gap <= g[5];    // a move's outline, or the background between two targets
            {8'd42, 8'd9}:    s_y <= red;       // the cursor's corner on the upper button, on the lower one
            {8'd113, 8'd9}:   s_n <= red;
            {8'd166, 8'd40}:  s_b0 <= blue;
            {8'd166, 8'd128}: s_b1 <= blue;
            {8'd166, 8'd216}: s_b2 <= blue;
            default: ;
        endcase
        else case ({px_line, px_x})
            {8'd175, 8'd220}: s_mark <= pink;
            {8'd184, 8'd120}: begin s_g0 <= mid; s_c0 <= curtain; end
            {8'd184, 8'd200}: begin s_g1 <= mid; s_w <= white; s_c1 <= curtain; s_k <= dark; end
            default: ;
        endcase
    end
    wire is_ask = s_red && s_ob, is_fight = s_red && s_r2 && !s_ob;
    wire is_four = s_b0 && s_b1 && s_b2, is_mov = is_four && !s_gap;       // else a double battle's targets: the whole page
    reg [1:0] lone = 0;                     // FIGHT has been alone: the other buttons can come two frames after it
    wire battle = is_ask || is_fight || is_four;
    wire is_yn = !battle && hold == 0 && (s_mark || mk > 5'd1) && s_q0 && s_q1;
    wire is_look = s_green ? s_c0 && s_c1 : look;
    wire over = s_k;                        // the battle is over, or not yet there: no page of it
    wire still = s_g0 && s_g1;
    wire is_bag = hold != 0 && !s_green && !over && ((still && gc == 3'd7) || (mode == 2'd3 && !s_w));     // a battle's Bag or party
    wire is_mk2 = mk != 0 && (mk2 || (s_mark && !mk[4] && hold == 0));
    wire is_page = is_look || is_bag || (is_mk2 && !s_green);
    assign cmd = mode == 2'd1;
    always @(posedge clk)
        if (reset || !en) begin mode <= 0; hold <= 0; ask <= 0; kind <= 0; sel <= 0; sel_no <= 0; look <= 0; mk <= 0; mk2 <= 0; lone <= 0; ball <= 0; gc <= 0; end
        else if (frame_end) begin
            ask <= is_ask || is_yn || !s_b1; kind <= {!is_ask, is_ask || is_yn};
            sel <= is_ask ? s_y || s_n : is_fight && s_b1 && s_sel; sel_no <= s_n;
            lone <= is_fight && !s_b1 ? {lone[0], 1'b1} : 2'd0; ball <= s_ball;
            mode <= is_ask || (is_fight && (s_b1 || lone[1])) || is_yn ? 2'd1 : is_mov ? 2'd2 : is_four || is_page ? 2'd3 : 2'd0;
            look <= is_look; gc <= !still ? 3'd0 : gc != 3'd7 ? gc + 1'b1 : gc;
            if (s_mark) mk <= 5'd17; else if (mk != 0) mk <= mk - 1'b1;
            mk2 <= is_mk2 && !battle && !is_yn && !is_look && !is_bag;
            if (battle || is_bag) hold <= 7'd120;
            else if (over) hold <= 0;
            else if (hold != 0) hold <= hold - 1'b1;
        end
endmodule

module nds_combine5 (
    input wire clk, reset, en,
    input wire bw2,                         // Black 2 or White 2: other panels, and the menus outside battles
    input wire frame_end,                   // both screens are drawn
    input wire px_valid, bot_px,
    input wire [7:0] px_line, px_x,
    input wire [17:0] px_rgb,               // {b, g, r}
    output reg [1:0] mode = 0,              // 0 top screen, 1 commands, 2 moves (or targets, or a two-bar prompt), 3 a
                                            // touch-screen page (Bag, party)
    output wire cmd,                        // the commands are up (mode 1)
    output wire ask,                        // (BreezyDS's prompts and kinds: not in Black and White's layout)
    output wire [1:0] kind,
    output reg sel = 0,                     // the game's cursor is on a command ...
    output reg [1:0] cur = 0,               // ... this one: 0 FIGHT, 1 BAG, 2 RUN, 3 POKeMON
    output wire sel_no, ball
);
    assign ask = 1'b0, kind = 2'd0, sel_no = 1'b0, ball = 1'b0;
    wire [5:0] r = px_rgb[5:0], g = px_rgb[11:6], b = px_rgb[17:12];
    // the command menu: the Poke Ball's red {44, 0, 10} above FIGHT, the light {54, 54, 56} under it, BAG's dark inside {8, 8, 8}
    wire red    = r >= 6'd40 && g < 6'd4 && b >= 6'd6 && b < 6'd14;
    wire light  = r >= 6'd50 && g >= 6'd50 && b >= 6'd52;
    wire dark   = r < 6'd12 && g < 6'd12 && b < 6'd12;
    // the moves: the first one's white outline, the opened Ball's dark {20, 18, 18}
    wire white  = r >= 6'd60 && g >= 6'd60 && b >= 6'd60;
    wire mdark  = r[5:1] == 5'd10 && g[5:1] == 5'd9 && b[5:1] == 5'd9;
    // the touch screen's status bar (clock, IR, ONLINE, WIRELESS) {6, 6, 6}: on the commands, the moves, the dimmed Ball
    // while a turn runs and every change between them, not on the Bag or the party
    wire dim    = r[5:1] == 5'd3 && g[5:1] == 5'd3 && b[5:1] == 5'd3;
    wire black  = r < 6'd4 && g < 6'd4 && b < 6'd4;
    // the cursor: magenta brackets {62, 0, 36} at a button's corners, pulsing a pixel in and out
    wire mag    = r >= 6'd58 && g < 6'd8 && b >= 6'd30 && b < 6'd42;
    // the battle's message box on the top screen: its red line, over whatever is behind it {37, 19, 18}
    wire [6:0] rg = {1'b0, r} - {1'b0, g}, gb = {1'b0, g} - {1'b0, b} + 7'd2;
    wire mline  = !rg[6] && rg >= 7'd12 && gb < 7'd5;
    reg s_red = 0, s_lt = 0, s_dk = 0, s_w = 0, s_md = 0, s_ml = 0, s_d0 = 0, s_d1 = 0, s_b0 = 0, s_b1 = 0, s_mb = 0, s_end = 0;
    // Black 2 and White 2: BAG's yellow {62, 50, 10}, RUN's blue {8, 40, 62} (the move list's way back too), POKeMON's green
    // {28, 54, 12}, the move list's ground {14, 14, 14}; the dimmed Ball {14, 4, 4} while a turn runs; the cursor {58, 28, 36}
    wire yel    = r >= 6'd56 && g[5:3] == 3'd6 && b < 6'd16;
    wire blu    = r < 6'd16 && g[5:3] == 3'd5 && b >= 6'd56;
    wire grn    = r[5:3] == 3'd3 && g[5:3] == 3'd6 && b[5:3] == 3'd1;
    wire gnd    = r[5:1] == 5'd7 && g[5:1] == 5'd7 && b[5:1] == 5'd7;
    wire dball  = r[5:1] == 5'd7 && g[5:1] == 5'd2 && b[5:1] == 5'd2;
    wire pnk    = r[5:1] == 5'd29 && g[5:1] == 5'd14 && b[5:1] == 5'd18;
    reg w_y = 0, w_b = 0, w_g = 0, w_bk = 0, w_gd = 0, w_id = 0;
    // Outside battles (White 2): the X menu puts a white bar with a dark arrow {20, 20, 20} at the top screen's foot; its pages,
    // and the PC's, have a bar at the touch screen's foot, dark grey {18, 18, 18} at its upper edge and black at its lower
    // one, seen best at the right edge; and both screens are black between them
    wire arrow  = r[5:1] == 5'd10 && g[5:1] == 5'd10 && b[5:1] == 5'd10;
    wire edge_  = r[5:1] == 5'd9 && g[5:1] == 5'd9 && b[5:1] == 5'd9;
    reg f_w0 = 0, f_w1 = 0, f_w2 = 0, f_a = 0, f_e = 0, f_l = 0, f_k0 = 0, f_k1 = 0, f_k2 = 0;
    reg [3:0] c = 0;                        // the cursor's colour seen in each button's window this frame
    always @(posedge clk) if (px_valid) begin
        if (bot_px)
            case ({px_line, px_x})
                {8'd40, 8'd128}:  begin s_red <= red; s_md <= mdark; end
                {8'd125, 8'd128}: s_lt <= light;
                {8'd170, 8'd40}:  begin s_dk <= dark; s_ml <= light; end
                {8'd60, 8'd20}:   s_w <= white;
                {8'd4, 8'd40}:    s_d0 <= dim;
                {8'd4, 8'd128}:   s_d1 <= dim;
                {8'd100, 8'd128}: s_b0 <= black;
                {8'd150, 8'd128}: s_b1 <= black;
                {8'd60, 8'd128}:  w_id <= dball;
                {8'd160, 8'd60}:  w_y <= yel;
                {8'd173, 8'd128}: w_b <= blu;
                {8'd160, 8'd185}: begin w_g <= grn; w_bk <= blu; end
                {8'd126, 8'd128}: w_gd <= gnd;
                {8'd172, 8'd255}: f_e <= edge_;
                {8'd188, 8'd255}: f_l <= black;
                default: ;
            endcase
        else case ({px_line, px_x})
            {8'd188, 8'd128}: begin s_mb <= mline; s_end <= black || white; f_k0 <= black; end
            {8'd176, 8'd20}:  begin f_w0 <= white; f_k1 <= black; end
            {8'd188, 8'd20}:  f_w1 <= white;
            {8'd182, 8'd128}: f_a <= arrow;
            {8'd184, 8'd200}: begin f_w2 <= white; f_k2 <= black; end
            default: ;
        endcase
    end
    always @(posedge clk)
        if (reset || frame_end) c <= 0;
        else if (px_valid && bot_px && bw2) begin
            if (pnk && px_line == 8'd29  && px_x[7:3] == 5'd0)  c[0] <= 1'b1;
            if (pnk && px_line == 8'd149 && px_x[7:3] == 5'd0)  c[1] <= 1'b1;
            if (pnk && px_line == 8'd157 && px_x[7:3] == 5'd11) c[2] <= 1'b1;
            if (pnk && px_line == 8'd149 && px_x[7:3] == 5'd22) c[3] <= 1'b1;
        end else if (px_valid && bot_px && mag) begin
            if (px_line == 8'd25 && px_x[7:3] == 5'd1)  c[0] <= 1'b1;       // FIGHT: x 8-15
            if (px_line == 8'd145 && px_x[7:3] == 5'd1) c[1] <= 1'b1;       // BAG
            if (px_line == 8'd153 && px_x[7:3] == 5'd12) c[2] <= 1'b1;      // RUN: x 96-103
            if (px_line == 8'd145 && px_x[7:3] == 5'd23) c[3] <= 1'b1;      // POKeMON: x 184-191
        end
    reg [6:0] hold = 0;                     // frames after the commands or moves in which a page may open
    wire is_cmd = bw2 ? w_y && w_b && w_g : s_red && s_lt && s_dk;
    wire is_mov = bw2 ? w_bk && w_gd && !w_y : s_w && s_md && s_ml;
    wire idle = bw2 && w_id && s_d0 && s_d1;            // a turn runs
    // a page is one when it has looked so for 16 frames: a battle's fade does for a few. The message box's line black or
    // white: the battle is over, and nothing after it is a page
    reg [3:0] pc = 0;
    wire blk = s_b0 && s_b1 && f_l && f_k0 && f_k1 && f_k2;     // both screens are black
    wire pg = hold != 0 && (bw2 || (!s_end && s_mb)) && !is_cmd && !is_mov && !(s_d0 && s_d1) && !(s_b0 && s_b1);
    wire is_page = pg && pc == 4'd15;
    // a button that is pressed flashes, and its panel dims, for 6 to 8 frames: the panel stays until it is known again
    wire keep = bw2 && (mode == 2'd1 || mode == 2'd2) && s_d0 && s_d1 && !w_id && !is_cmd && !is_mov && pc != 4'd15;
    // the menus outside battles, from the X menu's bar or a page's until the field is back. After every black change it must
    // show again that a page is up, in 16 frames; but for the first one after the X menu (the Pokedex opens with a Ball)
    wire bar = f_w0 && f_w1 && f_w2 && f_a, foot = f_e && f_l;
    reg look = 0, sub = 0, ok = 0, was = 0, fst = 0;    // up; behind a black change; a page's bar was seen since it; black last; the first
    reg [3:0] lt = 0;
    assign cmd = mode == 2'd1;
    always @(posedge clk)
        if (reset || !en) begin mode <= 0; hold <= 0; pc <= 0; sel <= 0; cur <= 0; look <= 0; sub <= 0; ok <= 0; was <= 0; fst <= 0; lt <= 0; end
        else if (frame_end) begin
            was <= blk;
            if (is_cmd || is_mov || idle) begin look <= 0; sub <= 0; end
            else if (bar) begin look <= 1'b1; sub <= 0; end
            else if (blk) begin
                if (!was) begin fst <= look && !sub; sub <= 1'b1; ok <= 0; lt <= 0; end
            end else if (!sub) begin if (s_b0 && s_b1) look <= 0; end       // the X menu closes: the touch screen alone goes black
            else if (foot) begin look <= 1'b1; ok <= 1'b1; end
            else if (!ok && !fst) begin
                lt <= lt + 1'b1;
                if (lt == 4'd15) begin look <= 0; sub <= 0; end
            end
            mode <= is_cmd ? 2'd1 : is_mov ? 2'd2 : keep ? mode : is_page || look ? 2'd3 : 2'd0;
            if (!keep) sel <= is_cmd && c != 0;
            if (!keep) cur <= c[3] ? 2'd3 : c[2] ? 2'd2 : c[1] ? 2'd1 : 2'd0;
            pc <= !pg && !keep ? 4'd0 : pc != 4'd15 ? pc + 1'b1 : pc;
            if (is_cmd || is_mov || is_page || idle) hold <= 7'd120;
            else if (bw2 ? blk : s_end) hold <= 0;
            else if (hold != 0) hold <= hold - 1'b1;
        end
endmodule

module nds_combine (
    input wire clk, reset, gen5, bw2,
    input wire frame_end,
    input wire px_valid, bot_px,
    input wire [7:0] px_line, px_x,
    input wire [17:0] px_rgb,
    output wire [1:0] mode,                 // 0 top screen, 1 commands, 2 moves, 3 a touch-screen page
    output wire cmd, ask,                   // the commands are up; ... as one full-width strip (gen 4)
    output wire [1:0] kind,
    output wire sel,                        // a command, or one of the prompt's, is the chosen one
    output wire [1:0] cur,                  // ... this one: 0 FIGHT, 1 BAG, 2 RUN, 3 POKeMON (gen 4 marks FIGHT alone)
    output wire sel_no, ball
);
    wire [1:0] m4, m5, c5;
    wire s4, s5, a4, n4, b4;
    nds_combine4 g4 (.clk, .reset(reset || gen5), .en(1'b1), .frame_end, .px_valid, .bot_px, .px_line, .px_x, .px_rgb,
        .mode(m4), .cmd(), .ask(a4), .kind(kind), .sel(s4), .sel_no(n4), .ball(b4));
    nds_combine5 g5 (.clk, .reset(reset || !gen5), .en(1'b1), .bw2, .frame_end, .px_valid, .bot_px, .px_line, .px_x, .px_rgb,
        .mode(m5), .cmd(), .ask(), .kind(), .sel(s5), .cur(c5), .sel_no(), .ball());
    // (the one in reset gives zeros, but for its samples)
    assign mode = m4 | m5, cmd = mode == 2'd1, sel = s4 | s5, cur = c5, ask = a4, sel_no = n4, ball = b4;
endmodule
`default_nettype wire
