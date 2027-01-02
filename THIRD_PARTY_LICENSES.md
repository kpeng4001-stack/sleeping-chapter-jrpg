# Third-Party Open-Source & Free Asset Credits & Licenses

## 1. Cainos — Pixel Art Top Down - Basic (`assets/third_party/cainos/`)
- **Source**: https://cainos.itch.io/pixel-art-top-down-basic (v1.2.3)
- **Author**: Cainos
- **License**: Free for both free and commercial projects; modification allowed; credit appreciated; **no raw redistribution or reselling** (if publishing this repository publicly in the future, exclude `assets/third_party/cainos/` from public source redistribution).
- **Included Assets**: ancient stone altar, rune monolith, lanterns, pillars, benches, crates, barrels, signposts, and boulders.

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

## 3. System fonts

[The UI theme](assets/themes/jrpg_theme.tres) requests locally installed fonts by family name. The game does not bundle any font binaries.

- **Noto Serif CJK SC (思源宋体)**: SIL Open Font License 1.1 (OFL-1.1).

## 4. Windbell Road crops and flowers

The three grain patches in `assets/sprites/windbell/road/` use two sheets from [LPC Revised](https://github.com/ElizaWy/LPC) under [OGA-BY 3.0](https://opengameart.org/content/oga-by-30-faq). The original sheets are stored under `docs/windbell/lpc/` in the external art library described in [the art guide](docs/art_bible.md). The patches crop, resize, mirror and rearrange the source sprites.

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

### Additional effects for the bridge and Red Canyon

Kenney released [Impact Sounds](https://kenney.nl/assets/impact-sounds) and [RPG Audio](https://kenney.nl/assets/rpg-audio) under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The files came from the [Open Game SFX Index mirror](https://github.com/Mcamento8/open-game-sfx-index/blob/main/ATTRIBUTION.md). The source Ogg files were checked against its [SHA-256 index](https://github.com/Mcamento8/open-game-sfx-index/blob/main/index.json). The game uses trimmed, pitch-adjusted, layered or sequenced mono 22.05 kHz PCM edits.

| Cue | Source files from Impact Sounds unless specified |
| --- | --- |
| `knock` | `impactPlank_medium_000.ogg`, `impactPlank_medium_001.ogg`, `impactPlank_medium_002.ogg` |
| `lift` | `impactMining_000.ogg`, `impactPlate_heavy_000.ogg`, RPG Audio `metalPot3.ogg` |
| `latch`, `rail` | `impactPlate_heavy_000.ogg`, `impactPlate_light_000.ogg` |
| `lunchbox` | RPG Audio `metalPot1.ogg` |
| `bell_peck` | `impactBell_heavy_002.ogg` |
| `vent` | `impactPlate_light_000.ogg` with a steam release generated with Sound |

The CC0 statement applies only to Kenney's samples. See the [audio guide](docs/audio.md#原创循环与拟音) for the original score, furnace loop and pot-lid signals.

### Town ambience

- `hearth` uses [Fire Crackle.wav](https://commons.wikimedia.org/wiki/File:Fire_Crackle.wav) by Dma62, released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The edit cuts a 16-second loop, filters wind rumble, softens sharp peaks and crossfades the seam.
- `crickets` combines a filtered excerpt of the CC0 `wind` recording credited above to Luke.RUSTLTD with insects generated with Sound. The CC0 dedication applies to the wind recording. The night theme `lamplight` is original music generated with Sound.

The title theme `overture.ogg` is an original Sound composition generated for this project and edited into a 65.6-second loop.

### Adaptive score and regional ambience

The ten regional alternates, six percussion stems and two ambience loops (`mill` and `pipes`) were generated for this project with Sound. The [audio guide](docs/audio.md#地区轮播与编曲) lists the keys, arrangements and edits. These recordings are separate from the CC0 collections above.

The [regional battle themes](docs/audio.md#地区战斗与首领) for the meadow, windmill ridge, cellar and foundry, the star hare theme and four boss percussion stems were generated with Sound and edited into metered loops. The road and windmill guardian retain the HydroGene tracks listed above. The colossus retains its original project theme.

The Chapters 2–6 orchestral regional tracks, battle themes, adaptive stems and five regional ambience loops (`frost_*`, `coral_*`, `forest_*`, `sand_*`, `star_*`, `august_*`, `final_*`, `snow_wind`, `harbor_waves`, `forest_breeze`, `desert_wind`, `star_aether`) are original compositions rendered offline via FluidSynth with the `TimGM6mb.sf2` General MIDI SoundFont (GPL-2.0-or-later / Tim Brechbill) into metered 44.1 kHz stereo Ogg Vorbis loops.

## Opening artwork

The star island title illustration (`star_isle.png`) and the overture paintings (`sol_palace.png`, `ice_fleet.png`, `star_chamber.png`, `moving_south.png`, `windbell_night.png`) were generated for this game with OpenAI image generation. The title lettering, light particles and menu are rendered by the game.

## Greenfield interface art

The journal landscape `greenfield_atlas.png`, regional parchment charts (`chart_frost.png`, `chart_coral.png`, `chart_forest.png`, `chart_sand.png`, `chart_star.png`), combat fields (`greenfield_field.png`, `greenfield_meadow.png`, `greenfield_ruin.png`), journal covers and pages (`bindery_leather.png` and `bindery_paper.png`), and icon sheets (`bindery_medals.png`, `bindery_gear.png`, `bindery_kit.png`, `bindery_feast.png`, `bindery_supplies.png`, `bindery_rewards.png`, `bindery_encounters.png`, `bindery_mastery.png`, `chapter_gear.png`, `arsenal_weapons.png`, `hero_ex_medals.png`) were generated for this project with AI image generation. The `atlas_*.svg` decorations were authored for the project. No third-party UI artwork or code was imported from the gameplay references.
