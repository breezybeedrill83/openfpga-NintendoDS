// SPDX-License-Identifier: GPL-3.0-or-later
// The combined layout (nds_video layout 3): which touch-screen panel the battle of Pokemon Platinum, Diamond, Pearl, HeartGold or SoulSilver has up, told from a
// few pixels of the finished picture, (nds_combine_map.sv: where each shown pixel is cut from). The panels' colours and places were
// first measured by FullDex (https://github.com/mamesj/fulldex, GPLv3, frontend/main.cpp gen4BattleInput).
// Reference model: sim/pocket/combine/model.py (sim/pocket/combine/run.sh compares every pixel).
`default_nettype none
module nds_combine (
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
        s_c0 = 0, s_c1 = 0, s_mark = 0, s_green = 0, s_q0 = 0, s_q1 = 0, s_ball = 0, s_k0 = 0, s_k1 = 0;
    // A battle's Bag and party dim the message box to one grey and keep it; the battle's end fades it through the same
    // greys, a new one every other frame, to black (pokeplatinum battle_display.c). So: grey, unchanged for 8 frames.
    wire dark = r < 6'd4 && g < 6'd4 && b < 6'd4;
    reg [4:0] gv = 0, gl = 0;               // the grey, this frame's and the last one's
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
            {8'd184, 8'd120}: begin s_g0 <= grey; s_c0 <= curtain; s_k0 <= dark; end
            {8'd184, 8'd200}: begin s_g1 <= grey; s_w <= white; s_c1 <= curtain; s_k1 <= dark; gv <= r[5:1]; end
            default: ;
        endcase
    end
    wire is_ask = s_red && s_ob, is_fight = s_red && s_r2 && !s_ob;
    wire is_four = s_b0 && s_b1 && s_b2, is_mov = is_four && !s_gap;       // else a double battle's targets: the whole page
    reg [1:0] lone = 0;                     // FIGHT has been alone: the other buttons can come two frames after it
    wire battle = is_ask || is_fight || is_four;
    wire is_yn = !battle && hold == 0 && (s_mark || mk > 5'd1) && s_q0 && s_q1;
    wire is_look = s_green ? s_c0 && s_c1 : look;
    wire over = s_k0 && s_k1;               // the battle is over, or not yet there: no page of it
    wire still = s_g0 && s_g1 && gv == gl;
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
            look <= is_look; gl <= gv; gc <= !still ? 3'd0 : gc != 3'd7 ? gc + 1'b1 : gc;
            if (s_mark) mk <= 5'd17; else if (mk != 0) mk <= mk - 1'b1;
            mk2 <= is_mk2 && !battle && !is_yn && !is_look && !is_bag;
            if (battle || is_bag) hold <= 7'd120;
            else if (over) hold <= 0;
            else if (hold != 0) hold <= hold - 1'b1;
        end
endmodule

`default_nettype wire
