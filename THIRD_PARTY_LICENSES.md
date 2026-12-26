# Third-Party Open-Source & Free Asset Credits & Licenses

## 1. Cainos — Pixel Art Top Down - Basic (`assets/third_party/cainos/`)
- **Source**: https://cainos.itch.io/pixel-art-top-down-basic (v1.2.3)
- **Author**: Cainos
- **License**: Free for both free and commercial projects; modification allowed; credit appreciated; **no raw redistribution or reselling** (if publishing this repository publicly in the future, exclude `assets/third_party/cainos/` and the two Cainos door references in `docs/market/source/reference/` from public source redistribution).
- **Included Assets**: 32×32 sunlit meadow grass, cracked mossy cobble roads, weathered stone plaza tiles, 2.5D beveled stone terrace walls & mossy stone stairs, painterly trees & shrubs with feathered cast shadows, ancient stone altar, rune monolith, lanterns, pillars, benches, crates, barrels, signposts, and boulders. The [archived reference images](docs/market/source/reference/) `town_cottage_raine.png` and `town_inn_windbell.png` combine LPC buildings with Cainos doors.

## 2. LPC Revised Collection (`assets/third_party/lpc/`)
- **Source**: https://github.com/ElizaWy/LPC (Liberated Pixel Cup Revised)
- **License**: **OGA-BY 3.0** / **CC-BY 3.0** (Free for personal and commercial use with attribution)
- **Contributing Artists**:
  - Eliza Wyatt (DeathsDarling)
  - Lanea Zimmerman (Sharm)
  - Stephen Challener (Redshrike)
  - Johannes Sjölund (Wulax)
  - BlueCarrot16
  - BenCreating
  - Durrani
  - YuriNikolai
- **Included Assets**:
  - `assets/third_party/lpc/tilesets/`: 32×32 Spring terrain, organic grass-dirt/water shore transitions, 2.5D earthen cliffs, plaza limestone, hardwood flooring, fences, and interior walls.
  - [Reference images](docs/market/source/reference/) include `lpc_desk.png`, `lpc_bookshelf.png` and the two building composites listed above. These images are kept for art production only.

## 3. System fonts

[The UI theme](assets/themes/jrpg_theme.tres) requests locally installed fonts by family name. No font binaries are currently bundled in `assets/fonts/`.

- **Noto Serif CJK SC (思源宋体)**: SIL Open Font License 1.1 (OFL-1.1).

## 4. Windbell Road crops and flowers

