/* SPDX-License-Identifier: MIT
 * The ROM cache's policy on SERV (rtl/pocket/nds_cart_scpu.sv): the same
 * steps as nds_cart_cache.sv's state machine (its header documents the
 * layout and the strategy), in the same order, so that the same client
 * reads give the same APF commands, slots and table.
 */
typedef unsigned int u32;

#define TABLE_W 0x300000u
#define OWNER_W 0x340000u
#define NDT_W   (TABLE_W - 0x400u)
#define CACHE_W 0x400000u
#define PREFETCH 1
/* blocks fetched past the one asked for, in a demand run and in a prefetch run (at most the table's
 * read-ahead field, up to 4). 0 (2026-11-06, docs/memory-replay.md "Read-ahead of one block"): on the
 * Pocket's link (0.9 ms a command + 2.3 ms a block) unread read-ahead blocks the next demand miss;
 * White 2's event start at the Route 19 gate waited 72 ms in one frame with 4, 28 ms with 0, and every
 * census trace stalls less */
#define AHEAD 0
/* a prefetch run's blocks past its first: 0 after a demand miss that starts a stream; each time the client reaches
 * the stream's prefetched run, or outruns it, the next run takes 2 x + 1, up to PF_MAX. Random reads keep one-block
 * prefetches; a stream gets ahead of the client (docs/memory-replay.md, "Prefetch ramp"). 3 (runs of 1, 2, then 4
 * blocks): the Pocket's commands cost 4.3 ms for one block, 7.7 for two and 21.4 for eight (docs/sd-probe.md), so a
 * long run brings a block in about 3 ms, a DS card's pace; with 2-block runs (1, until 2026-12-22) 3.85. 4 (runs of
 * 5) stalls as long in all, and a miss behind one waits 14.1 ms instead of 11.9 (docs/results/cart-load-20261222) */
#ifndef PF_MAX
#define PF_MAX 3
#endif
/* EARLY 1: a block is read as soon as its own words are in SDRAM, not at the end of its command (docs/results/
 * cart-load-20261222). The bridge's words go to SDRAM in order through one FIFO, so a block is in when its last word
 * is: send() puts MARKW there and landed() looks for it to change. A block whose own last word is MARKW, or the
 * file's short last block, waits for the command's marker as before. A demand miss is then a run in flight like a
 * prefetch, its block first, so a stream's miss brings the stream's next blocks with it */
#ifndef EARLY
#define EARLY 1
#endif
#define MARKW 0x5AC3E197u
/* FILL_T: once no miss and no stream's prefetch has gone out for this many controls frames (60 a second), blocks are read
 * ahead into the cache's free slots, one at a time, until the game misses again: first those around the last misses that
 * started a stream (FILL_B before to FILL_A after it, the newest stream first), then the ROM from its start. A real card
 * always answers in time: a game that streams textures from it in the VBlank (Transformers: Decepticons) has 0.3 ms to
 * spare, one miss costs 2 ms or more (docs/results/cart-load-20261222). It takes free slots only (the hand's first
 * round), so nothing the game has read goes; their reference bits are clear, so they are the first to go later.
 * It pauses for FILL_P frames when a block's marker took FILL_L frames or more (the Pocket is busy: a save written, a
 * slow SD card) and ends for good at the first error. While the Pocket reads or loads a save state no command may go out
 * at all: rtl/pocket/nds_fetch_hold.sv (core_top_ds SS_FHOLD) keeps one back, and a core without it must not run a
 * firmware with the fill. 0: no fill */
#ifndef FILL_T
#define FILL_T 6
#endif
#define FILL_B 16u
#define FILL_A 64u
#define FILL_L 3
#ifndef FILL_P
#define FILL_P 300
#endif
/* and with nds_cart_scpu PART (status bit 18) a missed block is read while it still lands, from its first quad on */
#define S_PART (1u << 18)
/* streams, each with its own prefetch (docs/memory-replay.md, "Streams"): White 2 reads its map archive as two
 * interleaved sequential streams; with one prefetch each stream's miss replaced the other's prefetch. A demand
 * miss on a stream's next block continues it, any other starts one in the least recently used entry; the
 * cache's new-block event (write 5 bit 29) tells when the client enters a stream's last prefetched run */
#define NS 4
#define NONE 0xFFFFFFFFu
/* the GBA slot's .gba (core_top_ds GBA_SLOT, rtl/ds/nds_gbaslot.sv): its byte a is ROM byte 0x20000000 + a, block
 * GBA_B0 + a / 4096, fetched from data slot 13 (core_top_ds picks the slot by offset bit 29). Up to 32 MiB: 8192
 * table entries, cleared at start. A block past the file's end (the APF answers with an error) is filled with the
 * slot's open bus (the halfword at a reads a / 2, melonDS), once, after three retries (an SD error looks the same). The flash chip's ID word for
 * nds_gbaslot's ID mode at VRAM-port byte 0xE8000 (SDRAM word 0x3A000): Sanyo LE26FV10N1TS, 0x62 0x13 */
#define GBA_B0   0x20000u
#define GBA_N    8192u
#define GBA_IDW  0x3A000u
#define GBA_ID   0x13621362u

#define IO(r)   (*(volatile u32 *)(0x80000000u + 4u * (r)))
#define SD(w)   (*(volatile u32 *)(0x40000000u + 4u * (w)))
#define SD8(w)  ((volatile unsigned char *)(0x40000000u + 4u * (w)))

/* status (read 0 / 3) */
#define S_MISS   (1u << 31)
#define S_SEEN   (1u << 30)
#define S_MK     (1u << 29)
#define S_MKERR  (1u << 28)
#define S_BUSY   (1u << 27)
#define S_REF    (1u << 26)
#define S_LASTV  (1u << 25)
/* control (write 6) */
#define C_READY  1u
#define C_FAIL   2u
#define C_MISS   4u
#define C_LAST   8u
#define C_SEEN   16u
#define C_GO     64u      /* release the held client */
#define C_DUE    128u     /* a prefetch is due */
#define C_UNDUE  256u
#define C_LANDED 512u     /* the background prefetch is finished */
#define S_HOLD   (1u << 24)
#define S_DUE    (1u << 23)
#define S_CPEND  (1u << 21)   /* a controls frame waits (read 4 takes it) */
#define S_KQ     (1u << 19)   /* a card command waits (below) */
#define S_CPEN   (1u << 20)   /* at that frame: the pen was down */

