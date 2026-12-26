// SPDX-License-Identifier: GPL-3.0-or-later
// The cuts of both layouts: those of the models sim/pocket/combine/gen4.py and gen5.py (run.sh compares every pixel).
// Line k of the combined picture's lower part, segment seg (commands: 0 FIGHT, 1 BAG and POKeMON, 2 RUN; moves: 0. Gen 4
// also: a YES/NO prompt: moves and 1; the first battle's FIGHT alone: moves and 2; the YES/NO outside battles: moves
// and 3): the bottom-screen row to read, and for each of its 128 words (two pixels), in order as they come (take),
// whether it shows and where. seg_start: the clock before a segment's first word can come, seg already its number.
`default_nettype none
module nds_combine_map (
    input wire clk,
    input wire gen5,                        // Black, White, Black 2, White 2; else Diamond to SoulSilver
    input wire bw2,                         // ... Black 2 or White 2
    input wire moves,
    input wire ball,                        // gen 4: FIGHT's middle part is cut 12 pixels further right
    input wire [6:0] k,
    input wire [1:0] seg,
    input wire [6:0] word,
    input wire seg_start, take,
    output wire [7:0] row,
    output reg [6:0] dst = 0,
    output wire we
);
    reg [7:0] off;
    always @* if (bw2) case ({moves, seg})
        3'd0: off = 8'd77;
        3'd1: off = k >= 7'd29 ? 8'd152 : k >= 7'd10 ? 8'd148 : 8'd145;
        3'd2: off = 8'd154;
        3'd4: off = k >= 7'd43 ? 8'd39 : 8'd34;
        default: off = 8'bx;
    endcase else case ({gen5, moves, seg})
        4'd0, 4'd6: off = k >= 7'd32 ? 8'd89 : k >= 7'd10 ? 8'd60 : 8'd34;
        4'd1: off = k >= 7'd25 ? 8'd154 : k >= 7'd11 ? 8'd152 : 8'd145;
        4'd2: off = k >= 7'd30 ? 8'd154 : k >= 7'd15 ? 8'd155 : 8'd152;
        4'd4: off = k >= 7'd79 ? 8'd57 : k >= 7'd51 ? 8'd53 : k >= 7'd43 ? 8'd46 : k >= 7'd36 ? 8'd36 : k >= 7'd8 ? 8'd32 : 8'd25;
        4'd5: off = k >= 7'd37 ? 8'd127 : k >= 7'd24 ? 8'd110 : k >= 7'd19 ? 8'd91 : k >= 7'd18 ? 8'd74 : k >= 7'd5 ? 8'd57 : 8'd39;
        4'd7: off = k >= 7'd36 ? 8'd102 : k >= 7'd23 ? 8'd91 : k >= 7'd22 ? 8'd83 : k >= 7'd19 ? 8'd80 : k >= 7'd17 ? 8'd73 : k >= 7'd4 ? 8'd62 : k >= 7'd3 ? 8'd54 : 8'd51;
        4'd8: off = k >= 7'd30 ? 8'd78 : k >= 7'd6 ? 8'd70 : 8'd60;
        4'd9: off = k >= 7'd32 ? 8'd154 : k >= 7'd12 ? 8'd146 : 8'd130;
        4'd10: off = k >= 7'd12 ? 8'd154 : 8'd146;
        4'd12: off = k >= 7'd43 ? 8'd37 : 8'd32;
        default: off = 8'bx;
    endcase
    assign row = {1'b0, k} + off;
    reg on = 0, turn;
    always @* if (bw2) case ({seg, word})
        {2'd0, 7'd42}, {2'd0, 7'd86},
        {2'd1, 7'd10}, {2'd1, 7'd29}, {2'd1, 7'd34}, {2'd1, 7'd40}, {2'd1, 7'd89}, {2'd1, 7'd93}, {2'd1, 7'd95}, {2'd1, 7'd124},
        {2'd2, 7'd48}, {2'd2, 7'd53}, {2'd2, 7'd56}, {2'd2, 7'd72}, {2'd2, 7'd75}, {2'd2, 7'd80}: turn = 1;
        default: turn = 0;
    endcase else case ({gen5, seg, word})
        {1'b0, 2'd0, 7'd11}, {1'b0, 2'd0, 7'd14}, {1'b0, 2'd0, 7'd115}, {1'b0, 2'd0, 7'd118},
        {1'b0, 2'd1, 7'd0}, {1'b0, 2'd1, 7'd6}, {1'b0, 2'd1, 7'd13}, {1'b0, 2'd1, 7'd28}, {1'b0, 2'd1, 7'd33}, {1'b0, 2'd1, 7'd40}, {1'b0, 2'd1, 7'd88}, {1'b0, 2'd1, 7'd92}, {1'b0, 2'd1, 7'd95}, {1'b0, 2'd1, 7'd122}, {1'b0, 2'd1, 7'd123}, {1'b0, 2'd1, 7'd127},
        {1'b0, 2'd2, 7'd44}, {1'b0, 2'd2, 7'd50}, {1'b0, 2'd2, 7'd57}, {1'b0, 2'd2, 7'd72}, {1'b0, 2'd2, 7'd78}, {1'b0, 2'd2, 7'd84},
        {1'b1, 2'd0, 7'd24}, {1'b1, 2'd0, 7'd27}, {1'b1, 2'd0, 7'd48}, {1'b1, 2'd0, 7'd80}, {1'b1, 2'd0, 7'd101}, {1'b1, 2'd0, 7'd104},
        {1'b1, 2'd1, 7'd0}, {1'b1, 2'd1, 7'd3}, {1'b1, 2'd1, 7'd12}, {1'b1, 2'd1, 7'd28}, {1'b1, 2'd1, 7'd33}, {1'b1, 2'd1, 7'd40}, {1'b1, 2'd1, 7'd88}, {1'b1, 2'd1, 7'd93}, {1'b1, 2'd1, 7'd95},
        {1'b1, 2'd2, 7'd46}, {1'b1, 2'd2, 7'd50}, {1'b1, 2'd2, 7'd56}, {1'b1, 2'd2, 7'd72}, {1'b1, 2'd2, 7'd78}, {1'b1, 2'd2, 7'd84}: turn = 1;
        default: turn = 0;
    endcase
    wire mid = !gen5 && seg == 2'd0 && (ball ? word == 7'd48 || word == 7'd80 : word == 7'd42 || word == 7'd74);
    wire now = on ^ (turn || mid);
    assign we = moves || now;
    always @(posedge clk)
        if (seg_start) begin
            on <= 0;
            dst <= moves || seg == 2'd0 ? 7'd0 : seg == 2'd1 ? (bw2 ? 7'd44 : 7'd38) : bw2 ? 7'd69 : gen5 ? 7'd64 : 7'd66;
        end else if (take) begin
            on <= now;
            if (we) dst <= dst + 1'b1;
            else if (seg == 2'd1 && word == 7'd87) dst <= bw2 ? 7'd95 : gen5 ? 7'd90 : 7'd93;     // POKeMON's place is after RUN's
        end
endmodule
`default_nettype wire
