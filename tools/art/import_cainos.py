"""Import Cainos Pixel Art Top Down - Basic (32x32) props."""

from __future__ import annotations

from argparse import ArgumentParser
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT_PROPS = ROOT / "assets" / "third_party" / "cainos" / "props"


def build_props(source: Path) -> None:
    OUT_PROPS.mkdir(parents=True, exist_ok=True)
    props = Image.open(source).convert("RGBA")

    def save_p(name: str, im: Image.Image) -> None:
        out = OUT_PROPS / f"{name}.png"
        im.save(out, "PNG", optimize=True)
        print(f"  cainos prop {out.relative_to(ROOT)} ({im.size[0]}x{im.size[1]})")

    save_p("cainos_altar", props.crop((348, 262, 456, 354)))
    save_p("cainos_bench", props.crop((288, 14, 352, 66)))
    save_p("cainos_pillar", props.crop((350, 164, 384, 246)))
    save_p("cainos_pillar_ruin", props.crop((414, 182, 448, 246)))
    save_p("cainos_lantern", props.crop((448, 106, 480, 164)))
    save_p("cainos_signpost", props.crop((96, 152, 130, 204)))
    save_p("cainos_barrel", props.crop((158, 152, 194, 200)))
    save_p("cainos_crate", props.crop((158, 8, 194, 72)))
    save_p("cainos_boulder", props.crop((0, 410, 66, 468)))

    # Glowing Cyan Rune Monolith (Sol Empire Ancient Waystone!)
    mono = props.crop((220, 4, 256, 86)).copy()
    runes = props.crop((256, 4, 292, 86))
    mono.alpha_composite(runes, (-2, 0))
    save_p("cainos_monolith_rune", mono)


def main() -> None:
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Cainos Texture directory")
    source = parser.parse_args().source.expanduser() / "Extra/TX Props with Shadow.png"
    if not source.is_file():
        parser.error(f"Missing source file: {source}")
    build_props(source)


if __name__ == "__main__":
    main()