static u32 rom_size, nblocks, hand, wrapped, SLOTS, scanning;
/* the run */
static u32 lb, run_n, run_ra[5], run_slot[5];
/* the prefetch in flight (one at a time) */
static u32 pf_fly, pf_lb, pf_k, pf_n, pf_bad;
/* streams: the next block to fetch (NONE: the file ends), the first block of the last prefetched run (NONE: not
 * watched), the next run's blocks past its first, a prefetch due, last use */
static u32 s_next[NS], s_trig[NS], s_ahead[NS], s_due[NS], s_used[NS], now;
/* the fill: the next block to look at from the ROM's start, a fill block in flight and its controls frames, the last even
 * slot it took, the streams' next block and end; controls frames since the last miss or prefetch (negative: a pause) */
static u32 fl_b, fl_fly, fl_late, fl_ev, fl_n[NS], fl_e[NS];
static u32 fl_end;
/* what the core has (nds_cart_scpu OPTS, read 1's bits 31:30, 0 in one before them), so that this file is right on all of them:
 *   OPT_OPEN  nds_apf_host LINK_FIX 8: slot 1's name and open. Without it the host takes those commands for reads of the GBA save
 *   OPT_HOLD  nds_fetch_hold. Without it: no more read-ahead once a save state has been made or loaded (its check sum) */
static u32 core_opt, fl_ss;
#define OPT_OPEN (1u << 31)
#define OPT_HOLD (1u << 30)
#define SS_SUM SD(0x100003u)
static int fl_t;

static void ctl_poll(u32 st);     /* the controls' step while waiting (below) */

static u32 ref_get(u32 s) { IO(4) = s; return IO(0) & S_REF; }
static void ref_set(u32 s, u32 v) { IO(4) = s | v << 16 | 1u << 17; }

static u32 min_u(u32 a, u32 b) { return a < b ? a : b; }
static u32 min_ra(u32 ra, u32 after) { return ra > after ? after & 7u : ra; }

/* The run's slots are ready before it is known: spare holds the next five of the CLOCK, their old blocks evicted, and
 * is refilled after each command goes out (the client waits or is held then: an eviction may take the block it reads).
 * They are used in the order they were taken, so they are always the last ones the hand passed */
#define NSP 5
static u32 spare[NSP], sp_i;

/* the last word of a slot in SDRAM, and its first quad's */
#ifndef RETRY_N
#define RETRY_N 2000u
#endif
#define SLASTW(s) (CACHE_W + ((s) << 10) + 1023u)
#define SQUAD0W(s) (CACHE_W + ((s) << 10) + 3u)

/* the next slot (CLOCK), its old block evicted. In the hand's first round no slot has an owner and no reference bit
 * counts (nothing clears them: stale after a reset, garbage in SDRAM) */
static u32 take(void)
{
    for (;;) {
        u32 h = hand;
        hand = hand == SLOTS - 1 ? 0 : hand + 1;
        /* a pair of slots has one bit: looked at on the even slot; the odd one then goes too */
        if (wrapped && !(h & 1) && ref_get(h)) { ref_set(h, 0); hand = h + 2 == SLOTS ? 0 : h + 2; continue; }
        ref_set(h, 1);
        u32 o = wrapped ? SD(OWNER_W + h) : 0;
        if (o >> 31) {
            u32 b = o & 0x3FFFFu;
            volatile unsigned char *t = SD8(TABLE_W + b);   /* byte enables 0111: the read-ahead field stays */
            t[0] = 0; t[1] = 0; t[2] = 0;
            if ((IO(0) & S_LASTV) && (IO(2) & 0x3FFFFu) == b) IO(6) = C_LAST;
        }
        if (hand == 0) wrapped = 1;
#if EARLY
        SD(SLASTW(h)) = MARKW;
        SD(SQUAD0W(h)) = MARKW;
#endif
        return h;
    }
}

/* the run sent: its slots' owners, and as many new spares */
static void refill(void)
{
    for (u32 k = 0; k < run_n; k++) {
        SD(OWNER_W + run_slot[k]) = 1u << 31 | (lb + k);
        spare[sp_i] = take();
        sp_i = sp_i == NSP - 1 ? 0 : sp_i + 1;
    }
}

#define LASTW(k) SLASTW(run_slot[k])
#define QUAD0W(k) SQUAD0W(run_slot[k])

static void send(u32 len, u32 bg)
{
    while (IO(0) & S_BUSY) ;
    for (u32 k = 0; k < run_n; k++) IO(8 + k) = run_slot[k];
    IO(2) = run_n | lb << 3;
    IO(3) = len | 1u << 31 | bg << 30;
}

/* the run's length in bytes: the file's last block may be a short one */
static u32 run_len(void)
{
    return lb + run_n == nblocks && (rom_size & 0xFFFu) ? ((run_n - 1) << 12) + (rom_size & 0xFFFu) : run_n << 12;
}

/* block k of the run is cached: its slot, then the cached bit. Byte 3 stays: the scan (scan_step) may have set the
 * read-ahead field since the command went out */
static void mark_one(u32 k)
{
    volatile unsigned char *t = SD8(TABLE_W + lb + k);
    *(volatile unsigned short *)t = run_slot[k] & 0x3FFFu;
    t[2] = 1;
}

#ifdef ERR_LOG
/* the SD card's errors, in free words of the save state's header (byte 0x20 on, sw/savestate/ss9.c struct head has 24 bytes), so
 * a state made later shows them: magic, errors, the longest run of errors on one block, that block */
#define ELOG (&SD(0x100008u))
static __attribute__((noinline, minsize)) void elog(u32 n)
{
    volatile u32 *p = ELOG;
    if (p[0] != 0x31525245u) { p[0] = 0x31525245u; p[1] = 0; p[2] = 0; }
    p[1]++;
    if (n > p[2]) { p[2] = n; p[3] = lb; }
}
#else
#define elog(n)
#endif

static void mark_valid(void)
{
    for (u32 k = 0; k < run_n; k++) mark_one(k);
}

static u32 run_cont(void)
{
    return run_ra[run_n - 1] != 0 && lb + run_n < nblocks;
}

/* a command in the foreground: its error, once the marker is there. The controls go on */
static __attribute__((noinline)) u32 ask(u32 len)
{
    u32 st;
    send(len, 0);
    while (!((st = IO(0)) & S_MK)) ctl_poll(st);
    return st & S_MKERR;
}

/* the ROM's file opened again, for a card that fails every read of an open file: slot 1's file name, then open that file into slot 1
 * (nds_apf_host LINK_FIX 8: offset bits 29-26 set, bit 25 the open). The name comes into the failing run's first slot, which holds nothing
 * yet, and is given from SDRAM word NAME_W (nds_save_read fnm), flags and size 0: neither made nor resized. An error here: the next round asks
 * again */
