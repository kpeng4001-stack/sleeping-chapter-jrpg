#!/usr/bin/env python3
"""Deterministic high-craft pixel-art post-processor for AI-generated portraits and sprites."""

import argparse
from collections import deque
import json
import pathlib
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

try:
    from tools.art.palette import MASTER, hex_rgba
except ImportError:
    from palette import MASTER, hex_rgba

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
MANIFEST_PATH = ROOT / "data" / "asset_manifest.json"


def _parse_size(spec: str) -> tuple[int, int]:
    parts = spec.lower().split("x")
    return (int(parts[0]), int(parts[1]))


def _center_square_crop(im: Image.Image) -> Image.Image:
    w, h = im.size
    side = min(w, h)
    left = (w - side) // 2
    top = (h - side) // 2
    return im.crop((left, top, left + side, top + side))


def _remove_flat_background(im: Image.Image, tolerance: int = 58) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    corners = [px[0, 0][:3], px[w - 1, 0][:3], px[0, h - 1][:3], px[w - 1, h - 1][:3]]
    bg_r = sum(c[0] for c in corners) // 4
    bg_g = sum(c[1] for c in corners) // 4
    bg_b = sum(c[2] for c in corners) // 4

    def is_bg(rgb: tuple[int, int, int]) -> bool:
        dr = abs(rgb[0] - bg_r)
        dg = abs(rgb[1] - bg_g)
        db = abs(rgb[2] - bg_b)
        is_magenta = (bg_r > 200 and bg_b > 200 and bg_g < 80) and (rgb[0] > 165 and rgb[2] > 165 and rgb[1] < 115)
        return (dr + dg + db) <= tolerance * 2 or is_magenta

    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(px[x, y][:3]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg(px[x, y][:3]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg(px[nx, ny][:3]):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    if bg_r > 200 and bg_b > 200 and bg_g < 80:
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if (r > 135 and b > 135 and g < 120) or (r - g > 48 and b - g > 48):
                    px[x, y] = (0, 0, 0, 0)
                elif r - g > 24 and b - g > 24:
                    # Neutralize subtle magenta fringe spill along silhouette edges
                    m = (r + b) // 2
                    nr = min(r, g + 16)
                    nb = min(b, g + 16)
                    px[x, y] = (nr, g, nb, max(0, a - (m - g)))

    return rgba


def _add_pixel_outline(im: Image.Image, color_hex: str) -> Image.Image:
    w, h = im.size
    out = im.copy()
    src = im.load()
    dst = out.load()
    outline = hex_rgba(color_hex, 255)
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        dst[x, y] = outline
                        break
    return out


def _quantize_preserving_alpha(im: Image.Image, colors: int = 96) -> Image.Image:
    rgba = im.convert("RGBA")
    alpha = rgba.getchannel("A")
    rgb = rgba.convert("RGB")
    quant = rgb.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out = quant.convert("RGBA")
    out.putalpha(alpha)
    return out


def _process_portrait(src: Image.Image, logical_size: tuple[int, int], out_size: tuple[int, int], colors: int) -> Image.Image:
    sq = _center_square_crop(src.convert("RGBA"))
    sq = ImageEnhance.Color(sq).enhance(1.04)
    sq = ImageEnhance.Contrast(sq).enhance(1.03)
    res = sq.resize(out_size, Image.Resampling.LANCZOS)
    res = res.filter(ImageFilter.UnsharpMask(radius=0.9, percent=85, threshold=2))
    if colors > 0 and colors < 256:
        res = _quantize_preserving_alpha(res, colors=colors)

    # Whisper-thin modern champagne-gold inner rim (2px at 360x360)
    d = ImageDraw.Draw(res)
    w, h = res.size
    d.rectangle([0, 0, w - 1, h - 1], outline=(18, 21, 32, 255), width=2)
    d.rectangle([2, 2, w - 3, h - 3], outline=(230, 201, 122, 165), width=1)
    return res


def _process_sprite(src: Image.Image, out_size: tuple[int, int], colors: int) -> Image.Image:
    clean = _remove_flat_background(src)
    bbox = clean.getbbox()
    if bbox:
        clean = clean.crop(bbox)
    tw, th = out_size
    pad = max(2, tw // 32)
    max_w, max_h = tw - pad * 2, th - pad * 2
    scale = min(max_w / max(clean.width, 1), max_h / max(clean.height, 1))
    nw = max(1, int(round(clean.width * scale)))
    nh = max(1, int(round(clean.height * scale)))
    resized = clean.resize((nw, nh), Image.Resampling.LANCZOS)
    resized = resized.filter(ImageFilter.UnsharpMask(radius=0.8, percent=80, threshold=2))

    if colors > 0 and colors < 256:
        px = resized.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, 255) if a >= 135 else (0, 0, 0, 0)
        resized = _quantize_preserving_alpha(resized, colors=colors)

    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    ox = (tw - nw) // 2
    oy = th - nh - pad
    canvas.paste(resized, (ox, oy), resized)
    if colors > 0 and colors < 256:
        canvas = _add_pixel_outline(canvas, MASTER["outline"])
    return canvas


def _update_manifest_entry(rel_path: str, size: tuple[int, int], category: str, region: str) -> None:
    if not MANIFEST_PATH.exists():
        return
    data = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    assets = data.setdefault("assets", {})
    found_key = None
    for k, v in assets.items():
        if v.get("path") == rel_path:
            found_key = k
            break
    if found_key is None:
        found_key = f"{category}_{pathlib.Path(rel_path).stem}"
    assets[found_key] = {
        "path": rel_path,
        "category": category,
        "region": region,
        "tier": "ai_processed",
        "expected_size": [size[0], size[1]],
        "protected": True,
    }
    MANIFEST_PATH.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description="Post-process AI-generated art into crisp JRPG pixel assets.")
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--mode", choices=["portrait", "sprite"], required=True)
    parser.add_argument("--size", required=True, help="Target PNG size, e.g. 180x180 or 96x96")
    parser.add_argument("--logical", default="180x180", help="Logical pixel size for portrait mode")
    parser.add_argument("--colors", type=int, default=128)
    parser.add_argument("--category", default="portrait")
    parser.add_argument("--region", default="greenfield")
    args = parser.parse_args()

    in_path = pathlib.Path(args.input)
    out_path = pathlib.Path(args.output)
    if not out_path.is_absolute():
        out_path = ROOT / out_path
    out_path.parent.mkdir(parents=True, exist_ok=True)

    src = Image.open(in_path)
    out_size = _parse_size(args.size)
    if args.mode == "portrait":
        logical_size = _parse_size(args.logical)
        result = _process_portrait(src, logical_size, out_size, args.colors)
    else:
        result = _process_sprite(src, out_size, args.colors)

    result.save(out_path, format="PNG", optimize=True)
    rel = str(out_path.relative_to(ROOT)).replace("\\", "/")
    _update_manifest_entry(rel, out_size, args.category, args.region)
    print(f"Processed {rel} -> {out_size[0]}x{out_size[1]} ({args.mode}, protected=true)")


if __name__ == "__main__":
    main()
