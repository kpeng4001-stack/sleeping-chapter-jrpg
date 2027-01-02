#!/usr/bin/env python3
"""Sync data/asset_manifest.json with assets/ without overwriting existing tier/protected metadata."""

import json
import pathlib

if __package__:
    from .image_size import image_size
else:
    from image_size import image_size

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ROOT / "data" / "asset_manifest.json"


def _infer_category(rel: str) -> str:
    if rel.startswith("assets/sprites/portraits/"):
        return "portrait"
    if rel.startswith("assets/sprites/characters/") or "/characters/" in rel:
        return "character"
    if rel.startswith("assets/sprites/props/") or "/props/" in rel:
        return "prop"
    if rel.startswith("assets/sprites/decor/"):
        return "decor"
    if rel.startswith("assets/sprites/ui/"):
        return "ui"
    if rel.startswith("assets/sprites/enemies/"):
        return "enemy"
    if rel.startswith("assets/sprites/gaits/"):
        return "gait"
    if rel.startswith("assets/sprites/windbell/battle/"):
        return "windbell_battle"
    if rel.startswith(("assets/sprites/frost_mirror/", "assets/sprites/coral_port/",
                       "assets/sprites/emerald_forest/", "assets/sprites/white_sand/",
                       "assets/sprites/star_island/")):
        return "background"
    if rel.startswith("assets/sprites/effects/"):
        return "effect"
    if rel.startswith("assets/tilesets/") or "/tilesets/" in rel:
        return "tileset"
    if rel.startswith("assets/maps/"):
        return "map_backdrop"
    if rel.startswith("assets/audio/sfx/"):
        return "sfx"
    if rel.startswith("assets/audio/bgm/"):
        return "bgm"
    if rel.startswith("assets/audio/ambience/"):
        return "ambience"
    return "other"


def _infer_region(rel: str) -> str:
    for region in ("frost_mirror", "red_canyon", "coral_port", "emerald_forest", "white_sand", "star_island"):
        if region in rel:
            return region
    if "greenfield" in rel or "windmill" in rel or "pickle" in rel or "cat_dough" in rel:
        return "greenfield"
    if rel.startswith("assets/sprites/ui/") or rel.startswith("assets/audio/sfx/"):
        return "common"
    return "greenfield"


def sync_manifest() -> dict:
    existing_by_path: dict[str, tuple[str, dict]] = {}
    if MANIFEST_PATH.exists():
        raw = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        for k, v in raw.get("assets", {}).items():
            existing_by_path[str(v.get("path", ""))] = (k, v)

    assets: dict[str, dict] = {}
    for p in sorted(ASSETS_DIR.rglob("*")):
        if not p.is_file() or p.suffix.lower() not in (".png", ".svg", ".wav", ".ogg"):
            continue
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        cat = _infer_category(rel)
        key = f"{cat}_{p.stem}"
        manifest_cat = "enemy" if cat == "gait" else ("battle" if cat == "windbell_battle" else cat)
        prev = existing_by_path.get(rel)
        if prev:
            key = prev[0]
            entry = dict(prev[1])
        else:
            entry = {
                "path": rel,
                "category": manifest_cat,
                "region": _infer_region(rel),
                "tier": "procedural",
                "protected": False,
            }
        if p.suffix.lower() in (".png", ".svg"):
            size = image_size(p)
            if size is None:
                raise ValueError(f"Invalid image dimensions: {rel}")
            entry["expected_size"] = list(size)
        if key in assets:
            raise ValueError(f"Asset key collision for {key}: {assets[key]['path']} and {rel}")
        assets[key] = entry

    doc = {
        "schema_version": 1,
        "assets": dict(sorted(assets.items())),
    }
    MANIFEST_PATH.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return doc


if __name__ == "__main__":
    result = sync_manifest()
    print(f"Synced data/asset_manifest.json ({len(result['assets'])} assets)")
