"""Index offline production inputs without distributing the original artwork."""

import argparse
import hashlib
import json
import os
from pathlib import Path

if __package__:
    from .image_size import image_size
else:
    from image_size import image_size

ART = Path(__file__).resolve().parent
INDEX = ART / "sources.json"
EXTRAS = ("docs/windbell/family.png", "docs/windbell/cast.png", "docs/market/proof/ridge/cellar.png")


def library():
    return Path(os.environ.get("WIND_ART_ROOT") or Path.home() / ".local/share/wind-caravan-art")


def records():
    return json.loads(INDEX.read_text(encoding="utf8"))


def inputs(folder):
    paths = {p for region in ("market/source", "windbell/source", "windbell/lpc")
             for p in (folder / "docs" / region).rglob("*") if p.is_file()}
    return sorted(paths | {folder / p for p in EXTRAS})


def verify(folder, catalog):
    if any(Path(key).is_absolute() or ".." in Path(key).parts for key in catalog):
        raise ValueError("Invalid production input path")
    expected = {folder / key for key in catalog}
    if expected != set(inputs(folder)):
        raise ValueError("Production input list has changed")
    for name, entry in catalog.items():
        path = folder / name
        if hashlib.sha256(path.read_bytes()).hexdigest() != entry["sha256"] or list(image_size(path)) != entry["size"]:
            raise ValueError(f"Changed production input: {name}")


def cuts(spec):
    for row, edges in enumerate(spec["cols"]):
        top, bottom = spec["rows"][row:row + 2]
        if row:
            yield (0, top, edges[-1], 0)
        for left in edges[1:-1]:
            yield (left, top, 0, bottom - top)


def measure(path, spec):
    from PIL import Image

    result = {}
    with Image.open(path) as sheet:
        alpha = sheet.getbands().index("A")
        pixels = sheet.load()
        for x, y, width, height in cuts(spec):
            points = ((x + i, y - d) if width else (x - d, y + i)
                      for d in (0, 1) for i in range(width + height))
            peak = max(pixels[point][alpha] for point in points)
            if peak / 255 >= 0.28:
                raise ValueError(f"Cut crosses a sprite in {path.name} at {x}, {y}")
            result[f"{x},{y},{width},{height}"] = peak
    return result


def build(folder):
    layouts = {region: json.loads((ART / region / "layout.json").read_text(encoding="utf8"))
               for region in ("market", "windbell")}
    result = {}
    for path in inputs(folder):
        key = path.relative_to(folder)
        size = image_size(path)
        if not size:
            raise ValueError(f"Expected a readable master image: {key}")
        entry = {"size": size, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        spec = layouts[key.parts[1]].get(path.stem, {})
        if path.parent.name == "source" and "rows" in spec and "cols" in spec:
            entry["cuts"] = measure(path, spec)
        result[key.as_posix()] = entry
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Measure the source library again after an art change")
    args = parser.parse_args()
    if args.write:
        content = build(library())
        if missing := records().keys() - content.keys():
            raise ValueError(f"Missing production inputs: {sorted(missing)}")
        INDEX.write_text(json.dumps(content, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    verify(library(), records())
    print(f"Verified {len(records())} production inputs")
