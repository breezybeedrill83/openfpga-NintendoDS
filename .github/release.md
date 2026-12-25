**Untested on a real Pocket.** Back up your saves before trying it.

BreezyDS is a fork of [GuardianSoul's Nintendo DS core 0.6.0](https://github.com/GuardianSoul/openfpga-NintendoDS/releases/tag/v0.6.0) for the DS Pokémon games. It is not an official GuardianSoul release.

- One screen, with the battle buttons from the touch screen under the picture: Diamond, Pearl, Platinum, HeartGold, SoulSilver, Black and White. The core picks the layout from the game's code.
- Black 2 and White 2 use Black and White's layout, which was not made for them.
- From 0.6.0: the GBA slot, save states, sleep and cheats.
- Left out to make room: fog, outlines, shadows, toon shading, the other screen modes and Touch: Mark Points.

**Install:** unzip onto the root of the SD card and merge the folders. It replaces an earlier BreezyDS. You need your own `bios7.bin`, `bios9.bin` and `firmware.bin` in `Assets/nds/common`; none are included.

Source: the tag of this release. License: GPL-3.0-or-later.
