// The GBA game's own save file (nds_apf_host GBA_FILE, sw/scpu/cache.c gba_open): core_top with the DS itself left out
// (run.sh makes ds_stub.sv from nds_top's ports), against a model of the Pocket with a small file system. +case=N, see below.
`timescale 1ns/1ps
module tb;
    reg clk_74a = 0, clk_74b = 0;
    always #6.734 clk_74a = !clk_74a;
    always #6.734 clk_74b = !clk_74b;

    reg [31:0] bridge_addr = 0, bridge_wr_data = 0;
    reg bridge_rd = 0, bridge_wr = 0;
    wire [31:0] bridge_rd_data;
    reg [31:0] cont1_key = 0;
    wire [12:0] dram_a; wire [1:0] dram_ba, dram_dqm; wire [15:0] dram_dq;
    wire dram_clk, dram_cke, dram_ras_n, dram_cas_n, dram_we_n;
    wire [21:16] cram0_a, cram1_a; wire [15:0] cram0_dq, cram1_dq;
    wire cram0_wait, cram1_wait, cram0_clk, cram1_clk;
    wire cram0_adv_n, cram0_cre, cram0_ce0_n, cram0_ce1_n, cram0_oe_n, cram0_we_n, cram0_ub_n, cram0_lb_n;
    wire cram1_adv_n, cram1_cre, cram1_ce0_n, cram1_ce1_n, cram1_oe_n, cram1_we_n, cram1_ub_n, cram1_lb_n;
    wire [16:0] sram_a; wire [15:0] sram_dq; wire sram_oe_n, sram_we_n, sram_ub_n, sram_lb_n;
    wire [23:0] video_rgb; wire video_de, video_hs, video_vs, video_skip, video_clk, video_clk90;
    wire bridge_endian_little;

    core_top #(.CACHE_SLOTS(64), .MS_CLOCKS(32'd7425)) dut (
        .clk_74a(clk_74a), .clk_74b(clk_74b),
        .cart_tran_bank2(), .cart_tran_bank2_dir(), .cart_tran_bank3(), .cart_tran_bank3_dir(),
        .cart_tran_bank1(), .cart_tran_bank1_dir(), .cart_tran_bank0(), .cart_tran_bank0_dir(),
        .cart_tran_pin30(), .cart_tran_pin30_dir(), .cart_pin30_pwroff_reset(), .cart_tran_pin31(), .cart_tran_pin31_dir(),
        .port_ir_rx(1'b0), .port_ir_tx(), .port_ir_rx_disable(),
        .port_tran_si(), .port_tran_si_dir(), .port_tran_so(), .port_tran_so_dir(),
        .port_tran_sck(), .port_tran_sck_dir(), .port_tran_sd(), .port_tran_sd_dir(),
        .cram0_a(cram0_a), .cram0_dq(cram0_dq), .cram0_wait(cram0_wait), .cram0_clk(cram0_clk), .cram0_adv_n(cram0_adv_n),
        .cram0_cre(cram0_cre), .cram0_ce0_n(cram0_ce0_n), .cram0_ce1_n(cram0_ce1_n), .cram0_oe_n(cram0_oe_n),
        .cram0_we_n(cram0_we_n), .cram0_ub_n(cram0_ub_n), .cram0_lb_n(cram0_lb_n),
        .cram1_a(cram1_a), .cram1_dq(cram1_dq), .cram1_wait(cram1_wait), .cram1_clk(cram1_clk), .cram1_adv_n(cram1_adv_n),
        .cram1_cre(cram1_cre), .cram1_ce0_n(cram1_ce0_n), .cram1_ce1_n(cram1_ce1_n), .cram1_oe_n(cram1_oe_n),
        .cram1_we_n(cram1_we_n), .cram1_ub_n(cram1_ub_n), .cram1_lb_n(cram1_lb_n),
        .dram_a(dram_a), .dram_ba(dram_ba), .dram_dq(dram_dq), .dram_dqm(dram_dqm), .dram_clk(dram_clk),
        .dram_cke(dram_cke), .dram_ras_n(dram_ras_n), .dram_cas_n(dram_cas_n), .dram_we_n(dram_we_n),
        .sram_a(sram_a), .sram_dq(sram_dq), .sram_oe_n(sram_oe_n), .sram_we_n(sram_we_n), .sram_ub_n(sram_ub_n), .sram_lb_n(sram_lb_n),
        .vblank(1'b0), .dbg_tx(), .dbg_rx(1'b0), .user1(), .user2(1'b0), .aux_sda(), .aux_scl(), .vpll_feed(),
        .video_rgb(video_rgb), .video_rgb_clock(video_clk), .video_rgb_clock_90(video_clk90), .video_de(video_de),
        .video_skip(video_skip), .video_vs(video_vs), .video_hs(video_hs),
        .audio_mclk(), .audio_adc(1'b0), .audio_dac(), .audio_lrck(),
        .bridge_endian_little(bridge_endian_little), .bridge_addr(bridge_addr), .bridge_rd(bridge_rd),
        .bridge_rd_data(bridge_rd_data), .bridge_wr(bridge_wr), .bridge_wr_data(bridge_wr_data),
        .cont1_key(cont1_key), .cont2_key(32'b0), .cont3_key(32'b0), .cont4_key(32'b0),
        .cont1_joy(32'b0), .cont2_joy(32'b0), .cont3_joy(32'b0), .cont4_joy(32'b0),
        .cont1_trig(16'b0), .cont2_trig(16'b0), .cont3_trig(16'b0), .cont4_trig(16'b0));

    // ---------------- memory models ----------------
    reg chip_clk = 0;
    always @(dram_clk) chip_clk <= #2.0 dram_clk;      // (a delayed wire takes Verilator 5.020 for ever)
    sdram_chip_model #(.CAS(3), .T_AC(6.0), .T_OH(2.5), .T_RET(2.0), .NAME("sdram")) sdram_chip (
        .clk(chip_clk), .cke(dram_cke), .ncs(1'b0), .nras(dram_ras_n), .ncas(dram_cas_n), .nwe(dram_we_n),
        .a(dram_a), .ba(dram_ba), .dqm(dram_dqm), .dq(dram_dq));
    cram_model #(.NAME("cram0"), .W_ADJ(1)) cram0 (.sclk(dut.clk_mem), .clk(cram0_clk), .a(cram0_a), .dq(cram0_dq), .wait_o(cram0_wait),
        .adv_n(cram0_adv_n), .cre(cram0_cre), .ce0_n(cram0_ce0_n), .ce1_n(cram0_ce1_n), .oe_n(cram0_oe_n),
        .we_n(cram0_we_n), .ub_n(cram0_ub_n), .lb_n(cram0_lb_n));
    cram_model #(.NAME("cram1"), .W_ADJ(1)) cram1 (.sclk(dut.clk_mem), .clk(cram1_clk), .a(cram1_a), .dq(cram1_dq), .wait_o(cram1_wait),
        .adv_n(cram1_adv_n), .cre(cram1_cre), .ce0_n(cram1_ce0_n), .ce1_n(cram1_ce1_n), .oe_n(cram1_oe_n),
        .we_n(cram1_we_n), .ub_n(cram1_ub_n), .lb_n(cram1_lb_n));

    // async SRAM (128K x 16) with the access times Phase 1 measured on the
    // Pocket (phase1-foundation.md): reads sampled 29.9 ns after the address
    // failed and 39.8 ns passed, and WE# needs 39.8 ns too. The model updates
    // its output on falling clk_sys edges, so its age is half a clock (7.45
    // ns) short of the sample's: T_AA 30 stands for 37.45 ns. A shorter
    // access reads garbled data, a shorter WE# pulse stores it inverted.
    sram_model #(.T_AA(30.0), .T_WP(38.0)) u_sram (.clk(dut.clk_sys), .a(sram_a), .dq(sram_dq),
        .oe_n(sram_oe_n), .we_n(sram_we_n), .ub_n(sram_ub_n), .lb_n(sram_lb_n));

    // ---------------- the Pocket ----------------
    function automatic [31:0] swap(input [31:0] v);
        swap = {v[7:0], v[15:8], v[23:16], v[31:24]};
    endfunction
    integer wspace = 40;
    task automatic write_bus(input [31:0] addr, input [31:0] data);
        @(negedge clk_74a); bridge_addr = addr; bridge_wr_data = data;
        @(negedge clk_74a); bridge_wr = 1;
        @(negedge clk_74a); bridge_wr = 0;
    endtask
    task automatic write_data(input [31:0] addr, input [31:0] data);
        write_bus(addr, data);
        repeat (wspace > 3 ? wspace - 3 : 0) @(negedge clk_74a);
    endtask
    task automatic read_bus(input [31:0] addr, output [31:0] data);
        @(negedge clk_74a); bridge_addr = addr; bridge_rd = 1;
        repeat (4) @(negedge clk_74a);
        data = bridge_rd_data; bridge_rd = 0;
    endtask
    task automatic write_reg(input [31:0] addr, input [31:0] v); write_bus(addr, swap(v)); endtask
    task automatic read_reg(input [31:0] addr, output [31:0] v);
        reg [31:0] r; read_bus(addr, r); v = swap(r);
    endtask
    task automatic host_command(input [15:0] command);
        reg [31:0] result;
        write_reg(32'hF800_0000, {16'h434D, command});
        result = 0;
        for (integer n = 0; n < 100000 && result[31:16] !== 16'h4F4B; n++) read_reg(32'hF800_0000, result);
        if (result[31:16] != 16'h4F4B) $fatal(1, "APF host command %h result %h", command, result);
    endtask

    reg [31:0] rom [0:16383], img [0:65535];
    reg [31:0] gsav [0:33023], ds [0:32767];        // the files: the GBA save (128 KiB and 16 bytes more), the DS game's
    reg [31:0] want [0:33023];
    reg [8*256-1:0] rom_path, sav_path, got_path;
    integer tc = 0, errors = 0, n_path = 0, n_open = 0, n_load = 0, n_gwr = 0, n_dwr = 0, opened = 0, bad_first = 0, gsize = 131088;
    reg grom = 1;
    function automatic [7:0] pch(input [8*256-1:0] s, input integer k);     // character k of a right-justified string
        integer n; n = 0;
        for (integer q = 0; q < 256; q++) if (s[q*8 +: 8] != 0) n = q + 1;
        pch = k < n ? s[(n-1-k)*8 +: 8] : 8'd0;
    endfunction
    task automatic fail(input [8*80-1:0] why); errors++; $display("case %0d [%0t] WRONG: %0s", tc, $time, why); endtask
    task automatic load_slot(input [15:0] id, input [31:0] base, input integer size, input [1:0] which);
        write_reg(32'hF800_0020, {16'b0, id}); write_reg(32'hF800_0024, size); host_command(16'h0082);
        for (integer n = 0; n < size / 4; n++) write_data(base + n*4, which == 0 ? img[n] : which == 1 ? rom[n] : ds[n]);
    endtask
    // a window as the Pocket reads it for a file: each read takes the answer to the read before
    task automatic window(input [31:0] addr, input integer n, output [31:0] w);
        @(negedge clk_74a); w = bridge_rd_data; bridge_addr = addr + n * 4; bridge_rd = 1;
        repeat (4) @(negedge clk_74a); bridge_rd = 0; repeat (30) @(negedge clk_74a);
    endtask
    reg busy = 0;
    task automatic serve();
        reg [31:0] status, id, offset, addr, length, w; integer res; reg same;
        read_reg(32'hF800_1000, status);
        if (status[31:16] !== 16'h636D) return;
        if (status[15:0] == 16'h0140) begin write_reg(32'hF800_1000, 32'h6F6B_0000); return; end
        busy = 1;
        read_reg(32'hF800_1020, id); read_reg(32'hF800_1024, offset); read_reg(32'hF800_1028, addr); read_reg(32'hF800_102C, length);
        write_reg(32'hF800_1000, 32'h6275_0000); repeat (200) @(negedge clk_74a); res = 0;
        case (status[15:0])
            16'h0180: if (id == 1) begin
                for (integer n = 0; n < (length + 3) / 4; n++) begin write_bus(addr + n*4, rom[(offset / 4 + n) & 16383]); repeat (37) @(negedge clk_74a); end
            end else if (id == 14) begin
                n_load++;
                if (!opened) fail("slot 14 read with no file open");
                if (addr != 32'h7400_0000 || offset != 0 || length != 32'h2_0000) fail("the save's read parameters");
                if (length > gsize) res = 2;
                else for (integer n = 0; n < length / 4; n++) begin write_bus(addr + n*4, gsav[n]); repeat (37) @(negedge clk_74a); end
            end else fail("a read of another slot");
            16'h0184: begin
                for (integer n = 0; n <= length / 4; n++) begin
                    window(addr, n, w);
                    if (n != 0) begin if (id == 10) ds[n-1] = w; else if (id == 14) gsav[n-1] = w; end
                end
                if (id == 10) n_dwr++;
                else if (id == 14) begin
                    n_gwr++;
                    if (!opened || addr != 32'h7400_0000 || offset != 0 || length != 32'h2_0000) fail("the save's write parameters");
                end else fail("a write of another slot");
            end
            16'h0190: begin
                n_path++;
                if (id != 13 || offset != 32'h7800_0000) fail("the path request's parameters");
                if (n_path <= bad_first) res = 1;
                else for (integer n = 0; n < 64; n++)
                    write_data(offset + n*4, {pch(rom_path, n*4+3), pch(rom_path, n*4+2), pch(rom_path, n*4+1), pch(rom_path, n*4)});
            end
            16'h0192: begin
                n_open++; same = 1;
                if (id != 14 || offset != 32'h7800_0000) fail("the open request's parameters");
                for (integer n = 0; n <= 66; n++) begin
                    window(offset, n, w);
                    if (n == 65 || n == 66) begin if (w != 0) fail("the open request's flags or size"); end
                    else if (n != 0) for (integer b = 0; b < 4; b++) begin
                        got_path[8*((n-1)*4+b) +: 8] = w[b*8 +: 8];
                        if (same && w[b*8 +: 8] != pch(sav_path, (n-1)*4+b)) res = 3;
                        if (pch(sav_path, (n-1)*4+b) == 0) same = 0;
                    end
                end
                if (gsize == 0) res = 3;
                opened = res == 0;
            end
            default: fail("an unknown command");
        endcase
        write_reg(32'hF800_1000, {16'h6F6B, 13'd0, 3'(res)}); busy = 0;
    endtask

    // the DS's side: the slot's accesses (ds_stub.sv), the flash commands as the games send them
    reg [31:0] rq;
    task automatic gs(input we, input [25:0] a, input [31:0] d, input [3:0] be);
        @(negedge dut.clk_sys); dut.ds.g_we = we; dut.ds.g_addr = a; dut.ds.g_wdata = d; dut.ds.g_be = be; dut.ds.g_req = 1;
        while (!gdone) @(negedge dut.clk_sys);
        rq = dut.ds.gs_q; dut.ds.g_req = 0; repeat (3) @(negedge dut.clk_sys);
    endtask
    wire gdone = dut.ds.gs_done;
    task automatic fl(input [15:0] a, input [7:0] d); gs(1, {10'h280, a}, {4{d}}, 4'd1 << a[1:0]); endtask
    task automatic cmd(input [7:0] c); fl(16'h5555, 8'hAA); fl(16'h2AAA, 8'h55); fl(16'h5555, c); endtask
    task automatic bank(input b); cmd(8'hB0); fl(16'h0000, {7'd0, b}); endtask
    task automatic prog(input [16:0] a, input [7:0] d);
        bank(a[16]); cmd(8'hA0); fl(a[15:0], d); want[a[16:2]][a[1:0]*8 +: 8] = d;
    endtask
    task automatic erase(input [4:0] s);
        bank(s[4]); cmd(8'h80); fl(16'h5555, 8'hAA); fl(16'h2AAA, 8'h55); fl({s[3:0], 12'd0}, 8'h30);
        for (integer n = 0; n < 1024; n++) want[{s, 10'd0} + n] = 32'hFFFF_FFFF;
    endtask
    task automatic look(input [16:0] a, input [31:0] w);
        bank(a[16]); gs(0, {10'h280, a[15:2], 2'b00}, 0, 4'hF);
        if (rq !== w) begin fail("a word the game reads"); $display("  %h: %h, not %h", a, rq, w); end
    endtask
    task automatic frames(input integer n); repeat (n) @(posedge dut.frame_pulse); endtask

    reg quit = 0; integer tr = 0;
    always @(posedge dut.clk_bus) if ($test$plusargs("pc") && dut.g_scpu.cache.sv_ack && tr < 400) begin tr++; $display("%0d %h d%b %h: %h", tr, dut.g_scpu.cache.ib_adr, dut.g_scpu.cache.db_cyc, dut.g_scpu.cache.db_adr, dut.g_scpu.cache.sv_rdt); end
    always #200_000 if ($test$plusargs("beat")) begin $display("  %0d us ready %b path %0d open %0d load %0d gwr %0d dwr %0d pc %h info %b rom %h", $time/1000, dut.cache_ready, n_path, n_open, n_load, n_gwr, n_dwr, dut.g_scpu.cache.ib_adr, dut.info_ok, dut.rom_size_b); $fflush; end
    initial begin
        void'($value$plusargs("case=%d", tc));
        for (integer n = 0; n < 16384; n++) rom[n] = $urandom;
        for (integer n = 0; n < 65536; n++) img[n] = $urandom;
        for (integer n = 0; n < 32768; n++) ds[n] = $urandom;
        for (integer n = 0; n < 33023; n++) gsav[n] = $urandom;
        $readmemh("cache.hex", img, 2048);         // nds_boot.bin past the boot ROM's 8 KiB
        rom_path = "/Assets/gba/common/Pokemon v1.1/Pokemon - Emerald Version (USA, Europe).gba";
        sav_path = "/Saves/gba/common/Pokemon v1.1/Pokemon - Emerald Version (USA, Europe).sav";
        case (tc)
            1: gsize = 0;                           // no such file
            2: grom = 0;                            // no GBA ROM picked
            3: bad_first = 2;                       // a card that answers late
            4: begin rom_path = "/Other/gba/x.gba"; end
            5: gsize = 65536;                       // a file too short for this flash
            6: begin rom_path = "/Assets/gba/common/a.b/noextension"; end
            7: begin                                // the longest path there is room for (and an extension of another length)
                rom_path = {"/Assets/gba/common/", {220{8'h71}}, ".gb"}; sav_path = {"/Saves/gba/common/", {220{8'h71}}, ".sav"};
            end
            8: begin rom_path = {"/Assets/gba/common/", {230{8'h71}}, ".gba"}; end    // longer
            default: ;
        endcase
        if (tc == 7) gsize = 131072;
        for (integer n = 0; n < 33023; n++) want[n] = gsav[n];
        repeat (400) @(negedge clk_74a);
        write_reg(32'hF800_2000, 1);  write_reg(32'hF800_2004, 65536);
        write_reg(32'hF800_2018, 4);  write_reg(32'hF800_201C, 262144);
        write_reg(32'hF800_2030, 10); write_reg(32'hF800_2034, 131072);
        if (grom) load_slot(13, 32'h7600_0000, 4096, 1);
        load_slot(10, 32'h6000_0000, 131072, 2);
        load_slot(12, 32'h1030_0000, 16384, 0);
        host_command(16'h008F); write_reg(32'h5000_0030, 3);
        write_reg(32'hF800_0020, 0); write_reg(32'hF800_0024, 32'h2026_1217); write_reg(32'hF800_0028, 32'h0012_0000); host_command(16'h0090);
        host_command(16'h0011);
        while (!quit) begin serve(); repeat (20) @(negedge clk_74a); end
    end
    integer good, w0, q, was;
    task automatic settle();                        // the timer's 64 frames, then until the Pocket has had nothing to do for a while
        q = 0; was = n_dwr + n_gwr; frames(70);
        while (q < 40) begin frames(1); q = busy ? 0 : q + 1; end
    endtask
    initial begin
        #1; wait (dut.cache_ready); good = tc == 0 || tc == 3 || tc == 7;
        $display("case %0d [%0t] the DS starts: path %0d, open %0d, load %0d", tc, $time, n_path, n_open, n_load);
        if (n_path != (tc == 2 ? 0 : 1 + bad_first)) fail("the number of path requests");
        if (good && (n_open != 1 || n_load != 1)) fail("the file was not opened and loaded once");
        if ((tc == 2 || tc == 4 || tc == 6 || tc == 8) && n_open != 0) fail("a file was opened");
        frames(2);
        if (tc != 2) for (integer n = 0; n < 40; n++) begin
            w0 = n == 0 ? 0 : n == 1 ? 32767 : $urandom % 32768;
            look({w0[14:0], 2'b00}, good ? gsav[w0] : 32'hFFFF_FFFF);
        end
        settle(); if (n_gwr != 0 || n_dwr != 0) fail("a file written with nothing to write");
        // the DS game saves: its file only
        @(negedge dut.clk_sys); dut.ds.s_wr = 1; @(negedge dut.clk_sys); dut.ds.s_wr = 0;
        settle();
        if (n_dwr != 1 || n_gwr != 0) fail("the DS save's write-back");
        // the game changes the GBA save: an erased sector, bytes in both banks, the first and the last
        erase(3); erase(5'h1F); prog(17'h03010, 8'h5A); prog(17'h1FFFF, 8'h00); prog(17'h1F001, 8'h77); prog(17'h00000, 8'hC3);
        frames(50); if (n_gwr != 0) fail("written back too early");
        prog(17'h10002, 8'h11);
        frames(60); if (n_gwr != 0) fail("written back while the game was still writing");
        settle();
        if (n_gwr != good || n_dwr != 1) fail("the GBA save's write-back");
        if (good) begin
            for (integer n = 0; n < 33023; n++) if (gsav[n] !== want[n]) begin if (errors < 5) $display("  word %h of the file: %h, not %h", n, gsav[n], want[n]); errors++; end
            look(17'h10000, want[16384]);
            // the quit: the DS game's file through 0x0080, and no new write-back
            prog(17'h00005, 8'h44); w0 = n_gwr;
        end
        quit = 1;
        $display("case %0d %0s: path %0d, open %0d, load %0d, GBA file written %0d, DS file written %0d", tc, errors ? "FAILED" : "passed", n_path, n_open, n_load, n_gwr, n_dwr);
        $finish;
    end
    initial begin #400_000_000; $display("case %0d FAILED: time out (path %0d open %0d load %0d)", tc, n_path, n_open, n_load); $finish; end
endmodule
