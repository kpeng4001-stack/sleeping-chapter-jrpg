"""Build the meadow NPCs with the prologue's shared SpriteFrames writer."""
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "art"))
from windbell import frames


def build():
    folder = ROOT / "assets/sprites/chimes"
    frames.ASSETS = folder
    path = ROOT / "data/asset_manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))

    def record(image, category, size):
        key = "chimes_" + category + "_" + image.stem
        manifest["assets"][key] = {
            "path": image.relative_to(ROOT).as_posix(), "category": category,
            "region": "greenfield", "tier": "ai_processed", "expected_size": size, "protected": True
        }

    people = ("lina", "tov", "mira", "finn")
    for name in people:
        directions = ("down", "left", "up", "right")
        frames.make_frames(name, 64, 1, [("idle_" + d, [i], 1, True) for i, d in enumerate(directions)])
        record(folder / (name + ".png"), "character", [64, 256])
        record(folder.parent / "portraits" / (name + ".png"), "portrait", [360, 360])
    for image in sorted(folder.glob("*.png")):
        if image.stem not in people:
            record(image, "enemy", [240, 240])
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    build()
