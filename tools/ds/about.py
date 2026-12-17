"""The Pocket's About page for the core (info.txt): one text for test cards (package.py) and releases
(package_release.py). One line per paragraph, ASCII: the Pocket wraps it itself."""

ABOUT = """BreezyDSgen4: the Nintendo DS core for Analogue Pocket by {author}, changed for Pokemon Diamond, Pearl, Platinum, HeartGold and SoulSilver: one screen, with the touch buttons under the picture, and a GBA slot.

You need your own DS BIOS and firmware (bios9.bin, bios7.bin and firmware.bin) and your own .nds games, all in Assets/nds/common. Games start directly, without the DS menu.

Saves go to Saves/nds/common about a second after the game saves, and again when you quit through the Pocket menu.

SELECT + L or R shows the other screen.

GBA Slot in Core Settings: a cartridge in the Pocket, or ROM File. For ROM File pick the GBA game under GBA ROM: the core uses the save the GBA cores keep in Saves/gba/common, and writes it back about a second after a DS game has changed it. Keep a copy of a save you care about.

SELECT + A, B, X or Y turns touch mode on or off. In touch mode the D-Pad moves the cursor and A touches. The other buttons can touch too, or draw a circle, a swipe or a rub: see Touch in Core Settings.

Setup, controls and source: {repo}. The core is GPL-3.0-or-later; see the licenses folder.
"""
assert ABOUT.isascii()
