"""The battle's two-button prompts (YES/NO ...) on the one screen: run after gba-slot.patch and one-screen.py (its edits' format)."""
import hashlib
E = r"""
@rtl/pocket/nds_combine.sv
#47 48 1
            ask <= is_ask; sel <= is_ask ? s_y || s_n : is_cmd && s_sel; sel_no <= s_n;
#45 46 1
        if (reset || !en) begin mode <= 0; hold <= 0; ask <= 0; sel <= 0; sel_no <= 0; end
#41 42 1
    wire is_ask = s_red && s_ob, is_cmd = s_red && s_or && s_b1 || is_ask, is_mov = s_b0 && s_b1 && s_b2;
#29 30 3
            {8'd160, 8'd40}:  begin s_or <= orange; s_ob <= blue; end
            {8'd42, 8'd9}:    s_y <= red;       // the cursor's corner on the upper button, on the lower one
            {8'd113, 8'd9}:   s_n <= red;
#23 24 1
    reg s_red = 0, s_or = 0, s_b0 = 0, s_b1 = 0, s_b2 = 0, s_sel = 0, s_g0 = 0, s_g1 = 0, s_w = 0, s_ob = 0, s_y = 0, s_n = 0;
#14 15 3
    output reg ask = 0,                     // ... and they are a prompt's two buttons (YES/NO, "Use next Pokemon" ...)
    output reg sel = 0,                     // FIGHT, or one of the prompt's, is the chosen one
    output reg sel_no = 0                   // ... the prompt's lower one
@rtl/pocket/nds_combine_map.sv
#23 23 1
        3'd5: off = k >= 7'd37 ? 8'd127 : k >= 7'd24 ? 8'd110 : k >= 7'd19 ? 8'd91 : k >= 7'd18 ? 8'd74 : k >= 7'd5 ? 8'd57 : 8'd39;
#2 3 2
// Line k of the combined picture's lower part, segment seg (commands: 0 FIGHT, 1 BAG and POKeMON, 2 RUN; moves: 0; a YES/NO
// prompt: moves and 1):
@rtl/pocket/nds_video.sv
#252 253 4
    // (a prompt's chosen button is marked the same way)
    wire hl = !cb_moves_o && cb_sel && (cb_ask
        ? (k >= 8'd19) == cb_no && (buf_x < 9'd2 || buf_x > 9'd253 || k < 8'd2 || k == 8'd18 || k == 8'd19 || k == 8'd20 || k == 8'd37)
        : buf_x < 9'd76 && (buf_x < 9'd2 || buf_x > 9'd73 || k < 8'd2 || k > 8'd35));
#195 196 1
                    if (!cb_moves_o && !cb_ask && seg != 2'd2) begin seg <= seg + 1'b1; fq <= 0; r_req <= 1; end
#183 184 1
    nds_combine_map cmap (.clk(clk), .moves(cb_moves_o || cb_ask), .k(f_k[6:0]), .seg(cb_ask ? 2'd1 : seg), .word({fq, fw}), .seg_start(r_req && fq == 0), .take(r_rvalid),
#121 122 1
        .mode(cb_mode), .cmd(cb_cmd), .ask(cb_ask), .sel(cb_sel), .sel_no(cb_no));
#67 68 1
    wire cb_cmd, cb_sel, cb_ask, cb_no;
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
assert h.hexdigest() == "d30f9031ff4a1b29910bac17a92382f8f8158a31765edd9dfa13531038b21c81", "yes-no: not the expected result"
for f, t in out.items():
    open(f, "w").write("\n".join(t))
