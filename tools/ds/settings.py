#!/usr/bin/env python3
"""Core Settings of the DS core: the single source for the menu and the RTL.

    settings.py --svh rtl/pocket/nds_settings.svh     write the RTL header
    settings.py --check rtl/pocket/nds_settings.svh   exit 1 if it is stale

tools/ds/package.py builds interact.json from SETTINGS; core_top_ds.sv
decodes the bridge writes with the generated header, so the menu and the
core cannot drift (openfpga-PlayStation's pattern: docs/pocket-stick-settings.md).

Each row: (name, APF variable id, bridge address, packet bit, width,
default value, [(value, option label), ...]). APF's defaultval is the
default option's VALUE, not its position: with Off listed first (position
0, value 1) and defaultval 1, the Pocket defaulted to Off (the maintainer,
2026-11-27), so interact_variables emits the default value for every list.
A row whose id is in CHECKS is an APF checkbox ('check': value 1 on, 0 off)
instead of a list. Labels are Title Case
and at most MAX_LABEL characters: the Pocket's menu cut "L: Layout | R:
Touch Mode" after 19 (#217), in a proportional font.
"""
import argparse
import sys

# Touch Button (id 2) and Screen Layout (id 4) were removed (#217): A
# is the pen and SELECT+R the layout. Ids and addresses are not reused.
# SELECT Combos (id 7 at 0x50000000, 2026-10-28; id 1 was "SELECT + L/R"
# with L/R swap options) became two switches the same day (after
# #746): SELECT + L/R (previous/next layout) and SELECT + A/B/X/Y (touch
# mode), each On or Off; Off, those buttons reach the game with SELECT.
# Rotation (id 8) is "Screen Rotation"; menu order : the two SELECT
# switches, Screen Rotation, Cursor Speed. the maintainer, 2026-11-06: the touch settings
# together after SELECT + A/B/X/Y (touch mode): Touch: Cursor Speed, Touch:
# A/B/X/Y Button, then Screen Rotation. The RTL names stay (TAGS). 0.5.1 :
# Screen Rotation first, and the gesture option Button is "None" (the button
# reaches the game).
# Touch Point (8) is gone from the list (2026-12-15): which buttons carry a point is the Mark Points
# mask's choice now, and a point is where a gesture starts from rather than a mode of its own. 3 bits a button
GESTURES = [(0, 'None'), (1, 'Touch'), (2, 'Circle'), (3, 'Big Circle'), (4, 'Swipe Up'),
            (5, 'Swipe Left'), (6, 'Swipe Down'), (7, 'Swipe Right'), (8, 'Rub')]