#define NAME_W  0x38000u
#define X_NAME1 0x3C000u
#define X_OPEN1 0x3E000u
/* a file name as the Pocket wrote it: 1 if it is one (a path). Its words can come with their first byte at the top (not documented; the
 * words of a file come with it at the bottom): then they are turned here, and turned back in a name that is given (nm_rev) */
static u32 nm_rev;
static __attribute__((noinline, minsize)) void nm_turn(volatile u32 *p)
{
#pragma clang loop unroll(disable)
    for (u32 i = 0; i < 64; i++) { u32 v = p[i]; p[i] = v << 24 | (v & 0xFF00u) << 8 | (v >> 8 & 0xFF00u) | v >> 24; }
}
static __attribute__((noinline, minsize)) u32 nm_ok(volatile u32 *p)
{
    nm_rev = p[0] >> 24 == '/' && (p[0] & 0xFFu) != '/';
    if (nm_rev) nm_turn(p);
    return (p[0] & 0xFFu) == '/';
}
/* slot 1's file name (its path, 256 bytes at most) to q, by way of the run's first slot; all 0 if there is none. Returns whether it came */
static __attribute__((noinline, minsize)) u32 name1(volatile u32 *q)
{
    volatile u32 *p = &SD(CACHE_W + ((run_slot[0] & 0x3FFFu) << 10));
    run_n = 1;
#pragma clang loop unroll(disable)
    for (u32 i = 0; i < 66; i++) p[i] = q[i] = 0;
    lb = X_NAME1;
    if (ask(4096) || !nm_ok(p)) return 0;
#pragma clang loop unroll(disable)
    for (u32 i = 0; i < 64; i++) q[i] = p[i];
    return 1;
}
static __attribute__((noinline, minsize)) void reopen(void)
{
    u32 b = lb, n = run_n;
    if (name1(&SD(NAME_W))) {
        if (nm_rev) nm_turn(&SD(NAME_W));
        lb = X_OPEN1;
        ask(4096);
    }
    lb = b; run_n = n;
}
/* The Cheat Manager's file (data slot 16, SDRAM byte 0x3C4000, 24 KiB at most) may have codes for one copy of the game, by the name of
 * its file: the name right behind it, for the boot program's reader (sw/cheats/read9.c NAME9). Asked for once, at the start, before the
 * ROM's first read, and only if there is a cheat file */
#define CHT_W   0xF1000u
#define CHT_NM  0xF2800u
#define CHT_ID  0x31544843u   /* "CHT1" */

/* fetch block b's run (b not cached), cap blocks past b; pfm: a background prefetch. Returns whether the file goes
 * on past the run */
static u32 fetch(u32 b, u32 pfm, u32 cap)
{
    lb = b;
    u32 q = SD(TABLE_W + lb);
    u32 after = nblocks - 1 - lb;
    run_ra[0] = q >> 29; run_n = 1;
    u32 ext = min_ra(q >> 29, after);
    if (ext > cap) ext = cap;
    if (ext != 0) {
        for (;;) {
            q = SD(TABLE_W + lb + run_n);
            if (q & 1u << 16) break;
            run_ra[run_n] = q >> 29;
            if (run_n++ == ext) break;
        }
    }
    for (u32 k = 0, i = sp_i; k < run_n; k++) { run_slot[k] = spare[i]; i = i == NSP - 1 ? 0 : i + 1; }
    u32 len = run_len();
    if (pfm) {
        send(len, 1);
        refill();
        pf_fly = 1; pf_lb = lb; pf_n = run_n;
        return run_cont();
    }
    for (u32 tries = 0;; tries++) {
        if (!ask(len)) break;
        elog(tries + 2);                            /* (the background command before it failed too, as a rule) */
        if (tries < 3) continue;
        if (lb >= GBA_B0) {                         /* the .gba: past its end, the slot's open bus */
            volatile u32 *p = &SD(CACHE_W + ((run_slot[0] & 0x3FFFu) << 10));
            u32 h = (lb - GBA_B0) << 11;            /* the block's first halfword's value */
            for (u32 k = 0; k < 1024; k++, h += 2) p[k] = (h & 0xFFFFu) | ((h + 1) & 0xFFFFu) << 16;
            break;
        }
#ifdef RETRY_MUT
        IO(6) = C_FAIL; break;                      /* (mutant: as before 2026-12-22, a block that failed four times is taken as good) */
#endif
        /* the SD card answers errors (a wake, a slow card): the game waits, the controls go on, and the block is asked for
         * again every 20 ms or so. It is never marked cached before it is there */
        for (u32 n = RETRY_N; n; n--) ctl_poll(IO(0));
        if ((tries & 3) == 3 && core_opt & OPT_OPEN) reopen();
    }
    mark_valid();
    refill();
    return run_cont();
}

#if EARLY
/* a new stream's miss: its block's command goes out before anything else */
static u32 fetch_one(u32 b)
{
    lb = b; run_n = 1; run_slot[0] = spare[sp_i];
    send(run_len(), 1);
    run_ra[0] = SD(TABLE_W + b) >> 29;
    refill();
    pf_fly = 1; pf_lb = b; pf_n = 1;
    return run_cont();
}
#endif

#pragma clang attribute push(__attribute__((minsize)), apply_to = function)   /* (not the cache's own path) */
/* the GBA slot's save (nds_apf_host GBA_ID has the commands): /Assets/<...>/x.gba's save is /Saves/<...>/x.sav, the
 * file the Pocket's GBA cores use. It is opened, never made or resized; 128 KiB of it go to the flash at SDRAM word
 * GSV_W. No such file, or a shorter one (another save type): the flash is erased, and nothing is written back */
#define GSV_W  0x30000u
#define SAVE_W 0x40000u                             /* the DS card's save: nds_save_read shows it to the Pocket */
#define X_GET  0x30000u
#define X_OPEN 0x34000u
#define X_READ 0x38000u
static u32 xs;                  /* the slot the answers come into: 0 at the start, a spare one later (it holds nothing) */
static u32 c_gs;                /* write 1's bits 15 and 13:10 (nds_controls gba_st): the .gba: 2:0 its colour (nds_video: 1 any game, 2 Ruby, 3 Sapphire, 4 Emerald,
                                 * 5 FireRed, 6 LeafGreen), 0 if none can be read; 8 its name came; 32 its save is in, or with colour 0 something was read */
