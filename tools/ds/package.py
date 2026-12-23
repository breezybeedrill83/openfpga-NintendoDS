#!/usr/bin/env python3
"""Package the DS core for the Pocket (docs/phase2-integration.md).

    package.py apf_top.rbf OUTDIR [--diag] [--desc=TEXT]

Writes OUTDIR/NDS.zip: Cores/GuardianSoul.NintendoDS/ (bit-reversed RBF, the APF JSON and
icon.bin from support/pocket-art/core-icon.png)
and Platforms/nds.json with its image Platforms/_images/nds.bin
(support/pocket-art/ds-banner.png) for cards without a DS platform (install
it only if the card has none). BIOS, firmware and ROMs come from the card's
Assets/nds/common/; none is included.

--diag: the NDSDiag core (docs/diag.md; a core_top_ds DIAG = 1 build): Cores/GuardianSoul.NintendoDSDiag/ in
NDSDiag.zip, with the diagnostics log slot (ID 11, after the save: DIAG_POS 7), which the Pocket writes on
quit to Saves/nds/common/<game>.ndg. --desc: core.json's description (name the build: "NDSDiag #613 ...").
"""
import hashlib
import json
from pathlib import Path
import shutil
import sys
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
from about import ABOUT  # noqa: E402
try:
    import pocket_image  # noqa: E402
except ImportError:     # no PIL (the Laptop's fit node): the images encoded beside the PNGs
    pocket_image = None


def art(png, size):
    """support/pocket-art PNG in the Pocket's image format; without PIL, its committed .bin"""
    if pocket_image:
        return pocket_image.encode(ROOT / 'support/pocket-art' / png, size)
    return (ROOT / 'support/pocket-art' / png).with_suffix('.bin').read_bytes()

ROOT = Path(__file__).resolve().parents[2]
AUTHOR, SHORT = 'breezybeedrill83', 'BreezyDS2'
GBA = False   # BreezyDS2 (Black, White, Black 2, White 2): no GBA slot, so no gba platform, GBA files or GBA Slot setting (core_top_ds GBA_SLOT 0)
CORE = f'{AUTHOR}.{SHORT}'   # the core's folder: installs beside GuardianSoul's core
PLATFORM = 'nds'  # the maintainer 2026-11-06: as the other cores (gba, n64); the release's platform
VERSION = '0.1.1'

NOTICE = """The Nintendo DS core for Analogue Pocket is distributed under the GNU General
Public License, version 3 or (at your option) any later version. It contains
third-party parts under their own terms (the APF template files via MIRLO64,
whose NOTICE and LICENSE are in this folder; sound_i2s and the PocketQuake
PSRAM controller by Adam Gastineau, MIT; SERV by Olof Kindgren, ISC; parts of
the PlayStation core for Analogue Pocket, MIT). Files whose header says MIT are
under the MIT License. The full list is THIRD_PARTY_NOTICES.md in the source:
https://github.com/GuardianSoul/openfpga-NintendoDS

The core was designed to match the behaviour of melonDS, copyright the melonDS
team, GNU General Public License version 3 or later.

MIT License text: Permission is hereby granted, free of charge, to any person
obtaining a copy of this software and associated documentation files (the
"Software"), to deal in the Software without restriction, including without
limitation the rights to use, copy, modify, merge, publish, distribute,
sublicense, and/or sell copies of the Software, and to permit persons to whom
the Software is furnished to do so, subject to the following conditions: The
above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS
IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED.
"""


# parameters 0xA4 as the save's: the Pocket names the file after the launched game
DIAG_SLOT = {'name': 'Diag log', 'id': 11, 'required': False, 'parameters': '0xA4', 'nonvolatile': True,
             'extensions': ['ndg'], 'size_maximum': '0x80000', 'address': '0x70000000'}