# Rub (the maintainer 2026-12-15) is code 8, which needs a 4th bit per button: the gesture field goes 3 -> 4 bits wide
GEST_W = 4
SETTINGS = [
    # Insert Slot 2 (the DS's GBA slot; docs/results/gba-slot-20261219; "GBA Slot" until 2026-12-20, the maintainer: renamed,
    # same id, address and bits so a saved choice carries over): Empty as before (all ones), or the .gba picked with
    # the data slot "Load GBA ROM" (the Pocket lists data-slot loads above every interact variable, so this comes first
    # to keep the two together: Load GBA ROM, Insert Slot 2, Skip Firmware; the maintainer, 2026-12-20), with its save
    # Saves/gba/common/<its name>.sav (the dual-slot features: Pokemon encounters and Pal Park, Castlevania unlocks), or a GBA cartridge in the Pocket's own slot (core_top_ds GBA_CART; the package must
    # power the slot). Changing it while a game runs is pulling the cartridge out or putting it in
    # Cartridge by default (the maintainer 2026-12-20): with no cartridge in the Pocket the slot reads as empty, as Empty does
    ('Insert Slot 2', 30, 0x5000_0050, 10, 2, 2, [
        (0, 'Empty'), (1, 'GBA ROM File'), (2, 'Cartridge')]),
    # Reset Core (BreezyDS 0.2.1): an action. The DS starts again without leaving the core, with the .gba now picked and its save
    # (core_top_ds rl_req). Its packet bit is never set
    ('Reset Core', 34, 0x5000_005C, 13, 1, 0, [(0, '')]),
    # Skip Firmware (the maintainer 2026-12-19, docs/results/fw-boot-20261219): a check, Off by default and kept. Off, the boot
    # program starts both CPUs at the BIOS reset vectors: the DS's own start-up (Health and Safety, then the menu, which
    # starts the cartridge through its KEY1 commands, answered by SERV). On, the boot program loads the game directly.
    # Read at the start (0xF18 bit 1 = not skipped), so a change takes effect at the next launch or reset. Above Screen
    # Mode (2026-12-19), after Insert Slot 2 (2026-12-20)
    ('Skip Firmware', 29, 0x5000_004C, 9, 1, 1, [      # (BreezyDS: On by default, straight into the game as in 0.1)
        (0, 'Off'), (1, 'On')]),
    # Enable Cheats (2026-12-24): a check, On by default and kept, under Skip Firmware. Off, the Cheat Manager's codes stay loaded
    # but none runs (nds_ss chen: no new trap), so it works at once during a game too. What a code has already written stays written
    ('Enable Cheats', 33, 0x5000_0058, 12, 1, 1, [
        (0, 'Off'), (1, 'On')]),
    # (one screen: no Screen Mode, id 31, nor Fill Single Screen, id 15)
    # the maintainer 2026-11-27: "Screen Toggle" and "Cursor Toggle", named for what they toggle, options Off or the combo (ids, values and
    # defaults unchanged, so saved choices carry over; 0 = the combo on). Screen Toggle 2 bits since 2026-11-27
    # (nds_controls toggle): L3, a docked controller's left stick button, cycles the layouts forward (R3 stays the
    # pen); Off and SELECT + L/R keep their values
    # Off is listed first (2026-12-01) and the combo stays the default: defaultval is the default's value (0),
    # which the Pocket reads as a value (Off first with defaultval 1, its position then, defaulted to Off: the maintainer
    # 2026-11-27; main 94c836cb6 had moved the combo first as a workaround)
    ('Screen Toggle', 16, 0x5000_0014, 18, 2, 0, [
        (1, 'Off'), (0, 'SELECT + L/R')]),
    # "Touch Toggle" (2026-12-15; was "Cursor Toggle"): the same id, address and bit
    ('Touch Toggle', 17, 0x5000_0018, 1, 1, 0, [
        (1, 'Off'), (0, 'SELECT + A/B/X/Y')]),
    # "Touch: D-Pad Cursor" (2026-12-15; was "Touch: Cursor Speed"), listed above the buttons. None lets
    # the D-pad reach the game instead of moving the cursor; Slow 1, Normal 3, Fast 6 px/frame as before, and
    # Normal stays the default. The old values shift (0 was Slow, 2 was Fast), so id 27, not Cursor Speed's 6: with the old id a
    # speed saved in 0.5.5 came back one step slower, Slow as None (v0.5.6 as first published)
    ('Touch: D-Pad Cursor', 27, 0x5000_0008, 2, 2, 2, [
        (0, 'None'), (1, 'Slow'), (2, 'Normal'), (3, 'Fast')]),
    # A/B/X/Y in touch mode (2026-11-06, nds_controls.sv): a game button, the pen, or a gesture drawn
    # from the cursor; A is the pen and B/X/Y reach the game by default, as before. Named "Touch: A
    # Button" etc. (2026-11-06); the RTL keeps the SET_A_IN_TOUCH_MODE_* names (TAGS)
] + [(f'Touch: {b} Button', vid, addr, bit, GEST_W, dv, GESTURES)   # 4 bits for Rub (packet bits 20-35)
     for b, vid, addr, bit, dv in [('A', 11, 0x5000_001C, 20, 1), ('B', 12, 0x5000_0020, 24, 0),
                                   ('X', 13, 0x5000_0024, 28, 0), ('Y', 14, 0x5000_0028, 32, 0)]] + [
    # (nor Touch: Mark Points, id 26: its picture needs GuardianSoul's nds_video)
    # the DS's lid (2026-12-17): the game puts itself to sleep while it is on. Not kept: a game never starts closed
    ('Close Lid', 28, 0x5000_0048, 8, 1, 0, [
        (0, 'Off'), (1, 'On')]),
]
PACKET_BITS = 36
MAX_LABEL = 19   # 18 until "Touch: Cursor Speed" (2026-11-06); the menu showed 19 in #217
# RTL names of settings renamed in the menu, so the header's localparams stay put
TAGS = {f'Touch: {b} Button': f'{b}_IN_TOUCH_MODE' for b in 'ABXY'} | {'Touch: D-Pad Cursor': 'DPAD_CURSOR',
        'Screen Toggle': 'SELECT_LR', 'Touch Toggle': 'SELECT_ABXY', 'Insert Slot 2': 'GBA_SLOT'}
