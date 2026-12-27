"""Write Godot atlas resources from the staged Windbell sheets without touching third-party assets."""
from pathlib import Path
import argparse
import json
import struct

ROOT = Path(__file__).resolve().parents[3]
ASSETS = ROOT / "assets/sprites/windbell"
SHEET_CATEGORIES = {"field": "character", "battle": "battle", "road": "prop", "faces": "portrait"}
HEROES = ("raine", "hilda", "noah", "fina", "amu", "kasim")
RECRUITS = {"mia": "red_canyon", "eve": "frost_mirror", "miye": "common"}
GUESTS = ("roland", "finn", "tov", "mira", "postman_joe", "viola", "saen", "moss")
PETS = {"xiaobai": "common", "xuetuan": "frost_mirror"}
SUPPLEMENTS = {"raine": "raine_chart", "hilda": "hilda_cover"}
NPCS = ("uncle_ba", "roland", "mayor_barton", "postman_joe")


def make_frames(name, size, columns, tracks, techniques=False, supplement=None, source=None):
    texture = (ASSETS / name).with_suffix(".png")
    path = source or texture.relative_to(ROOT).as_posix()
    parts = []
    animations = []
    used = {}
    for animation, frames, fps, loop in tracks:
        seq = []
        for frame in frames:
            if frame not in used:
                key = f"Pose_{frame[1]}" if isinstance(frame, tuple) else f"Frame_{frame}"
                used[frame] = key
                if isinstance(frame, tuple):
                    atlas, cell = frame
                elif techniques and frame >= 8:
                    atlas, cell = "2_cast", frame - 8
                else:
                    atlas, cell = "1_sheet", frame
                x, y = (cell % columns) * size, (cell // columns) * size
                parts.append(f'[sub_resource type="AtlasTexture" id="{key}"]\natlas = ExtResource("{atlas}")\nregion = Rect2({x}, {y}, {size}, {size})\nfilter_clip = true')
            seq.append('{"duration": 1.0, "texture": SubResource("' + used[frame] + '")}')
        animations.append('{"frames": [' + ", ".join(seq) + '], "loop": ' + str(loop).lower() + ', "name": &"' + animation + '", "speed": ' + str(float(fps)) + '}')
    header = f'[gd_resource type="SpriteFrames" load_steps={len(parts)+2+int(techniques)+int(bool(supplement))} format=3]\n\n[ext_resource type="Texture2D" path="res://{path}" id="1_sheet"]'
    if techniques:
        header += '\n[ext_resource type="Texture2D" path="res://assets/sprites/windbell/battle/techniques.png" id="2_cast"]'
    if supplement:
        header += f'\n[ext_resource type="Texture2D" path="res://assets/sprites/windbell/battle/{supplement}.png" id="3_pose"]'
    texture.with_suffix(".tres").write_text("\n\n".join([header, *parts, "[resource]\nanimations = [" + ",\n".join(animations) + "]\n"]),encoding="utf8")


def resident_frames(name):
    tracks = []
    for row, direction in enumerate(("down", "left", "up", "right")):
        start = row * 13
        tracks.append(("idle_" + direction, [start], 1, True))
        tracks.append(("walk_" + direction, range(start + 1, start + 13), 16, True))
    make_frames(name, 80, 13, tracks)


def companion_frames():
    make_frames("battle/xiaobai", 96, 4, [
        ("idle_left", [0], 1, True), ("attack", [1, 2, 3, 4, 6, 2, 0], 10, False),
        ("crescent", [1, 2, 3, 5, 6, 2, 0], 10, False), ("victory", [7], 1, True)
    ])
    make_frames("battle/xuetuan", 96, 4, [
        ("idle_left", [0], 1, True), ("track", [1, 2, 1], 7, False),
        ("attack", [2, 3, 4, 0], 10, False), ("guard", [5], 1, True),
        ("recall", [2, 6], 6, False), ("victory", [7], 1, True)
    ])
    make_frames("battle/party_signals", 48, 4, [
        ("mark_draw", [0, 2, 1], 10, False), ("mark_hold", [1], 1, True),
        ("mark_relay", [2, 3], 10, False), ("mark_cancel", [1, 0], 10, False),
        ("fire_empty", [4], 1, True), ("fire_one", [5], 1, True),
        ("fire_full", [6], 1, True), ("fire_used", [6, 7, 4], 10, False),
        ("cover_set", [8, 9], 8, False), ("cover_hold", [9], 1, True),
        ("cover_hit", [10, 9, 11], 10, False), ("cover_cancel", [9, 8], 10, False)
    ])


def build(heroes_only=False):
    for hero in (HEROES if heroes_only else HEROES + NPCS + tuple(RECRUITS) + tuple(PETS)):
        tracks = []
        if hero in NPCS:
            resident_frames("field/" + hero)
            continue
        columns = 6
        for row, direction in enumerate(("down", "left", "up", "right")):
            start = row * columns
            tracks.append(("idle_" + direction, [start], 1, True))
            steps = [start + n for n in (0, 1, 1, 2, 3, 4, 4, 5)]
            tracks.append(("walk_" + direction, steps, 12, True))
            tracks.append(("run_" + direction, [start + n for n in (2, 1, 1, 2, 5, 4, 4, 5)], 18, True))
        make_frames("field/" + hero, 80, columns, tracks)
    if not heroes_only:
        for hero in GUESTS:
            tracks = []
            for row, direction in enumerate(("down", "left", "up", "right")):
                start = row * 13
                tracks.append(("idle_" + direction, [start], 1, True))
                for gait, fps, order in (("walk_", 12, (1, 3, 3, 5, 7, 9, 9, 11)), ("run_", 18, (2, 4, 4, 6, 8, 10, 10, 12))):
                    tracks.append((gait + direction, [start + n for n in order], fps, True))
            folder = "chimes" if hero in ("finn", "mira", "tov") else "windbell/field"
            suffix = "" if hero in ("viola", "saen", "moss") else "_party"
            make_frames("field/" + hero + suffix, 80, 13, tracks, source=f"assets/sprites/{folder}/{hero}.png")
    cues = json.loads(Path(__file__).with_name("techniques.json").read_text())
    for hero in (HEROES if heroes_only else HEROES + tuple(RECRUITS) + GUESTS):
        actions = []
        for index, (actor, skill, _, sequence) in enumerate(cues):
            if actor != hero:
                continue
            frames = [index + 8 if n == -1 else ("3_pose", n - 8) if n >= 8 else n for n in sequence]
            actions.append((skill, frames, 10, False))
        if hero in SUPPLEMENTS:
            names = ("chart", "wind_shot") if hero == "raine" else ("cover", "griddle")
            for row, name in enumerate(names):
                actions.append((name, [("3_pose", row * 4 + n) for n in range(4)] + [0], 10, False))
        make_frames("battle/" + hero, 192, 4, [
            ("idle_left", [0], 1, True), ("attack", [1, 2, 3 if hero in ("raine", "eve") else 2, 0], 9, False),
            ("skill", [1, 2, 3, 3, 0], 10, False), ("guard", [4], 1, True),
            ("hurt", [5, 0], 6, False), ("support", [6, 0], 3, False), ("victory", [7], 1, True)
        ] + actions, techniques=True, supplement=SUPPLEMENTS.get(hero))
    if heroes_only:
        return
    companion_frames()
    manifest = ROOT / "data/asset_manifest.json"
    contents = json.loads(manifest.read_text())
    characters = json.loads((ROOT / "data/characters.json").read_text())["characters"]
    regions = {key: value["region"] for key, value in characters.items()}
    layout = json.loads(Path(__file__).with_name("layout.json").read_text())
    for page, region in (("ridge", "greenfield"), ("depths", "greenfield"), ("copper", "red_canyon"),
                         ("brook", "greenfield"), ("granary", "greenfield"), ("furnace", "red_canyon")):
        for key in layout["foes"][page]:
            spec = layout["monsters"][key]
            size = spec["size_px"]
            regions[key] = region
            contents["assets"]["enemy_" + key] = {
                "path": f"assets/sprites/{spec['path']}.png", "category": "enemy",
                "region": region, "tier": "ai_processed", "expected_size": [size, size], "protected": True
            }
    regions["steam_colossus"] = "red_canyon"
    regions.update(RECRUITS | PETS | {"party_signals": "common", "hilda_cover": "red_canyon"})
    for hero in HEROES + tuple(RECRUITS) + GUESTS:
        if any(entry["path"] == f"assets/sprites/portraits/{hero}.png" for entry in contents["assets"].values()):
            continue
        contents["assets"].setdefault("portrait_" + hero, {
            "path": f"assets/sprites/portraits/{hero}.png", "category": "portrait",
            "region": regions[hero], "tier": "ai_processed", "expected_size": [360, 360], "protected": True
        })
    for key in ("prop_cat_dough_hd", "portrait_narrator"):
        contents["assets"][key].update(tier="ai_processed", protected=True)
    contents["assets"]["enemy_boss_steam_colossus"] = {
        "path": "assets/sprites/enemies/boss_steam_colossus.png", "category": "enemy",
        "region": regions["steam_colossus"], "tier": "ai_processed", "expected_size": [320, 320], "protected": True
    }
    for key, foe in json.loads((ROOT / "data/enemies.json").read_text())["enemies"].items():
        if "field_walk" in foe:
            path = foe["field_walk"]["sheet"].removeprefix("res://")
            size = struct.unpack(">II", (ROOT / path).read_bytes()[16:24])
            contents["assets"]["gait_" + key] = {
                "path": path, "category": "enemy", "region": regions.get(key, "greenfield"), "tier": "ai_processed",
                "expected_size": list(size), "protected": True
            }
    for image in sorted(ASSETS.glob("*/*.png")):
        section = image.parent.name
        key = "windbell_" + section + "_" + image.stem
        size = struct.unpack(">II", image.read_bytes()[16:24])
        actor = image.stem.rsplit("_", 1)[0] if section == "faces" else image.stem
        region = contents["assets"].get(key, {}).get("region", regions.get(actor, "greenfield"))
        contents["assets"][key] = {"path": image.relative_to(ROOT).as_posix(),
            "category": SHEET_CATEGORIES[section],
            "region": region, "tier": "final" if image.stem.startswith("grain_") else "ai_processed",
            "expected_size": list(size), "protected": True}
    contents["assets"]["windbell_battle_party_signals"].update(category="effect", tier="final")
    manifest.write_text(json.dumps(contents, indent=2, ensure_ascii=False)+"\n",encoding="utf8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--heroes-only", action="store_true", help="Only write hero frames and preserve the manifest")
    build(parser.parse_args().heroes_only)
