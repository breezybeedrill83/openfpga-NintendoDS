`timescale 1ps/1ps
// nds_save_read as the Pocket uses it, against its version before 2026-12-16 (old_save_read): 0x0080, the ack, then
// 1 KiB pieces in order, each followed by a dummy read of the next word that the next piece reads again; the word
// taken is what bridge_data holds when the next read starts. Random SDRAM waits, gaps and clock phase; every save
// size, the second slot, the GBA save's among them, and runs abandoned midway.
module tb_save_read_eq;
    reg clk = 0, clkb = 0, reset = 1;
    always #6734 clk = !clk;                  // 74.25 MHz
    always #7463 clkb = !clkb;                // 67 MHz
    reg rq = 0, rd = 0;
    reg [15:0] id = 0;
    reg [18:0] words = 19'd128;
    reg [31:0] addr = 0;
    wire [1:0] ack, sel, mv;
    wire [31:0] data [0:1];
    wire [23:0] ma [0:1];
    reg [1:0] mr = 0, rv = 0;
    reg [31:0] md [0:1];
    old_save_read #(.TWO(1), .SLOT_ID2(16'd14), .WIN2(8'h74), .BASE_W2(24'h03_0000), .WORDS2(19'h0_8400)) o (.clk, .reset, .rq, .rq_id(id), .rq_ack(ack[0]), .words,
        .bridge_rd(rd), .bridge_addr(addr), .selected(sel[0]), .bridge_data(data[0]), .runs(), .errors(),
        .clk_bus(clkb), .reset_bus(reset), .m_valid(mv[0]), .m_addr(ma[0]), .m_ready(mr[0]), .m_rvalid(rv[0]), .m_rdata(md[0]));
    nds_save_read #(.TWO(1), .SLOT_ID2(16'd14), .WIN2(8'h74), .BASE_W2(24'h03_0000), .WORDS2(19'h0_8400)) n (.clk, .reset, .rq, .rq_id(id), .rq_ack(ack[1]), .fl(1'b0), .ready(), .words,
        .bridge_rd(rd), .bridge_addr(addr), .selected(sel[1]), .bridge_data(data[1]),
        .clk_bus(clkb), .reset_bus(reset), .m_valid(mv[1]), .m_addr(ma[1]), .m_ready(mr[1]), .m_rvalid(rv[1]), .m_rdata(md[1]));
    function automatic [31:0] mem(input [23:0] a); mem = {8'h5A, a} * 32'h9E37_79B1 ^ {a[7:0], 24'd0}; endfunction
    int w [0:1], st [0:1];
    reg [23:0] la [0:1];
    always @(posedge clkb) for (int i = 0; i < 2; i++) begin
        mr[i] <= 0; rv[i] <= 0;
        if (st[i] == 0 && mv[i] && !mr[i]) begin if ($urandom % 3 == 0) begin mr[i] <= 1; la[i] = ma[i]; st[i] = 1; w[i] = $urandom % 64 == 0 ? 300 : $urandom % 12; end end
        else if (st[i] == 1) begin if (w[i] == 0) begin rv[i] <= 1; md[i] <= mem(la[i]); st[i] = 0; end else w[i]--; end
    end
    int bad [0:1], n_words = 0;
    reg [31:0] got [0:1];
    task automatic read1(input [31:0] a);     // the Pocket's read: the word returned is the one before's
        @(posedge clk); got[0] = data[0]; got[1] = data[1];
        addr <= a; rd <= 1; repeat (2 + $urandom % 3) @(posedge clk); rd <= 0; repeat (gap + $urandom % 12) @(posedge clk);
    endtask
    int gap = 30;
    task automatic want(input [23:0] a, input int k);
        n_words++;
        for (int i = 0; i < 2; i++) if (got[i] !== mem(a)) begin
            bad[i]++; if (bad[i] < 4) $display("%s: word %0d of %0d: %h, expected %h", i ? "new" : "old", k, words, got[i], mem(a));
        end
    endtask
    task automatic pieces(input [31:0] win, input [23:0] base, input int len, input int stop);
        int k;
        for (k = 0; k < len && k < stop; k += 256) begin
            read1(win + 4 * k);
            for (int j = k + 1; j <= len && j <= k + 256; j++) begin read1(win + 4 * j); want(base + 24'(j - 1), j - 1); end
            repeat ($urandom % 400) @(posedge clk);
        end
    endtask
    task automatic quit(input int slot, input int stop);
        int t;
        @(posedge clk); id <= slot; rq <= 1; t = 0;
        repeat (3) @(posedge clk);
        while (ack != 2'b11 && t < 200000) begin @(posedge clk); t++; end
        if (ack != 2'b11) begin $display("no ack: %b", ack); bad[1]++; end
        rq <= 0; repeat (20) @(posedge clk);
        if (slot == 14) pieces(32'h7400_0000, 24'h03_0000, 33792, stop); else pieces(32'h6000_0000, 24'h04_0000, words, stop);
    endtask
    initial begin
        bad[0] = 0; bad[1] = 0; st[0] = 0; st[1] = 0;
        repeat (20) @(posedge clk); reset <= 0; repeat (20) @(posedge clk);
        for (int r = 0; r < 60; r++) begin
            case ($urandom % 6) 0: words = 128; 1: words = 2048; 2: words = 16384; 3: words = 128; 4: words = 2048; 5: words = r == 59 ? 262144 : 32768; endcase
            gap = 26 + $urandom % 30;
            quit($urandom % 4 == 0 ? 14 : 10, $urandom % 4 == 0 ? 700 : 1 << 20);
        end
        words = 262144; gap = 26; quit(10, 1 << 20);      // 1 MiB
        quit(14, 1 << 20); words = 0; quit(10, 0); words = 128; quit(14, 1 << 20);
        $display("%s: %0d words read, wrong: old %0d, new %0d", bad[0] == 0 && bad[1] == 0 && n_words > 500000 ? "SAVE PASS" : "SAVE FAIL", n_words, bad[0], bad[1]);
        $finish;
    end
endmodule