static u32 xcmd(u32 b)
{
    lb = b; run_n = 1; run_slot[0] = xs;
    return ask(4096);
}

static void gba_save(void)
{
    volatile u32 *buf = &SD(CACHE_W + (xs << 10)), *f = &SD(GSV_W);
    volatile unsigned char *p = (volatile unsigned char *)buf, *q = SD8(NAME_W);
    u32 n = 0, bad = 1;
    c_gs = 0;
    /* the slot has a game if the core can read one there: byte 0xB2 of every GBA game's header is 0x96. (Not by the name: a Pocket gave
     * none that was understood, 2026-12-25, and the slot stayed empty) */
    u32 no = 1;
    /* the colour: by the game's code ("AXVE", at 0xAC) or, where that is none of the five, by its title ("POKEMON FIRE", at 0xA0: the four
     * letters at 0xA8). A Pocket showed FireRed and Emerald in other colours (0.2.3, 2026-12-26): an unknown game is read again */
    for (u32 i = 0; i < 4 && c_gs < 2; i++) {
        buf[42] = 0; buf[43] = 0; buf[44] = 0;
        no = xcmd(GBA_B0);
        if (no || (buf[44] >> 16 & 0xFFu) != 0x96) continue;
        u32 gc = buf[43] & 0xFFFFFFu, t = buf[42] & 0xFFFFu;
        c_gs = 1;
        if (gc == ('A' | 'X' << 8 | 'V' << 16) || t == ('R' | 'U' << 8)) c_gs = 2;
        if (gc == ('A' | 'X' << 8 | 'P' << 16) || t == ('S' | 'A' << 8)) c_gs = 3;
        if (gc == ('B' | 'P' << 8 | 'E' << 16) || t == ('E' | 'M' << 8)) c_gs = 4;
        if (gc == ('B' | 'P' << 8 | 'R' << 16) || t == ('F' | 'I' << 8)) c_gs = 5;
        if (gc == ('B' | 'P' << 8 | 'G' << 16) || t == ('L' | 'E' << 8)) c_gs = 6;
    }
    if (!c_gs) { if (!no) c_gs = 32; goto none; }
    for (u32 i = 0; i < 66; i++) buf[i] = SD(NAME_W + i) = 0;
    if (!xcmd(X_GET) && nm_ok(buf)) {
        c_gs |= 8;
        while (n < 255 && p[n]) n++;
        if (n > 12 && p[7] == '/' && p[n - 4] == '.') {
            for (u32 i = 0; i < 7; i++) q[i] = "/Saves/"[i];
            for (u32 i = 8; i < n - 3; i++) q[i - 1] = p[i];
            q[n - 4] = 's'; q[n - 3] = 'a'; q[n - 2] = 'v';
            if (nm_rev) nm_turn(&SD(NAME_W));
            bad = xcmd(X_OPEN);                     /* (given from NAME_W, nds_apf_host sv_nm: the DS game's save is never touched) */
        }
        for (u32 b = 0; b < 32 && !bad; b++) {
            bad = xcmd(X_READ + b);
            for (u32 i = 0; i < 1024; i += 4) { f[i] = buf[i]; f[i + 1] = buf[i + 1]; f[i + 2] = buf[i + 2]; f[i + 3] = buf[i + 3]; }
            f += 1024;
        }
        if (!bad) c_gs |= 32;
    }
none:
    if (bad) for (u32 i = 0; i < 0x8000; i++) SD(GSV_W + i) = NONE;
}

#pragma clang attribute pop
/* (FRESH: a new stream's first block, a run of its own; its first prefetch is one block too) */
#define FRESH NONE
static u32 ramp(u32 a) { return a == FRESH ? 0 : a * 2 + 1 > PF_MAX ? PF_MAX : a * 2 + 1; }

static void due(u32 k)
{
    if (s_next[k] == NONE) return;
    s_due[k] = 1;
    if (fl_t > 0) fl_t = 0;
    IO(6) = C_DUE;
}

/* the client is at another block: in a stream's last prefetched run, fetch the next */
static void seen(u32 b)
{
    now++;
#pragma clang loop unroll(disable)
    for (u32 k = 0; k < NS; k++)
        if (s_trig[k] != NONE && b >= s_trig[k] && b < s_next[k]) {
            s_trig[k] = NONE; s_used[k] = now;
            s_ahead[k] = ramp(s_ahead[k]);
            due(k);
        }
}

/* the first due stream's next run, in the background (the client is held). Blocks already cached are looked
 * past (up to 8): the run starts at the first that is not */
static void prefetch(void)
{
    for (u32 k = 0; k < NS; k++) {
        if (!s_due[k]) continue;
        s_due[k] = 0;
        u32 b = s_next[k], q;
        for (u32 i = 0; (q = SD(TABLE_W + b)) & 1u << 16; i++) {
            if (!(q >> 29) || b + 1 >= nblocks) { b = NONE; break; }   /* the file ends */
            if (i == 7) break;
            b++;
        }
        if (b == NONE) { s_next[k] = NONE; s_trig[k] = NONE; continue; }
        if (q & 1u << 16) { s_trig[k] = b; s_next[k] = b + 1; continue; }   /* still cached: the client reaching it goes on */
        u32 c = fetch(b, 1, s_ahead[k]);
        pf_k = k; s_trig[k] = b;
        s_next[k] = c ? b + run_n : NONE;
        break;
    }
    for (u32 k = 0; k < NS; k++) if (s_due[k]) { IO(6) = C_DUE; break; }
}

/* the fill's next block that is not cached, or NONE */
static __attribute__((noinline, minsize)) u32 fill_next(void)
{
    for (;;) {
        u32 *p = &fl_b, e = nblocks, u = 0;
        for (u32 k = 0; k < NS; k++) if (fl_n[k] < fl_e[k] && s_used[k] >= u) { u = s_used[k]; p = &fl_n[k]; e = fl_e[k]; }
        if (*p >= e) return NONE;
        if (!(SD(TABLE_W + *p) & 1u << 16)) return *p;
        ++*p;
        if (IO(0) & (S_MISS | S_HOLD | S_SEEN | S_CPEND | S_KQ)) return NONE;
    }
}
/* it goes out, in the background (the client is held). A pair of slots shares a reference bit: it is cleared only when
 * both are the fill's */
