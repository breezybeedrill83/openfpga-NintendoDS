"""The games' L+R+START+SELECT soft reset: run after yes-no.py (one-screen.py's edit format)."""
import hashlib
E = r"""
@rtl/pocket/nds_controls.sv
#147 148 4
            // (L and R together cancel out, as one after the other does, and START, which ends the combos, undoes the one
            // it finds held: the games' L+R+START+SELECT leaves the view as it was)
            if (((c_next && !combo_d[1]) != (c_prev && !combo_d[2])) || l3_up || (buttons[15] && combo_d[1] != combo_d[2]))
                flip <= !flip;
@rtl/pocket/psx_pocket_pad_combo.sv
#84 85 1
    assign buttons[SELECT]=enabled ? select&(passed|start)|tap : select;
#55 55 1
                if(start) passed<=1;
#42 43 2
    wire start=keys_cpu[15];
    wire modifier=select&!passed&!start&enabled;
#14 15 3
// straight through. START with it is no combo either: everything then reaches
// the game until Select is released (the games' own L+R+START+SELECT soft
// reset, whatever the order the four go down or up in). A docked controller's own L2/R2/L3/R3 bits pass through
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
assert h.hexdigest() == "e15b864925dc6b9b6f7b7bb56018b4833c07be90aab6d8c5e71630bcfd0a675c", "soft-reset: not the expected result"
for f, t in out.items():
    open(f, "w").write("\n".join(t))
