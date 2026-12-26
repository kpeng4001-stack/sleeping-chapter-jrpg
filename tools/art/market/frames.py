"""Build town residents and register every market image."""
import json
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/art"))
from windbell import frames


def build():
    sprites = ROOT / "assets/sprites"
    path = ROOT / "data/asset_manifest.json"
    manifest = json.loads(path.read_text(encoding="utf8"))
    layout = json.loads(Path(__file__).with_name("layout.json").read_text())

    def register(key, file, category):
        manifest["assets"][key] = dict(
            path=file.relative_to(ROOT).as_posix(), category=category, region="greenfield",
            tier="final" if file.stem in ("counter", "dining", "steps", "oak_panel", "oak_rail", "oak_post") else "ai_processed",
            protected=True, expected_size=list(struct.unpack(">II", file.read_bytes()[16:24])))

    for npc in layout["height"]:
        frames.make_frames("field/" + npc, 64, 1, [
            ("idle_" + facing, [i], 1, True) for i, facing in enumerate(("down", "left", "up", "right"))])
        register("portrait_" + npc, sprites / "portraits" / (npc + ".png"), "portrait")
        register("windbell_field_" + npc, frames.ASSETS / "field" / (npc + ".png"), "character")
        for mood in ("neutral", "happy"):
            name = npc + "_" + mood
            register("windbell_faces_" + name, frames.ASSETS / "faces" / (name + ".png"), "portrait")
    for file in sorted((sprites / "market").glob("*.png")):
        register("market_" + file.stem, file, "prop")
    path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf8")


if __name__ == "__main__":
    build()
