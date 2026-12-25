"""The Pocket's About page for the core (info.txt): one text for test cards (package.py) and releases
(package_release.py). One line per paragraph, ASCII: the Pocket wraps it itself. Keep it short: a long page lags when
scrolled to its end (2026-12-21, at about 1,550 characters); the details are in the README."""

ABOUT = """BreezyDS: the Nintendo DS core by {author}, changed for the DS Pokemon games: one screen, with the touch buttons under the picture. Diamond, Pearl, Platinum, HeartGold, SoulSilver, Black and White.

Put your own bios9.bin, bios7.bin, firmware.bin and .nds games in Assets/nds/common. Saves are in Saves/nds/common.

SELECT + L or R: show the other screen
SELECT + A, B, X or Y: touch mode (D-Pad moves, A touches)
SELECT + L + R: show what is in the GBA slot

Supports save states and sleep.
Cheats: use the Cheat Manager core
GBA slot: Insert Slot 2 in Core Settings. After Load GBA ROM, press Reset Core

Guide, source and GPL-3.0 license:
{repo}
"""
assert ABOUT.isascii() and len(ABOUT) <= 800