static __attribute__((noinline, minsize)) void fill(void)
{
    u32 b = fill_next();
    if (b == NONE) return;
    fetch(b, 1, 0);
#ifdef FILL_LB_MUT
    pf_lb++;                                        /* (mutant: the block after it is marked cached) */
#endif
    fl_fly = 1; fl_late = 0;
    u32 s = run_slot[0];
    if (!(s & 1)) fl_ev = s;
    if (fl_ev == (s & ~1u)) ref_set(s, 0);
}

#pragma clang attribute push(__attribute__((minsize)), apply_to = function)   /* (not the cache's own path) */
/* the controls' per-frame work (rtl/pocket/nds_controls.sv FW = 1, whose header has the registers; docs/space-ctl.md):
 * the left stick's D-pad, the cursor and its idle count, the gestures, the touch points and their setup. It runs in
 * steps (c_ph) between the cache's work: the main loop runs a step only while no miss, held client or new-block event
 * waits, and the waits for a command's marker or the host run them too, so a miss waits for one step at most */
static u32 c_ph, c_r, c_set, c_jp, c_x, c_y, c_idle, c_tq, c_fbq, c_act, c_kind, c_btn, c_step, c_w1, c_rl;     /* (c_rl: the files are in again, write 1 says so) */
/* (no Touch: Mark Points here, core_top_ds PTS 0: its picture needs GuardianSoul's nds_video) */
#define K_TOUCH  1            /* the menu's codes: 0 None, 1 Touch, 2 Circle, 3 Big Circle, 4-7 Swipe Up Left Down Right, 8 Rub */
#define K_RUB    8
/* a gesture point's offset, a sixteenth of a turn apart: Circle 2 round(12 sin), Big Circle round(48 sin) */
static const signed char c_sin[32] = { 0, 10, 16, 22, 24, 22, 16, 10, 0, -10, -16, -22, -24, -22, -16, -10,
                                       0, 18, 34, 44, 48, 44, 34, 18, 0, -18, -34, -44, -48, -44, -34, -18 };
/* the right stick's pixels a frame beyond the dead zone of 32 ((deflection - 32) / 8), signed; v: value / 8 */
static inline __attribute__((always_inline)) int c_rate(u32 v)
{
    u32 m = (v & 16 ? v : ~v) & 15;
    int d = m > 4 ? (int)m - 4 : 0;
    return v & 16 ? d : -d;
}
/* c + d clamped to 0..hi */
static u32 c_add(u32 c, int d, int hi)
{
    int v = (int)c + d;
    return v < 0 ? 0 : v > hi ? (u32)hi : (u32)v;
}
#define RTC_OP(v) (IO(13) = (v))
#define RTC_R()   (IO(5) >> 23)
#include "rtc.h"
static void ctl_step(void)
{
    u32 r = c_r, ph = c_ph;
    if (ph == 1) {                                  /* the frame's inputs; the left stick; the cursor */
        c_r = r = IO(4); c_set = IO(5);
        u32 touch = r >> 8 & 1;
        u32 w = 0;
        for (u32 sh = 16; sh >= 10; sh -= 6) {      /* LY, LX: 16 x value / 128 */
            u32 v = r >> sh & 63;                   /* pressed below 0x40 / above 0xC0, held below 0x58 / above 0xA8 */
            w = w << 4 | (v < 16) | (v > 48) << 1 | (v < 22) << 2 | (v > 42) << 3;
        }
        c_w1 = w;
        u32 jp = c_jp, dpad = r & 15, rate = c_set >> 16 & 3;
        c_jp = r;                                   /* the cursor's rate: the frame before's sample */
        int dx = c_rate(jp >> 22), dy = c_rate(jp >> 27);
        u32 use = r >> 9 & 1 && (dx | dy);
        if (touch) {
            int s = "\0\1\3\6"[rate];
            dx = dpad & 4 ? -s : dpad & 8 ? s : 0;
            dy = dpad & 1 ? -s : dpad & 2 ? s : 0;
            use |= dpad && rate;
        }
        if (use) { c_x = c_add(c_x, dx, 255); c_y = c_add(c_y, dy, 191); }
        /* shown for 180 frames after its last use (the pen, touch mode coming on and setup count) */
        c_idle = use || (touch && !c_tq) || (IO(0) & S_CPEN) ? 180 : c_idle ? c_idle - 1 : 0;
        c_tq = touch;
    } else if (ph == 2) {                           /* the face buttons: the gesture */
        u32 touch = r >> 8 & 1, fb = r >> 4 & 15, hit = fb & ~c_fbq;
        c_fbq = touch ? fb : 15;                    /* (a button held as touch mode starts draws nothing) */
        if (!touch) c_act = 0;
        else {
            u32 b, k = 0;
            for (b = 0; b < 4; b++) if (hit >> b & 1 && (k = c_set >> 4 * b & 15)) break;
            if (k) {                                /* a press starts a gesture, taking over from a running one */
                if (k >> 2 == 1) {                  /* a swipe reads on the turned screen: CW one direction on, CCW one back */
                    u32 rot = c_set >> 20 & 3;
                    k = 4 | ((k + (rot == 2 ? 1 : rot == 1 ? 3 : 0)) & 3);
                }
                c_step = c_act ? ~0u : 0;           /* (-1: the pen lifts for a frame between the two) */
                c_act = 1; c_kind = k; c_btn = b;
            } else if (c_act) {
                u32 held = fb >> c_btn & 1;
                k = c_kind; c_step++;
                if (k == K_TOUCH) c_act = held;
                else if (c_step == (k == K_RUB ? 8 : k & 4 ? 7 : 16)) { c_step = 0; c_act = k >> 2 != 1 && held; }
            }
        }
    } else if (ph == 5) {                           /* the DS's clock */
        rtc_step();
        ph = (u32)-1;
    } else {                                        /* the pen's point and the results */
        u32 x = c_x, y = c_y, act = c_act && c_step != ~0u, k = c_kind;
        if (act) {
            int dx = 0, dy = 0;
            if (k == K_RUB) {                       /* 2 px each way in 8 steps, x and y opposite: 0 1 2 1 0 -1 -2 -1 */
                u32 a = c_step & 3;
                dx = a == 3 ? 1 : (int)a;
                if (c_step & 4) dx = -dx;
                dy = -dx;
            } else if (k & 4) { dx = (int)c_step * 16; if (!(k & 2)) dx = -dx; if (!(k & 1)) { dy = dx; dx = 0; } }
            else if (k != K_TOUCH) { const signed char *t = c_sin + (k & 1) * 16; dx = t[c_step]; dy = -t[(c_step + 4) & 15]; }
            x = c_add(x, dx, 255); y = c_add(y, dy, 191);
        }
        IO(1) = c_w1 | act << 8 | (c_idle != 0) << 9 | c_gs << 10 | c_rl << 14 | x << 16 | y << 24;
        if (c_rl) { c_rl = 0; c_set = 0; }
        ph = 4;
    }
    c_ph = ph + 1;
}
#pragma clang attribute pop
static __attribute__((noinline)) void ctl_poll(u32 st)
{
    if (!c_ph && (st & S_CPEND)) c_ph = 1;
    if (c_ph) ctl_step();
}

