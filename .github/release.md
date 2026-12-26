**Untested on a real Pocket.** Back up your saves before trying it.

BreezyDS is a fork of [GuardianSoul's Nintendo DS core 0.6.0](https://github.com/GuardianSoul/openfpga-NintendoDS/releases/tag/v0.6.0) for the DS Pokémon games. It is not an official GuardianSoul release.

- One screen, with the battle buttons from the touch screen under the picture: Diamond, Pearl, Platinum, HeartGold, SoulSilver, Black and White. The core picks the layout from the game's code.
- **New: a small cartridge at the bottom left** while the DS's GBA slot has a game, in the game's colour (Ruby, Sapphire, Emerald, FireRed, LeafGreen; grey for others). No cartridge there: the slot is empty.
- **New:** the GBA ROM is found by reading it, not by its file name.
- **New: Core Settings > Reset Core.** Pick a GBA ROM or insert a cartridge, then use this; no need to quit. Save in the game first: it restarts the DS.
- **Black 2 and White 2 have no one-screen battles yet.** Their battle buttons are not recognised; SELECT + L or R shows the touch screen.
- The X menu of Black, White, Black 2 and White 2 does not switch the screen by itself yet: SELECT + L or R.
- Black, White, Black 2 and White 2 do not use the GBA slot.
- From 0.6.0: the GBA slot, save states, sleep and cheats.
- Left out to make room: fog, outlines, shadows, toon shading, the other screen modes and Touch: Mark Points.

**Install:** unzip onto the root of the SD card and merge the folders. It replaces an earlier BreezyDS. You need your own `bios7.bin`, `bios9.bin` and `firmware.bin` in `Assets/nds/common`; none are included.

Source: the tag of this release. License: GPL-3.0-or-later.
