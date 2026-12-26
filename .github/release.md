**Untested on a real Pocket.** Back up your saves before trying it.

BreezyDS is a fork of [GuardianSoul's Nintendo DS core 0.6.0](https://github.com/GuardianSoul/openfpga-NintendoDS/releases/tag/v0.6.0) for the DS Pokémon games. It is not an official GuardianSoul release.

- One screen, with the battle buttons from the touch screen under the picture: Diamond, Pearl, Platinum, HeartGold, SoulSilver, Black, White, Black 2 and White 2. The core picks the layout from the game's code.
- **New: Black 2 and White 2.** FIGHT, BAG, RUN and POKéMON (and the moves) under the battle, and the Bag and the party open by themselves. The X menu, its pages and the PC boxes switch the screen by themselves too. Double battles and YES/NO questions have not been tried: SELECT + L or R shows the touch screen.
- Black and White: the X menu follows the same rule, but it has not been checked with those games.
- A small cartridge at the bottom left while the DS's GBA slot has a game, in the game's colour (Ruby, Sapphire, Emerald, FireRed, LeafGreen; grey for others). **Changed:** the colour comes from the game's code or its title, because 0.2.3 showed wrong colours on a Pocket. Black, White, Black 2 and White 2 never show it: they do not use the GBA slot.
- Core Settings > Reset Core: pick a GBA ROM or insert a cartridge, then use this. Save in the game first: it restarts the DS.
- **Known:** in Platinum, after a battle in tall grass, a white box can cover the character until you leave the grass. The cause is not known yet.
- From 0.6.0: the GBA slot, save states, sleep and cheats.
- Left out to make room: fog, outlines, shadows, toon shading, the other screen modes and Touch: Mark Points.

**Install:** unzip onto the root of the SD card and merge the folders. It replaces an earlier BreezyDS. You need your own `bios7.bin`, `bios9.bin` and `firmware.bin` in `Assets/nds/common`; none are included.

Source: the tag of this release. License: GPL-3.0-or-later.