#pragma clang attribute push(__attribute__((minsize)), apply_to = function)   /* (not the cache's own path) */
/* a ROM word through the cache (its block fetched if it isn't cached) */
static u32 rom_word(u32 a)
{
    u32 b = a >> 12, q = SD(TABLE_W + b);
    if (!(q & 1u << 16)) { fetch(b, 0, 0); q = SD(TABLE_W + b); }
    return SD(CACHE_W + ((q & 0x3FFFu) << 10) + ((a & 0xFFFu) >> 2));
}

/* the read-ahead fields without the plugin's table: the rule of nds_cart_cache.sv's start-up scan and the plugin's
 * .ndt (tools/pocket-plugin/src/rom.rs Rom::table): for the ARM9 and ARM7 binaries and every FAT entry, a span
 * [s, e) clipped to the ROM, each block whose first byte is in it gets min(4, blocks of the span after it); later
 * spans overwrite earlier ones; at most 4 x blocks marks. Only for a header whose CRC-16 matches. Without it every
 * field stayed 0, so the Pocket never prefetched (the maintainer's NDSPlay19 log: blocks = fetches; the core does not load
 * the .ndt yet, docs/pocket-plugin.md). The start reads the header and fetches the FAT's blocks; the marks run in
 * the background, a chunk at a time between events (a 512 MiB ROM: 128K blocks, seconds on SERV, during the
 * game's logos) */
static u32 budget, sc_i, sc_n, sc_fo, sc_b, sc_se, sc_end;
/* a cached ROM word, or 0 when its block is not cached */
static u32 cword(u32 a, u32 *v)
{
    u32 q = SD(TABLE_W + (a >> 12));
    if (!(q & 1u << 16)) return 0;
    *v = SD(CACHE_W + ((q & 0x3FFFu) << 10) + ((a & 0xFFFu) >> 2));
    return 1;
}
static u32 scan_start(void)
{
    u32 c = 0xFFFF;                                 /* the header's CRC-16 (0x15E) over 0x000-0x15D */
    for (u32 i = 0, w = 0; i < 0x15E; i++) {
        if (!(i & 3)) w = rom_word(i);
        c ^= w >> 8 * (i & 3) & 0xFFu;
        for (u32 k = 0; k < 8; k++) c = c & 1 ? c >> 1 ^ 0xA001u : c >> 1;
    }
    if (c != (rom_word(0x15C) >> 16)) return 0;
    u32 fo = rom_word(0x48), fs = rom_word(0x4C);
    if (fo >= rom_size || (fo & 3)) fs = 0;
    if (fs > rom_size - fo) fs = rom_size - fo;
    sc_fo = fo; sc_n = 2 + (fs >> 3);               /* spans: ARM9, ARM7, the FAT's entries */
    for (u32 a = fo; a < fo + (fs & ~7u); a += 4096) rom_word(a);
    if (fs & ~7u) rom_word(fo + (fs & ~7u) - 4);
    budget = nblocks * 4; sc_i = 0; sc_b = sc_se = 0;
    return 1;
}

/* up to 64 marks; 0 when the scan is done */
static u32 scan_step(void)
{
    for (u32 k = 0; k < 64; k++) {
        if (sc_b == sc_se) {                        /* the next span */
            if (sc_i == sc_n || budget == 0) return 0;
            u32 s, e, a = sc_i < 2 ? 0x20 + 0x10 * sc_i : sc_fo + 8 * (sc_i - 2);
            sc_i++;
            if (!cword(a, &s) || !cword(a = sc_i <= 2 ? a + 12 : a + 4, &e)) {   /* the FAT's block was evicted: again, */
                sc_i--;                                                     /* once no prefetch is in flight */
                if (!pf_fly) fetch(a >> 12, 0, 0);
                return 1;
            }
            if (sc_i <= 2) e += s;                  /* the binaries: offset and size */
            if (e > rom_size) e = rom_size;
            if (s >= e) continue;
            sc_b = (s + 0xFFFu) >> 12; sc_se = (e + 0xFFFu) >> 12;
            sc_end = sc_se - sc_b > budget ? sc_b + budget : sc_se;
            budget -= sc_end - sc_b;
            continue;
        }
        if (sc_b == sc_end) { sc_b = sc_se; continue; }   /* capped */
        u32 r = sc_se - 1 - sc_b;
        SD8(TABLE_W + sc_b)[3] = (r > 4 ? 4 : r) << 5;  /* byte 3: the cached bit and slot stay */
        sc_b++;
    }
    return 1;
}

#pragma clang attribute pop
/* the background prefetch's marker: mark its run cached (or drop it on an error) */
static __attribute__((noinline, minsize)) void finish_prefetch(u32 st)
{
    pf_fly = 0;
    IO(6) = C_LANDED;
    lb = pf_lb;
    pf_bad = st & S_MKERR;
    if (fl_fly) {
        fl_fly = 0;
#ifndef FILL_ERR_MUT
        if (pf_bad) fl_end = 1;
#endif
#ifndef FILL_LATE_MUT
        if (fl_late >= FILL_L && fl_t >= 0) fl_t = -FILL_P;
#endif
    }
    if (st & S_MKERR) {
        elog(1);                                    /* dropped: the stream's demand miss on it continues it */
        IO(6) = C_LAST;                             /* (nor is it read on, had it begun to be) */
        if (s_trig[pf_k] == pf_lb) { s_next[pf_k] = pf_lb; s_trig[pf_k] = NONE; }
        return;
    }
    mark_valid();
}