The three grain patches in `assets/sprites/windbell/road/` use two sheets from [LPC Revised](https://github.com/ElizaWy/LPC) under [OGA-BY 3.0](https://opengameart.org/content/oga-by-30-faq). The original sheets are in `docs/windbell/lpc/`. The patches crop, resize, mirror and rearrange the source sprites.

- [Grains, Grasses](https://opengameart.org/content/lpc-food) by BlueCarrot16 and Eliza Wyatt (DeathsDarling).
- [Wildflowers](https://opengameart.org/content/liberated-pixel-cup-lpc-base-assets-sprites-map-tiles) and [winter stems](https://opengameart.org/content/lpc-winter-tiles) by Lanea Zimmerman (Sharm), Demetrius and Eliza Wyatt (DeathsDarling).

Retain the credits above when distributing the patches. The [upstream credits](docs/windbell/licenses/) include the authors' original source notes.

## 5. Prologue audio

The following four collections are dedicated to the public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The keys below resolve through [data/audio.json](data/audio.json). The CC0 designation applies to the listed third-party recordings only.

- [HydroGene · High Quality 16-bit RPG Music](https://hydrogene.itch.io/high-quality-16-bit-music) supplied the six unmodified Ogg Vorbis tracks. Battle music uses the loop files.
- [untamedpixels · 800 Free Game Sound Effects](https://untamedpixels.itch.io/gamesoundeffects) supplied the field recordings and most action sounds. Source suffixes and creator links follow the archive’s `LICENSES.txt`.
- [Cole Foster · Voxel Worlds Sound Kit](https://colefoster.itch.io/voxel-worlds-sound-kit) supplied the creature and slot cues.
- [lentikula · Druid Spell Impacts](https://lentikula.itch.io/druid-spell-impacts) supplied the gust.

Short effects were trimmed, faded, level adjusted and converted to mono 22.05 kHz 16-bit PCM. The three ambience clips were cut, crossfaded and encoded as Ogg Vorbis. See the [audio guide](docs/audio.md) for the separate project-generated effects.

| Key | Original recording | Source |
| --- | --- | --- |
| `battle` | `ogg/01. Battle Theme I (loop).ogg` | HydroGene |
| `guardian` | `ogg/09. Battle Theme II (loop).ogg` | HydroGene |
| `road` | `ogg/05. Long Journey.ogg` | HydroGene |
| `ruin` | `ogg/13. Magic Temple.ogg` | HydroGene |
| `seal` | `ogg/28. Holy Sanctuary.ogg` | HydroGene |
| `town` | `ogg/04. Peaceful Village.ogg` | HydroGene |
| `birds` | `15_nature_weather/birds_48kHz_16bit_30.69s_02_s39.wav` | [isaiah658](https://opengameart.org/content/ambient-bird-sounds) |
| `bow` | `05_combat_ranged/bow_48kHz_16bit_0.4s_01_s37.wav` | [artisticdude (Submitted by Ogrebane )](https://opengameart.org/content/battle-sound-effects) |
| `bridge` | `10_impacts_materials/stone_48kHz_16bit_0.5s_01_s44.wav` | [qubodup](https://opengameart.org/content/impact) |
| `coin` | `12_items_inventory/coin_48kHz_16bit_0.4s_01_s56.wav` | [rubberduck](https://opengameart.org/content/80-cc0-rpg-sfx) |
| `door` | `11_doors_locks/door_open_48kHz_16bit_0.6s_02_s41.wav` | [qubodup](https://opengameart.org/content/door-open-door-close-set) |
| `equip` | `03_movement_cloth_gear/armor_48kHz_16bit_0.45s_01_s35.wav` | [artisticdude](https://opengameart.org/content/rpg-sound-pack) |
| `flame` | `07_magic_spells/spell_fire_48kHz_16bit_0.58s_07_s56.wav` | [rubberduck](https://opengameart.org/content/80-cc0-rpg-sfx) |
| `golem` | `voxel-worlds-sound-kit/wav/creatures/stone/stone_strike.wav` | Cole Foster |
| `guard` | `10_impacts_materials/impact_metal_light_48kHz_16bit_0.24s_03_s12.wav` | [Kenney](https://kenney.nl/assets/impact-sounds) |
| `gust` | `Wind Spell Impacts/Wind Spell Impact 1.wav` | lentikula |
| `heal` | `07_magic_spells/cure_48kHz_16bit_0.61s_01_s29.wav` | [Pixel-boy (Sparklin Labs)](https://opengameart.org/content/superpowers-assets-sound-effects) |
| `impact` | `10_impacts_materials/impact_wood_heavy_003_48kHz_16bit_0.31s_01_s12.wav` | [Kenney](https://kenney.nl/assets/impact-sounds) |
| `invalid` | `voxel-worlds-sound-kit/wav/ui/ui_error.wav` | Cole Foster |
| `save` | `voxel-worlds-sound-kit/wav/ui/ui_slot_drop.wav` | Cole Foster |
| `scan` | `07_magic_spells/spell_48kHz_16bit_0.53s_03_s56.wav` | [rubberduck](https://opengameart.org/content/80-cc0-rpg-sfx) |
| `slime` | `voxel-worlds-sound-kit/wav/creatures/ooze/ooze_connect.wav` | Cole Foster |
| `step_grass` | `02_footsteps/grassy_footstep_48kHz_16bit_0.41s_01_s27.wav` | [OwlishMedia](https://opengameart.org/content/sound-effects-pack) |
| `step_grass_b` | `02_footsteps/grassy_footstep_48kHz_16bit_0.5s_02_s27.wav` | [OwlishMedia](https://opengameart.org/content/sound-effects-pack) |
| `step_stone` | `02_footsteps/stone_48kHz_16bit_0.29s_01_s31.wav` | [TinyWorlds](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) |
| `step_stone_b` | `02_footsteps/gravel_48kHz_16bit_0.7s_01_s31.wav` | [TinyWorlds](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) |
| `step_wood` | `02_footsteps/wood02_48kHz_16bit_0.24s_01_s31.wav` | [TinyWorlds](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) |
| `step_wood_b` | `02_footsteps/wood03_48kHz_16bit_0.32s_01_s31.wav` | [TinyWorlds](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) |
| `swing` | `04_combat_melee/swing_48kHz_16bit_0.22s_06_s35.wav` | [artisticdude](https://opengameart.org/content/rpg-sound-pack) |
| `victory` | `01_ui_interface/victory_48kHz_16bit_2.4s_02_s29.wav` | [Pixel-boy (Sparklin Labs)](https://opengameart.org/content/superpowers-assets-sound-effects) |
| `water` | `14_water_mud_slime/loop_water_loop_48kHz_16bit_8.73s_02_s49.wav` | [rubberduck](https://opengameart.org/content/100-cc0-sfx-2) |
| `wind` | `15_nature_weather/wind_48kHz_16bit_60s_01_s20.wav` | [Luke.RUSTLTD](https://opengameart.org/content/wind1) |

## Greenfield interface art

The journal landscape `greenfield_atlas.png`, combat field `greenfield_field.png`, journal covers and pages (`bindery_leather.png` and `bindery_paper.png`), and icon sheets (`bindery_medals.png` and `bindery_gear.png`) were generated for this project with OpenAI image generation. The `atlas_*.svg` decorations were authored for the project. No third-party UI artwork or code was imported from the gameplay references.