ACTIONS = {34}   # APF 'action' variables (ids): a write each press, the value ignored
NOT_KEPT = {28}    # ids the Pocket doesn't save
HIDDEN = {28}      # the hardware has them, the menu doesn't (the lid: save states close it themselves, the maintainer 2026-12-17)
CHECKS = {28, 29, 33} # APF 'check' variables (ids): Fill Single Screen, Touch: Mark Points, Close Lid, Skip Firmware, Enable Cheats (Screen Gap joined Screen Mode, 2026-12-15)


# after this setting (id) lines that only show: the menu reads them back from the core every frame (no 'writeonly'); the core ignores writes there.
# core_top_ds answers with 1 when the DS finds something in its GBA slot (the cartridge, or the .gba that is loaded). A list with
# 'enabled' false stays blank on the Pocket (user, 2026-12-25), so it is enabled; the check and the number show the same value,
# until it is known which of the three the Pocket keeps up to date
_ST = {'address': '0x50000060'}
STATUS = {30: [{'name': 'Slot 2 Status', 'id': 35, 'type': 'list', 'enabled': True, **_ST, 'defaultval': 0,
                'options': [{'value': 0, 'name': 'Cartridge Not Inserted'}, {'value': 1, 'name': 'Cartridge Inserted'}]},
               {'name': 'Slot 2 Inserted', 'id': 36, 'type': 'check', 'enabled': False, **_ST, 'defaultval': 0, 'value': 1, 'value_off': 0},
               {'name': 'Slot 2 Number', 'id': 37, 'type': 'number_u32', 'enabled': False, **_ST}]}


def interact_variables():
    out = []
    for name, vid, addr, _, _, default, options in SETTINGS:
        if out and out[-1]['id'] in STATUS:
            out += STATUS[out[-1]['id']]
        if vid in HIDDEN:
            continue
        if vid in ACTIONS:
            out.append({'name': name, 'id': vid, 'type': 'action', 'enabled': True, 'address': f'0x{addr:08X}', 'value': 1})
            continue
        if vid in CHECKS:
            assert sorted(v for v, _ in options) == [0, 1], name
            out.append({'name': name, 'id': vid, 'type': 'check', 'enabled': True, 'persist': vid not in NOT_KEPT,
                        'writeonly': True, 'address': f'0x{addr:08X}', 'defaultval': default,
                        'value': 1, 'value_off': 0})
            continue
        out.append({'name': name, 'id': vid, 'type': 'list', 'enabled': True, 'persist': True,
                    'writeonly': True, 'address': f'0x{addr:08X}',
                    'defaultval': [v for v, _ in options].index(default),   # position: Off first with value-defaultval 0 defaulted to Off (the maintainer 2026-12-01), so the Pocket reads a position
                    'options': [{'value': v, 'name': t} for v, t in options]})
    return out


def svh():
    lines = ['// Generated by tools/ds/settings.py: do not edit.',
             '// Core Settings: bridge word index (address[7:2] of 0x500000xx), packet bit, width.',
             f'localparam integer SET_BITS = {PACKET_BITS};']
    default = 0
    for name, _, addr, bit, width, dv, _ in SETTINGS:
        tag = TAGS.get(name) or name.upper().replace(' + ', '_').replace('/', '').replace(' ', '_')
        lines.append(f'localparam integer SET_{tag}_IDX = {(addr & 0xFF) >> 2}, SET_{tag}_BIT = {bit}, '
                     f'SET_{tag}_W = {width};   // "{name}"')
        default |= dv << bit
    lines.append(f"localparam [SET_BITS-1:0] SET_DEFAULT = {PACKET_BITS}'h{default:05X};")
    return '\n'.join(lines) + '\n'


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--svh')
    ap.add_argument('--check')
    a = ap.parse_args()
    for name, vid, addr, bit, width, dv, options in SETTINGS:
        assert addr >> 8 == 0x500000 and bit + width <= PACKET_BITS and (vid in ACTIONS or dv in [v for v, _ in options]), name
        assert all(v < 1 << width for v, _ in options), name
        for label in [name] + [t for _, t in options]:
            assert len(label) <= MAX_LABEL, f'menu label too long ({len(label)} > {MAX_LABEL}): {label!r}'
    if a.svh:
        open(a.svh, 'w').write(svh())
    if a.check:
        if open(a.check).read() != svh():
            sys.exit(f'{a.check} is stale: run tools/ds/settings.py --svh {a.check}')


if __name__ == '__main__':
    main()