/* ---- the card's KEY1 start (the firmware start-up, Core Setting "Skip Firmware" Off, docs/results/fw-boot-20261219) ----
 * The boot program starts the DS's BIOS, which starts the card as a real one: the commands until KEY1's A wait in
 * nds_cart (R_ASK, status bit 19) for an answer here, after melonDS NDSCart CartCommon: unencrypted 9F (FFh), 00 (the
 * header), 90 (chip ID), 3C (KEY1 on), then KEY1-encrypted 4 (KEY2 on), 1 (chip ID), 2 (a 4 KiB secure-area block, in
 * any order) and A (the data mode, which nds_cart then serves itself). Before the BIOS starts, the boot program's
 * own command F0 has the ARM7 BIOS's key table put into VRAM bank C (the ARM7 cannot read its BIOS from the boot
 * program); from it the boot program's ARM7 left the level-2
 * Blowfish keys (from the ARM7 BIOS and the game code) in VRAM bank C, and at bank C + 0x2000 the secure area, which
 * a decrypted dump has encrypted back as melonDS does when a cart is inserted (sw/boot/key1.s key1_fw); the BIOS
 * leaves VRAM alone until the data mode. The secure area goes into its block's cache slot when the BIOS asks for it */
#define K_BYTE(k) (IO(2u + 8u * (k)) >> 18 & 0xFFu)   /* the command's byte k, bus order (nds_cart k1_sel), in SLOTS' zero low byte */
#define KB_W   0x10000u                 /* VRAM bank C (SDRAM byte 0x40000, nds_vram): the keys, 0x412 words */
#define SA_W   (KB_W + 0x800u)          /* bank C + 0x2000: the secure area, 2 KiB, as the card sends it */
#define KB     ((volatile u32 *)(0x40000000u + 4u * KB_W))
static u32 k_mode, k_sa;

#pragma clang attribute push(__attribute__((minsize)), apply_to = function)   /* (not the cache's own path) */
/* Blowfish decryption (melonDS Key1_Decrypt): d[0], d[1] as the ROM's two little-endian words */
static void bf(u32 *d)
{
    volatile u32 *kb = KB;
    u32 y = d[0], x = d[1];
    for (u32 n = 0; n < 16; n++) {
        u32 z = kb[17 - n] ^ x;
        x = (((kb[0x12 + (z >> 24)] + kb[0x112 + (z >> 16 & 0xFFu)]) ^ kb[0x212 + (z >> 8 & 0xFFu)]) + kb[0x312 + (z & 0xFFu)]) ^ y;
        y = z;
    }
    d[0] = x ^ kb[1];
    d[1] = y ^ kb[0];
}
static __attribute__((noinline)) void card(void)       /* (its own function: 370 bytes less in all) */
{
    u32 c0 = K_BYTE(0), kind = 2, a = 0, dm = 0;
#ifndef CARD_FLY_MUT
    if (pf_fly) {                           /* a background command under way: rom_word's would take its slots and its marker */
        u32 st;
        while (!((st = IO(0)) & S_MK)) ctl_poll(st);
        finish_prefetch(st);
    }
#endif
    /* the boot program's F0 begins a start, also a second one (the DS switched itself off, core_top_ds PWR_RESTART: this
     * firmware runs on); an encrypted command looks like it once in 2^32 */
    if (c0 == 0xF0u && !(K_BYTE(1) | K_BYTE(2) | K_BYTE(3))) k_mode = 0;
    if (k_mode == 0) {
        if (c0 == 0x9Fu) kind = 3;
        else if (c0 == 0x00u) kind = 0;
        else if (c0 == 0x90u) kind = 1;
        else if (c0 == 0xF0u)               /* (the boot program's, before the BIOS: the ARM7 BIOS's KEY1 table to bank C */
            for (u32 i = 0; i < 0x412u; i++) SD(KB_W + i) = SD(0x240000u + 12u + i);   /* for key1.s key1_fw) */
        else if (c0 == 0x3Cu) {
            u32 a9 = rom_word(0x20);        /* a decrypted dump's secure area: the boot program's encrypted copy */
            k_mode = 1;
            k_sa = a9 >= 0x4000u && a9 < 0x8000u && !(a9 & 0x7FFu) && rom_word(a9) == 0xE7FFDEFFu
                   && rom_word(a9 + 0x10) != 0xE7FFDEFFu ? a9 : 0;
        }
    } else {
        u32 d[2];
        d[1] = c0 << 24 | K_BYTE(1) << 16 | K_BYTE(2) << 8 | K_BYTE(3);
        d[0] = K_BYTE(4) << 24 | K_BYTE(5) << 16 | K_BYTE(6) << 8 | K_BYTE(7);
        bf(d);
        u32 k = d[1] >> 28;
        if (k == 1) kind = 1;
        else if (k == 2) {                  /* a secure-area block: 0x4000-0x7000 */
            kind = 0; a = d[1] & 0xF000u;
            rom_word(a);                    /* cached, then the encrypted secure area into its slot */
            if (k_sa >> 12 == a >> 12) {
                u32 s = CACHE_W + ((SD(TABLE_W + (a >> 12)) & 0x3FFFu) << 10) + ((k_sa & 0xFFFu) >> 2);
                for (u32 i = 0; i < 512; i++) SD(s + i) = SD(SA_W + i);
            }
        } else if (k == 0xA) { dm = 1; k_mode = 2; }
    }
    IO(13) = kind << 30 | (a >> 2 & 0x3FFFu) << 16 | 1u << 12 | dm << 11;
}

static __attribute__((noinline)) void init(void)
{
    rtc_init();                                     /* (before C_READY, which the DS's boot program waits for) */
    if (IO(1) & OPT_OPEN && SD(CHT_W) == CHT_ID) name1(&SD(CHT_NM));   /* (its way too is slot 0: before scan_start, as gba_save) */
#ifndef GSV_LATE_MUT
    gba_save();                                     /* first: its buffer is cache slot 0, where scan_start puts the DS card's
                                                     * header (wiped, the DS menu and a direct start find no card) */
#endif
    core_opt = IO(1);
    rom_size = core_opt & 0x3FFFFFFFu;
    SLOTS = IO(2) >> 18;
    for (u32 k = 0; k < NSP; k++) spare[k] = take();
    nblocks = (rom_size >> 12 & 0x3FFFFu) + ((rom_size & 0xFFFu) != 0);
    if (SD(NDT_W) == 0x3154444Eu && SD(NDT_W + 1) == 1 && SD(NDT_W + 3) == rom_size)
        SD(NDT_W) = 0;                              /* the plugin's table: use it once */
    else {
        for (u32 b = 0; b < nblocks; b++) SD(TABLE_W + b) = 0;
        scanning = PREFETCH && scan_start();
    }
    for (u32 k = 0; k < NS; k++) { s_next[k] = NONE; s_trig[k] = NONE; }
    for (volatile u32 *p = &SD(TABLE_W + GBA_B0), *e = p + GBA_N; p != e; p += 4) { p[0] = 0; p[1] = 0; p[2] = 0; p[3] = 0; }
    SD(GBA_IDW) = GBA_ID;
#ifdef GSV_LATE_MUT
    gba_save();                                     /* (mutant: as on NDSPlay063dt's first boot image, the header wiped) */
#endif
    /* the save states' program (sw/savestate): both BIOS images' FIQ vectors, which no DS software uses, branch to it
     * (0xFFFF4000 and 0xE000) */
    SD(0x200007u) = 0xEA000FF7u; SD(0x240007u) = 0xEA0037F7u;
    c_x = 128; c_y = 96; c_jp = 0x10u << 27 | 0x10u << 22;   /* (sticks centred; c_fbq follows at the first frame, touch off) */
    fl_ss = SS_SUM;
    IO(1) = c_gs << 10;                             /* (what the GBA slot has, before the DS starts) */
    IO(6) = C_READY;                                /* (controls frames from here) */
    if (PREFETCH) IO(5) = 1u << 29;                 /* new-block events */
}
/* Core Setting "Reset Core" (core_top_ds rl_req, read 5 bit 18): the .gba picked now and its save, as at the start, then the DS starts again
 * (write 1 bit 14, core_top_ds rs_pend). The DS runs on, or waits for a block, until then. The core asks only when no save is
 * on its way to the SD card */
