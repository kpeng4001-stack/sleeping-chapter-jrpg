"""Write Godot atlas resources from the staged Windbell sheets without touching third-party assets."""
from pathlib import Path
import json
import struct

ROOT = Path(__file__).resolve().parents[3]
ASSETS = ROOT / "assets/sprites/windbell"
HEROES = ("raine", "hilda")
NPCS = ("uncle_ba", "roland", "mayor_barton", "postman_joe")


def make_frames(name, size, columns, tracks):
    texture = (ASSETS / name).with_suffix(".png")
    path = texture.relative_to(ROOT).as_posix()
    parts = []
    animations = []
    used = {}
    for animation, frames, fps, loop in tracks:
        seq = []
        for frame in frames:
            if frame not in used:
                key = f"Frame_{frame}"
                used[frame] = key
                x, y = (frame % columns) * size, (frame // columns) * size
                parts.append(f'[sub_resource type="AtlasTexture" id="{key}"]\natlas = ExtResource("1_sheet")\nregion = Rect2({x}, {y}, {size}, {size})\nfilter_clip = true')
            seq.append('{"duration": 1.0, "texture": SubResource("' + used[frame] + '")}')
        animations.append('{"frames": [' + ", ".join(seq) + '], "loop": ' + str(loop).lower() + ', "name": &"' + animation + '", "speed": ' + str(float(fps)) + '}')
    header = f'[gd_resource type="SpriteFrames" load_steps={len(parts)+2} format=3]\n\n[ext_resource type="Texture2D" path="res://{path}" id="1_sheet"]'
    texture.with_suffix(".tres").write_text("\n\n".join([header, *parts, "[resource]\nanimations = [" + ",\n".join(animations) + "]\n"]),encoding="utf8")


def build():
    for hero in HEROES + NPCS:
        tracks = []
        columns = 6 if hero in HEROES else 1
        for row, direction in enumerate(("down", "left", "up", "right")):
            start = row * columns
            tracks.append(("idle_" + direction, [start], 1, True))
            if hero in HEROES:
                steps = [start + n for n in (0, 2, 1, 1, 5, 4, 3, 3)]
                tracks.append(("walk_" + direction, steps, 12, True))
                tracks.append(("run_" + direction, [start + n for n in (2, 1, 1, 2, 4, 3, 3, 4)], 18, True))
        make_frames("field/" + hero, 64, columns, tracks)
    for hero in HEROES:
        make_frames("battle/" + hero, 192, 4, [
            ("idle_left", [0], 1, True), ("attack", [1, 2, 3 if hero == "raine" else 2, 0], 9, False),
            ("skill", [1, 2, 3, 3, 0], 10, False), ("guard", [4], 1, True),
            ("hurt", [5, 0], 6, False), ("support", [6, 0], 3, False), ("victory", [7], 1, True)
        ])
    manifest = ROOT / "data/asset_manifest.json"
    contents = json.loads(manifest.read_text())
    for image in sorted(ASSETS.rglob("*.png")):
        section = image.parent.name
        key = "windbell_" + section + "_" + image.stem
        size = struct.unpack(">II", image.read_bytes()[16:24])
        contents["assets"][key] = {"path": image.relative_to(ROOT).as_posix(),
            "category": {"field": "character", "battle": "battle", "road": "prop", "faces": "portrait"}[section],
            "region": "greenfield", "tier": "final" if image.stem.startswith("grain_") else "ai_processed",
            "expected_size": list(size), "protected": True}
    manifest.write_text(json.dumps(contents, indent=2, ensure_ascii=False)+"\n",encoding="utf8")


if __name__ == "__main__":
    build()
