"""The Pocket's About page for the core (info.txt): one text for test cards (package.py) and releases
(package_release.py). One line per paragraph, ASCII: the Pocket wraps it itself."""

ABOUT = """BreezyDS2: the Nintendo DS core for Analogue Pocket by {author}, changed for Pokemon Black, White, Black 2 and White 2: one screen, with the touch buttons under the picture, and the room of the GBA slot spent on speed.

You need your own DS BIOS and firmware (bios9.bin, bios7.bin and firmware.bin) and your own .nds games, all in Assets/nds/common. Games start directly, without the DS menu.

Saves go to Saves/nds/common about a second after the game saves, and again when you quit through the Pocket menu.

SELECT + L or R shows the other screen.

SELECT + A, B, X or Y turns touch mode on or off. In touch mode the D-Pad moves the cursor and A touches. The other buttons can touch too, or draw a circle, a swipe or a rub: see Touch in Core Settings.

Setup, controls and source: {repo}. The core is GPL-3.0-or-later; see the licenses folder.
"""
assert ABOUT.isascii()