def main():
    global CORE
    diag = '--diag' in sys.argv[3:]
    desc = next((a.split('=', 1)[1] for a in sys.argv[3:] if a.startswith('--desc=')),
                'DS Pokemon gen 5 on one screen. Based on GuardianSoul 0.5.6')
    if diag:
        CORE = f'{AUTHOR}.{SHORT}Diag'
    rbf, out = Path(sys.argv[1]), Path(sys.argv[2])
    original = rbf.read_bytes()
    if len(original) < 10000:
        sys.exit('RBF missing or truncated')
    table = bytes(int(f'{b:08b}'[::-1], 2) for b in range(256))
    reversed_rbf = original.translate(table)
    if reversed_rbf.translate(table) != original:
        sys.exit('bit reversal round trip failed')
    shutil.rmtree(out, ignore_errors=True)
    sd = out / 'SD'
    core = sd / 'Cores' / CORE
    core.mkdir(parents=True)
    (core / 'bitstream.rbf_r').write_bytes(reversed_rbf)
    # the Boot ROM slot's image, as sim/pocket_ds/run.py puts it together: the boot ROM, then SERV's firmware at 8 KiB
    boot, scpu = (ROOT / 'sw/boot/bootrom.bin').read_bytes(), (ROOT / 'sw/scpu/cache.bin').read_bytes()
    if len(boot) > 8192 or len(scpu) > 8192:
        sys.exit('boot ROM or SERV firmware too large for nds_boot.bin')
    own = sd / 'Assets' / PLATFORM / CORE
    own.mkdir(parents=True)
    (own / 'nds_boot.bin').write_bytes(boot.ljust(8192, b'\0') + scpu.ljust(8192, b'\0'))
    (core / 'icon.bin').write_bytes(art('core-icon.png', (36, 36)))

    def write(name, value):
        (core / name).write_text(json.dumps(value, indent=2) + '\n')
    write('core.json', {'core': {
        'magic': 'APF_VER_1',
        'metadata': {'platform_ids': [PLATFORM] + (['gba'] if GBA else []), 'shortname': CORE.split('.')[1],
                     'description': desc,
                     'author': AUTHOR, 'url': 'https://github.com/breezybeedrill83/openfpga-NintendoDS', 'version': VERSION, 'date_release': '2026-12-23'},
        'framework': {'target_product': 'Analogue Pocket', 'version_required': '1.1',
                      'sleep_supported': False, 'dock': {'supported': True, 'analog_output': False},
                      'hardware': {'link_port': False, 'cartridge_adapter': 0}},
        'cores': [{'name': 'default', 'id': 0, 'filename': 'bitstream.rbf_r'}]}})
    # Slot order matters: the core writes the log's size into data-table word
    # 9 (slot 4) and finds the others by ID.
    write('data.json', {'data': {'magic': 'APF_VER_1', 'data_slots': [
        {'name': 'NDS ROM', 'id': 1, 'required': True, 'parameters': '0x08', 'deferload': True,
         'extensions': ['nds'], 'size_maximum': '0x20000000', 'address': '0x20000000'},
        {'name': 'ARM9 BIOS', 'id': 2, 'required': True, 'parameters': '0x08', 'filename': 'bios9.bin',
         'size_exact': 4096, 'address': '0x10000000'},
        {'name': 'ARM7 BIOS', 'id': 3, 'required': True, 'parameters': '0x08', 'filename': 'bios7.bin',
         'size_exact': 16384, 'address': '0x10100000'},
        {'name': 'Firmware', 'id': 4, 'required': True, 'parameters': '0x08', 'filename': 'firmware.bin',
         'size_maximum': '0x80000', 'address': '0x10200000'},
        # (no file: it keeps the data-table positions of the slots after it. 0.5.6 has Touch: Mark Points' file here)
        {'name': 'Unused', 'id': 9, 'required': False, 'parameters': '0x08', 'filename': 'unused.bin',
         'size_maximum': 16, 'address': '0x40000000'},
        # after slot 9: core_top_ds's LOG_POS = 4 is its data-table position
        {'name': 'ROM Tables', 'id': 5, 'required': False, 'parameters': '0x08', 'extensions': ['ndt'],
         'size_maximum': '0x90000', 'address': '0x30000000'},
        # the game's save (docs/saves.md): nonvolatile, named after the launched
        # .nds, Saves/nds/common/<game>.sav; the core writes the chip size into
        # its data-table word (position 6: core_top_ds's SAVE_POS)
        {'name': 'Save', 'id': 10, 'required': False, 'parameters': '0xA4', 'nonvolatile': True,
         'extensions': ['sav'], 'size_maximum': '0x100000', 'address': '0x60000000'}]
        + ([DIAG_SLOT] if diag else [])
        # last, so no data-table position above moves: the boot ROM image (core_top_ds BOOT_SRAM), shipped in
        # Assets/nds/GuardianSoul.NintendoDS/ (the core's own folder, so Assets/nds/common stays the user's; parameters bit 1 asks for that folder)
        + [{'name': 'Boot ROM', 'id': 12, 'required': True, 'parameters': '0x0A', 'filename': 'nds_boot.bin',
            'size_exact': 16384, 'address': '0x10300000'},
           ] + ([
           # the GBA slot's files (GBA Slot: ROM File). The ROM is picked in the menu (bit 0) from Assets/gba (bits 25:24:
           # the second platform), kept (bit 9), and the core starts over with it (bit 7). Its save has no name here: the
           # core opens the GBA cores' own file, the ROM's path under Saves with .sav (sw/scpu/cache.c gba_open), and
           # writes it when the game has (nds_apf_host GBA_FILE)
           {'name': 'GBA ROM', 'id': 13, 'required': False, 'parameters': '0x1000289', 'extensions': ['gba'],
            'size_maximum': '0x2000000', 'address': '0x76000000'},
           {'name': 'GBA Save', 'id': 14, 'required': False, 'parameters': '0x1000000', 'deferload': True,
            'extensions': ['sav'], 'size_maximum': '0x100000', 'address': '0x74000000'}] if GBA else [])}})
    # nds_video: one screen, square pixels, the Pocket's own 10:9
    write('video.json', {'video': {'magic': 'APF_VER_1', 'scaler_modes': [
        {'width': 256, 'height': 230, 'aspect_w': 256, 'aspect_h': 230, 'rotation': 0, 'mirror': 0}],
        # the Pocket's own display modes, applied by the scaler, no FPGA logic
        'display_modes': [{'id': i} for i in ('0x40', '0x30', '0x20', '0x41', '0x42', '0x10')]}})
    write('input.json', {'input': {'magic': 'APF_VER_1', 'controllers': [
        {'type': 'default', 'mappings': [
            {'id': 0, 'name': 'A', 'key': 'pad_btn_a'},
            {'id': 1, 'name': 'B', 'key': 'pad_btn_b'},
            {'id': 2, 'name': 'X', 'key': 'pad_btn_x'},
            {'id': 3, 'name': 'Y', 'key': 'pad_btn_y'},
            {'id': 4, 'name': 'L', 'key': 'pad_trig_l'},
            {'id': 5, 'name': 'R', 'key': 'pad_trig_r'},
            {'id': 6, 'name': 'Select', 'key': 'pad_btn_select'},
            {'id': 7, 'name': 'Start', 'key': 'pad_btn_start'}]}]}})
    # Core Settings: tools/ds/settings.py, the same table the RTL header comes from
    sys.path.insert(0, str(ROOT / 'tools/ds'))
    from settings import interact_variables
    write('interact.json', {'interact': {'magic': 'APF_VER_1', 'variables': [v for v in interact_variables() if GBA or v.get('name') != 'GBA Slot'],
                                         'messages': []}})
    write('variants.json', {'variants': {'magic': 'APF_VER_1', 'variant_list': []}})
    write('audio.json', {'audio': {'magic': 'APF_VER_1'}})
    (core / 'info.txt').write_text(ABOUT.format(author='GuardianSoul', repo='https://github.com/breezybeedrill83/openfpga-NintendoDS')
        + ('\nNDSDiag: on quit, the diagnostics log goes to Saves/nds/common/<game>.ndg.\n' if diag else ''))
    notices = core / 'licenses'
    notices.mkdir()
    for name in ('MIRLO64-LICENSE.txt', 'MIRLO64-NOTICE.txt'):
        shutil.copyfile(ROOT / 'rtl/apf' / name, notices / name)
    shutil.copyfile(ROOT / 'rtl/serv/LICENSE', notices / 'SERV-LICENSE.txt')
    shutil.copyfile(ROOT / 'LICENSE', notices / 'LICENSE.txt')
    (notices / 'NOTICE.txt').write_text(NOTICE)
    platforms = sd / 'Platforms'
    platforms.mkdir()
    (platforms / f'{PLATFORM}.json').write_text(json.dumps({'platform': {
        'category': 'Handheld', 'name': 'Nintendo DS', 'year': 2004, 'manufacturer': 'Nintendo'}}, indent=2) + '\n')
    (platforms / '_images').mkdir()
    (platforms / '_images' / f'{PLATFORM}.bin').write_bytes(
        art('ds-banner.png', (521, 165)))
    zpath = out / ('NDSDiag.zip' if diag else 'NDS.zip')
    with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED) as z:
        for p in sorted(sd.rglob('*')):
            if p.is_file():
                z.write(p, p.relative_to(sd))
        z.write(ROOT / 'README.md', 'README.md')
    digest = lambda b: hashlib.sha256(b).hexdigest()
    (out / 'package.txt').write_text(f'rbf sha256 {digest(original)}\nrbf_r sha256 {digest(reversed_rbf)}\n'
                                     f'zip sha256 {digest(zpath.read_bytes())}\n')
    print(zpath)


if __name__ == '__main__':
    main()
