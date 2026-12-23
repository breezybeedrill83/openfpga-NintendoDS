// SPDX-License-Identifier: GPL-3.0-or-later
// The combined layout (nds_video layout 3), BreezyDS2: which touch-screen panel the battle of Pokemon Black or White has
// up, told from a few pixels of the finished picture (nds_combine_map.sv: where each shown pixel is cut from). The panels'
// places follow FullDex (https://github.com/mamesj/fulldex, GPLv3, frontend/bw1.h BattleStripClassic); the shades were
// measured in DSperate (Black, US). Reference model: sim/pocket/combine/model.py (sim/pocket/combine/run.sh compares
// every pixel).
`default_nettype none
module nds_combine (
    input wire clk, reset, en,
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
    reg [3:0] c = 0;                        // magenta seen in each button's window this frame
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
                default: ;
            endcase
        else if ({px_line, px_x} == {8'd188, 8'd128}) begin s_mb <= mline; s_end <= black || white; end
    end
    always @(posedge clk)
        if (reset || frame_end) c <= 0;
        else if (px_valid && bot_px && mag) begin
            if (px_line == 8'd25 && px_x[7:3] == 5'd1)  c[0] <= 1'b1;       // FIGHT: x 8-15
            if (px_line == 8'd145 && px_x[7:3] == 5'd1) c[1] <= 1'b1;       // BAG
            if (px_line == 8'd153 && px_x[7:3] == 5'd12) c[2] <= 1'b1;      // RUN: x 96-103
            if (px_line == 8'd145 && px_x[7:3] == 5'd23) c[3] <= 1'b1;      // POKeMON: x 184-191
        end
    reg [6:0] hold = 0;                     // frames after the commands or moves in which a page may open
    wire is_cmd = s_red && s_lt && s_dk;
    wire is_mov = s_w && s_md && s_ml;
    // a page is one when it has looked so for 16 frames: a battle's fade does for a few. The message box's line black or
    // white: the battle is over, and nothing after it is a page
    reg [3:0] pc = 0;
    wire pg = hold != 0 && !s_end && s_mb && !is_cmd && !is_mov && !(s_d0 && s_d1) && !(s_b0 && s_b1);
    wire is_page = pg && pc == 4'd15;
    assign cmd = mode == 2'd1;
    always @(posedge clk)
        if (reset || !en) begin mode <= 0; hold <= 0; pc <= 0; sel <= 0; cur <= 0; end
        else if (frame_end) begin
            mode <= is_cmd ? 2'd1 : is_mov ? 2'd2 : is_page ? 2'd3 : 2'd0;
            sel <= is_cmd && c != 0;
            cur <= c[3] ? 2'd3 : c[2] ? 2'd2 : c[1] ? 2'd1 : 2'd0;
            pc <= !pg ? 4'd0 : pc != 4'd15 ? pc + 1'b1 : pc;
            if (is_cmd || is_mov || is_page) hold <= 7'd120;
            else if (s_end) hold <= 0;
            else if (hold != 0) hold <= hold - 1'b1;
        end
endmodule
`default_nettype wire