static __attribute__((noinline)) void reload(void)
{
    if (pf_fly) {                                   /* (as card()) */
        u32 st;
        while (!((st = IO(0)) & S_MK)) ctl_poll(st);
        finish_prefetch(st);
    }
    for (u32 i = 0; i < GBA_N; i++) {               /* the old .gba's blocks go */
        u32 q = SD(TABLE_W + GBA_B0 + i);
        if (q & 1u << 16) { SD(OWNER_W + (q & 0x3FFFu)) = 0; SD(TABLE_W + GBA_B0 + i) = 0; }
    }
    IO(6) = C_LAST;
    xs = spare[sp_i];
    gba_save();
    SD(SLASTW(xs)) = MARKW; SD(SQUAD0W(xs)) = MARKW;
    c_rl = 1;
}
#pragma clang attribute pop

void main(void)
{
    init();
    for (;;) {
        if (c_set >> 18 & 1 && !c_rl) reload();
        /* the scan yields to a waiting client (a miss, a hold), not to new-block events: those wait a chunk */
        if (c_ph && !(IO(0) & (S_MISS | S_HOLD | S_SEEN))) { ctl_step(); continue; }
        if (scanning && !(IO(0) & (S_MISS | S_HOLD | S_CPEND | S_KQ))) { scanning = scan_step(); continue; }
        /* the fill: one is due (the client is held while it goes out) */
        if (FILL_T && fl_t >= FILL_T && !pf_fly && !fl_end && !wrapped
            && (core_opt & OPT_HOLD || SS_SUM == fl_ss)
            && !(IO(0) & (S_MISS | S_HOLD | S_SEEN | S_CPEND | S_KQ)) && fill_next() != NONE) IO(6) = C_DUE;
        u32 st = IO(3);                             /* waits for a miss, a trigger, a held client, a controls frame or a card command */
        if (st & S_KQ) card();
        else if (st & S_SEEN) {                          /* the client moved to another cached block */
            IO(6) = C_SEEN;
            seen(IO(2) & 0x3FFFFu);
        } else if (st & S_MISS) {
            if (fl_t > 0) fl_t = 0;
            if (pf_fly) {                           /* the prefetch's command first, then look again */
#if EARLY
                u32 k = (st & 0x3FFFFu) - pf_lb;    /* in the run in flight: read it once it has landed */
                if (k < pf_n) {
                    volatile u32 *p = &SD(LASTW(k));
                    volatile u32 *q = &SD(QUAD0W(k));
                    while (!((st = IO(0)) & S_MK) && *p == MARKW && !((st & S_PART) && *q != MARKW)) ctl_poll(st);
                    if (!(st & S_MK) && *p == MARKW) { IO(7) = 1u << 31 | run_slot[k]; seen(pf_lb + k); continue; }
                    if (!(st & S_MK)) { lb = pf_lb; mark_one(k); IO(6) = C_MISS; continue; }
                }
#endif
                while (!((st = IO(0)) & S_MK)) ctl_poll(st);
                finish_prefetch(st);
                IO(6) = C_MISS;
            } else {
                u32 b = st & 0x3FFFFu, f = NS, fresh = 0;
                now++;
                for (u32 k = 0; k < NS; k++) if (s_next[k] == b) f = k;   /* a stream that outran its prefetch */
#if EARLY
                u32 c = 0;
                if (f == NS && b < GBA_B0 && !pf_bad) { c = fetch_one(b); fresh = 2; }
#endif
                if (f == NS) {                      /* a new one, in the least recently used entry */
                    f = 0;
                    for (u32 k = 1; k < NS; k++) if (s_used[k] < s_used[f]) f = k;
                    s_ahead[f] = 0; fresh |= 1;
                    fl_n[f] = b > FILL_B ? b - FILL_B : 0; fl_e[f] = b < nblocks ? min_u(b + FILL_A, nblocks) : 0;
                } else s_ahead[f] = ramp(s_ahead[f]);
                s_used[f] = now; s_trig[f] = NONE; s_due[f] = 0;
#if EARLY
                if (b < GBA_B0 && !pf_bad) {        /* the miss's own run goes out as a prefetch does; the client keeps
                                                     * waiting, and the next turn sees its block land */
                    if (fresh) s_ahead[f] = FRESH;
                    if (!fresh) c = fetch(b, 1, s_ahead[f]);
                    pf_k = f; s_trig[f] = b;
                    s_next[f] = c ? b + run_n : NONE;
                    continue;
                }
                pf_bad = 0;                         /* (after an error: the whole command, with its retries) */
#endif
                c = fetch(b, 0, AHEAD);
                IO(7) = run_slot[0];                /* read it from its first slot */
                s_next[f] = c ? b + run_n : NONE;
                if (PREFETCH) due(f);
            }
        } else if (st & S_HOLD) {                   /* the client waits: the prefetch's marker or the next prefetch */
            if (pf_fly && (st & S_MK))
                finish_prefetch(st);
            else if ((st & S_DUE) && !pf_fly) {
                IO(6) = C_UNDUE;
                if (FILL_T && fl_t >= FILL_T) fill(); else prefetch();   /* (a miss or a due prefetch clears fl_t) */
            }
            IO(6) = C_GO;
        } else if (st & S_CPEND) {
            c_ph = 1; fl_t++; fl_late++;
        }
    }
}
