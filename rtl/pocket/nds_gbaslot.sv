// SPDX-License-Identifier: GPL-3.0-or-later
// The DS's GBA slot (Slot 2): a real GBA cartridge in the Pocket's cartridge slot. The fabric hands over an access to
// 0x08000000-0x0AFFFFFF and waits for done; Pokemon Platinum, Diamond, Pearl, HeartGold and SoulSilver read the
// cartridge's header and ROM (dual-slot wild Pokemon) and read and write its save chip (migration to the Pal Park).
//
// Pins (the Pocket's cartridge port, as openfpga GBA cores use it):
//   bank2, bank3   AD15-AD8, AD7-AD0: the address, then a ROM halfword; on the save bus the address all through
//   bank1          A23-A16 for ROM; the data byte on the save bus
//   bank0 [7:4]    PHI (held low), /WR, /RD, /CS (ROM)
//   pin30          /CS2 (save chip); cart_pin30_pwroff_reset releases the clamp that holds it low
// One beat is six steps of 8 clk (119 ns at 67 MHz): address; /CS low (the cartridge takes the address); the bus turned
// round; strobe low for two (238 ns, a GBA's slowest first access is 4 + 1 cycles of 60 ns); strobe high, then /CS.
// Both address and data banks are released before /RD goes low, so the FPGA and a cartridge (a Game Boy's too, left in
// by mistake) never drive a pin together. A bank's translator turns outward a clock before the FPGA drives and inward a
// clock after it stops.
//
// mode: 0 off, the pins as the core has always left them and all ones read, an empty slot; 1 the save can't change;
// 2 writes to the save chip too. Writes go only to the save bus, and only once the header's fixed byte (0x96 at 0xB2)
// was read from this cartridge. ROM-bus writes (the clock's and rumble's GPIO) are dropped.
// Mode 1 still passes the flash commands that only ask: the DS games identify the save chip by writing 5555 <- AA,
// 2AAA <- 55, 5555 <- 90 and take the slot for empty when no ID comes back, dual-slot wild Pokemon included. ID (90),
// reset (F0) and bank (B0, then 0 or 1 to 0) pass; program (A0), erase (80) and every other write are dropped, and
// without those two a flash chip's contents can't change. The same bytes would land in a save RAM, so mode 1 passes
// them only to game codes AX and BP (Ruby, Sapphire; FireRed, LeafGreen, Emerald), which have flash.
// 3: no cartridge but files (data.json's GBA ROM and GBA Save): the pins as in mode 0; the ROM's first 512 bytes, all
// that the Pokemon games read of it (the rest reads ones), and a 128 KiB flash made of the save, both in SDRAM through
// m_*. The flash takes ID, bank, 4 KiB sector erase, byte program and reset, as the games' own code sends them; no
// whole-chip erase. An erase keeps the DS waiting for its 1,024 words. nds_apf_host GBA_FILE loads the save and writes it back.
//
// The ARM9's reads come as whole words (arm9_mem asks for the word and picks the bytes), so a word read on the 8-bit
// save bus is four bytes, each from its own address. Flash status polling sees extra reads; they change nothing.
`default_nettype none
module nds_gbaslot (
    input  wire         clk, rst,
    input  wire  [1:0]  mode,
    input  wire         req,                // held until done
    input  wire         we,
    input  wire  [25:0] addr,               // bit 25: the save bus (0x0Axxxxxx)
    input  wire  [3:0]  be,
    input  wire  [31:0] wdata,
    output logic        done,               // with q, until req falls
    output logic [31:0] q,
    output logic        on,
    input  wire  [15:0] ad_i,
    input  wire  [7:0]  hi_i,
    output wire  [15:0] ad_o,
    output wire  [7:0]  hi_o,
    output wire         ad_dir, ad_oe, hi_dir, hi_oe,
    output logic        cs_n, cs2_n, rd_n, wr_n,
    output logic        m_req,              // mode 3: one word of SDRAM, held until m_ack
    output wire         m_we,
    output wire  [20:2] m_addr,
    output wire  [3:0]  m_be,
    output wire  [31:0] m_wdata,
    input  wire         m_ack,
    input  wire  [31:0] m_rdata
);
    localparam [20:2] SAVE_W = 19'h3_0000, ROM_W = 19'h3_8400;             // bytes 0xC0000 and 0xE1000 (nds_apf_host)
    logic        busy, trust, flash, ad_d, ad_dd, hi_d, hi_dd, r_req;
    logic [2:0]  t, step;
    logic [1:0]  lane;
    assign ad_dir = ad_d || ad_dd; assign ad_oe = ad_d && ad_dd;
    assign hi_dir = hi_d || hi_dd; assign hi_oe = hi_d && hi_dd;
    wire save = addr[25];
    // straight from the fabric's access, which holds still until done; lane changes only between beats, strobes high
    assign ad_o = save ? {addr[15:2], lane} : {addr[16:2], lane[1]};
    assign hi_o = save ? wdata[lane*8 +: 8] : addr[24:17];
    // the beats: ROM halfwords (lanes 0, 2), save bytes (lanes 0-3)
    wire [3:0] lanes = save ? be : {1'b0, |be[3:2], 1'b0, |be[1:0]};
    wire [1:0] first = lanes[0] ? 2'd0 : lanes[1] ? 2'd1 : lanes[2] ? 2'd2 : 2'd3;
    wire [3:0] rest  = lanes & (4'b1110 << lane);
    wire [1:0] next  = rest[1] ? 2'd1 : rest[2] ? 2'd2 : 2'd3;
    wire       hdr   = !save && addr[24:2] == 23'h2C && lane[1];       // 0x080000B2
    wire       code  = !save && addr[24:2] == 23'h2B && !lane[1];      // 0x080000AC
    wire [7:0] wb    = wdata[first*8 +: 8];
    wire [15:0] wa   = {addr[15:2], first};
    wire       asks  = wa == 16'h5555 && (wb == 8'hAA || wb == 8'h90 || wb == 8'hF0 || wb == 8'hB0)
                    || wa == 16'h2AAA && wb == 8'h55 || wa == 16'h0000 && wb[7:1] == 7'd0;
    wire [3:0] rest0 = lanes & (4'b1110 << first);                      // a command is one byte
    wire       may   = save && trust && (mode[1] || flash && asks && rest0 == 4'd0);
    // mode 3's flash; the access is the fabric's, which holds it until done (an erase counts its words in q)
    logic        file, id, bank, ers, erasing;
    assign m_we = we, m_be = erasing ? 4'hF : be, m_wdata = erasing ? 32'hFFFF_FFFF : wdata;
    assign m_addr = save ? SAVE_W | {4'd0, bank, addr[15:12], erasing ? q[9:0] : addr[11:2]} : ROM_W | {12'd0, addr[8:2]};
    logic [2:0]  cmd;                       // 0 none, 1 AA, 2 AA 55, 3 a byte to program, 4 a bank number
    initial begin
        file = 0; id = 0; bank = 0; ers = 0; erasing = 0; cmd = 0; m_req = 0;
        flash = 0; busy = 0; done = 0; on = 0; trust = 0; ad_d = 0; ad_dd = 0; hi_d = 0; hi_dd = 0; r_req = 0;
        cs_n = 1; cs2_n = 1; rd_n = 1; wr_n = 1; t = 0; step = 0; lane = 0; q = 0;
    end
    always_ff @(posedge clk) begin
        ad_dd <= ad_d; hi_dd <= hi_d;
        r_req <= req;
        if (rst) begin
            busy <= 0; done <= 0; on <= 0; trust <= 0; flash <= 0; ad_d <= 0; hi_d <= 0; r_req <= 0;
            cs_n <= 1; cs2_n <= 1; rd_n <= 1; wr_n <= 1; t <= 0; step <= 0;
            file <= 0; id <= 0; bank <= 0; ers <= 0; erasing <= 0; cmd <= 0; m_req <= 0;
        end else if (m_req) begin
            if (m_ack) begin
                if (!we) q <= m_rdata;
                if (erasing && q[9:0] != 10'h3FE) q[9:0] <= q[9:0] + 10'd1;      // from 3FF round to 3FE
                else begin m_req <= 0; erasing <= 0; done <= 1; end
            end
        end else if (!busy) begin
            t <= 0; step <= 0;
            on <= mode == 2'd1 || mode == 2'd2; file <= mode == 2'd3;
            if (mode == 2'd0) begin trust <= 0; flash <= 0; end
            if (!r_req) done <= 0;
            else if (!done) begin
                q <= 32'hFFFF_FFFF; lane <= first;
                if (file && !we) begin
                    if (save && id && addr[15:2] == 14'd0) begin q <= 32'hFFFF_09C2; done <= 1; end
                    else if (save || addr[24:9] == 16'd0) m_req <= 1;
                    else done <= 1;
                end else if (file && save) begin
                    cmd <= 0; done <= 1;
                    if (cmd == 3'd3) begin m_req <= 1; done <= 0; end
                    else if (cmd == 3'd4) bank <= wb[0];
                    else if (wb == 8'hF0) begin id <= 0; ers <= 0; end
                    else if (cmd == 3'd2) begin
                        ers <= wa == 16'h5555 && wb == 8'h80;
                        if (ers && wb == 8'h30) begin
                            erasing <= 1; m_req <= 1; done <= 0;
                        end else if (wa == 16'h5555) case (wb)
                            8'h90: id <= 1;
                            8'hA0: cmd <= 3'd3;
                            8'hB0: cmd <= 3'd4;
                            default: ;
                        endcase
                    end else if (cmd == 3'd1 && wa == 16'h2AAA && wb == 8'h55) cmd <= 3'd2;
                    else if (cmd == 3'd0 && wa == 16'h5555 && wb == 8'hAA) cmd <= 3'd1;
                end else if (!on || (we && !may)) done <= 1;
                else busy <= 1;
            end
        end else begin
            t <= t + 3'd1;
            if (t == 3'd0) case (step)
                3'd0: begin ad_d <= 1; hi_d <= !save || we; end
                3'd1: begin cs_n <= save; cs2_n <= !save; end
                3'd2: if (!save) begin ad_d <= 0; hi_d <= 0; end
                3'd3: begin rd_n <= we; wr_n <= !we; end
                3'd5: begin
                    rd_n <= 1; wr_n <= 1;
                    if (!we) begin                  // (the cartridge's data has stood still for 100 ns: no synchroniser)
                        if (save) q[lane*8 +: 8] <= hi_i;
                        else q[lane[1]*16 +: 16] <= ad_i;
                        if (hdr) trust <= ad_i[7:0] == 8'h96;
                        if (code) flash <= ad_i == 16'h5841 || ad_i == 16'h5042;
                    end
                end
                default: ;
            endcase
            else if (t == 3'd4 && step == 3'd5) begin cs_n <= 1; cs2_n <= 1; end
            else if (t == 3'd7) begin
                if (step != 3'd5) step <= step + 3'd1;
                else begin
                    step <= 0; ad_d <= 0; hi_d <= 0;
                    if (rest != 0) lane <= next;
                    else begin busy <= 0; done <= 1; end
                end
            end
        end
    end
endmodule
`default_nettype wire
