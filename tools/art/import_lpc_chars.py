"""Composite authentic ElizaWy LPC Revised (OGA-BY 3.0) 64x64 4-dir Idle(3f) + Walk(8f) + Run(8f) character sheets."""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LPC_ROOT = Path("/home/pengkai/.gemini/antigravity/brain/b0e1b489-ac89-48ad-bd35-43038dceb891/scratch/oss_eval/LPC_Revised")
OUT_DIR = ROOT / "assets" / "third_party" / "lpc" / "characters"
SHADOW_COL = (24, 22, 38, 92)

# Each character is composed strictly from ElizaWy LPC Revised layers (bottom -> top)
CHAR_RECIPES: dict[str, list[str]] = {
    "raine": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 02 - Masculine/Peach",
        "Characters/Head/Head Overlay - Eyes/Green",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 02 - Boots/Leather",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Umber",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/Linen",
        "Characters/Clothing/Masculine, Thin/Torso 2/Sweater 01 - Cardigan/Forest",
        "Characters/Hair/Short 04 - Cowlick/Chestnut",
    ],
    "hilda": [
        "Characters/Body/Body 01 - Feminine, Thin/Peach",
        "Characters/Head/Head 01 - Feminine/Peach",
        "Characters/Head/Head Overlay - Eyes/Hazel",
        "Characters/Clothing/Feminine, Thin/Feet/Shoes 02 - Boots/Chocolate",
        "Characters/Clothing/Feminine, Thin/Legs/Pants 04 - Cuffed Pants/Garnet",
        "Characters/Clothing/Feminine, Thin/Torso/Shirt 03 - Scoop Longsleeve Shirt/Ivory",
        "Characters/Clothing/Feminine, Thin/Torso 2/Sweater 01 - Cardigan/Red Orange",
        "Characters/Hair/Medium 04 - Bangs & Bun/Red",
    ],
    "uncle_ba": [
        "Characters/Body/Body 02 - Masculine, Thin/Honey",
        "Characters/Head/Head 03 - Elderly/Honey",
        "Characters/Head/Head Overlay - Eyes/Brown",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 02 - Boots/Umber",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/Linen",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 05 - Overalls/Forest",
        "Characters/Hair/Short 02 - Parted/Gray",
        "Characters/Hair/Facial Hair 07 - Medium Beard/Gray",
    ],
    "roland": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 02 - Masculine/Peach",
        "Characters/Head/Head Overlay - Eyes/Blue",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 02 - Boots/Silver",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Royal",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/White",
        "Characters/Clothing/Masculine, Thin/Torso 2/Sweater 01 - Cardigan/Cerulean",
        "Characters/Hair/Short 02 - Parted/Blonde",
    ],
    "postman_joe": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 02 - Masculine/Peach",
        "Characters/Head/Head Overlay - Eyes/Brown",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 01 - Shoes/Leather",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Navy",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/Sky",
        "Characters/Clothing/Masculine, Thin/Torso 2/Accessory 01 - Suspenders/Brown",
        "Characters/Hair/Short 03 - Curly/Brown",
    ],
    "mayor_barton": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 03 - Elderly/Peach",
        "Characters/Head/Head Overlay - Eyes/Gray",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 01 - Shoes/Charcoal",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Charcoal",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/White",
        "Characters/Clothing/Masculine, Thin/Torso 2/Sweater 01 - Cardigan/Wine",
        "Characters/Clothing/Masculine, Thin/Accessories/Neckwear 01 - Bowtie/Amber",
        "Characters/Hair/Short 02 - Parted/White",
        "Characters/Hair/Facial Hair 01 - Walrus Mustache/White",
        "Characters/Head Accessories/Eyewear 01 - Glasses/Gold",
    ],
}


def compose_anim(layers: list[str], anim_file: str) -> Image.Image:
    base_im: Image.Image | None = None
    for rel in layers:
        p = LPC_ROOT / rel / anim_file
        if not p.exists():
            # Some hair/accessories use flat PNG or fallback to Walk/Idle
            alt = LPC_ROOT / rel / "Walk.png"
            if not alt.exists():
                raise FileNotFoundError(f"Missing {p}")
            p = alt
        layer = Image.open(p).convert("RGBA")
        if base_im is None:
            base_im = Image.new("RGBA", layer.size, (0, 0, 0, 0))
        if layer.size != base_im.size:
            # Tile or crop safely if an accessory has fewer idle frames
            tiled = Image.new("RGBA", base_im.size, (0, 0, 0, 0))
            cols = base_im.width // 64
            src_cols = layer.width // 64
            for r in range(4):
                for c in range(cols):
                    sc = min(c, src_cols - 1)
                    tiled.paste(layer.crop((sc * 64, r * 64, (sc + 1) * 64, (r + 1) * 64)), (c * 64, r * 64))
            layer = tiled
        base_im.alpha_composite(layer)
    assert base_im is not None
    # Add subtle pixel ground shadow under feet of each 64x64 cell (feet rest around y=58)
    shadow = Image.new("RGBA", base_im.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    cols = base_im.width // 64
    for r in range(4):
        for c in range(cols):
            cx = c * 64 + 32
            cy = r * 64 + 58
            sd.ellipse([cx - 10, cy - 3, cx + 10, cy + 4], fill=SHADOW_COL)
    shadow.alpha_composite(base_im)
    return shadow


def write_lpc_frames_tres(char_id: str) -> None:
    tex_path = f"res://assets/third_party/lpc/characters/{char_id}_lpc.png"
    # Combined sheet: 19 cols x 4 rows of 64x64 (cols 0..2 = idle, 3..10 = walk, 11..18 = run)
    # Verified LPC Revised row order: Row 0=up, Row 1=left, Row 2=down, Row 3=right
    row_dirs = [(0, "up"), (1, "left"), (2, "down"), (3, "right")]
    sub_defs: list[str] = []
    for row_i, d in row_dirs:
        for col_i in range(19):
            sub_defs.append(
                f'[sub_resource type="AtlasTexture" id="Atlas_{d}_{col_i}"]\n'
                f'atlas = ExtResource("1_sheet")\n'
                f'region = Rect2({col_i * 64}, {row_i * 64}, 64, 64)\n'
            )

    anims: list[str] = []
    for _, d in row_dirs:
        idle_f = ", ".join(f'{{"duration": 1.0, "texture": SubResource("Atlas_{d}_{c}")}}' for c in (0, 1, 2, 1))
        walk_f = ", ".join(f'{{"duration": 1.0, "texture": SubResource("Atlas_{d}_{c}")}}' for c in range(3, 11))
        run_f = ", ".join(f'{{"duration": 1.0, "texture": SubResource("Atlas_{d}_{c}")}}' for c in range(11, 19))
        anims.append(f'{{"frames": [{idle_f}], "loop": true, "name": &"idle_{d}", "speed": 3.5}}')
        anims.append(f'{{"frames": [{walk_f}], "loop": true, "name": &"walk_{d}", "speed": 10.5}}')
        anims.append(f'{{"frames": [{run_f}], "loop": true, "name": &"run_{d}", "speed": 14.5}}')

    load_steps = len(sub_defs) + 2
    content = (
        f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]\n\n'
        f'[ext_resource type="Texture2D" path="{tex_path}" id="1_sheet"]\n\n'
        + "\n".join(sub_defs)
        + "\n[resource]\n"
        + f'animations = [{", ".join(anims)}]\n'
    )
    (OUT_DIR / f"{char_id}_lpc_frames.tres").write_text(content, encoding="utf-8")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    preview = Image.new("RGB", (64 * 8 * 2 + 24, 64 * 2 * len(CHAR_RECIPES) + 24), (36, 48, 40))
    pd = ImageDraw.Draw(preview)

    for idx, (char_id, layers) in enumerate(CHAR_RECIPES.items()):
        idle = compose_anim(layers, "Idle.png")   # 192x256 (3 cols)
        walk = compose_anim(layers, "Walk.png")   # 512x256 (8 cols)
        run = compose_anim(layers, "Run.png")     # 512x256 (8 cols)

        combined = Image.new("RGBA", (64 * 19, 64 * 4), (0, 0, 0, 0))
        combined.paste(idle, (0, 0))
        combined.paste(walk, (64 * 3, 0))
        combined.paste(run, (64 * 11, 0))

        out_png = OUT_DIR / f"{char_id}_lpc.png"
        combined.save(out_png, "PNG", optimize=True)
        write_lpc_frames_tres(char_id)
        print(f"Built {out_png.relative_to(ROOT)} ({combined.size[0]}x{combined.size[1]})")

        # Add row to preview: row0_idle, row0_walk, row1_walk, row2_idle, row2_walk, row3_walk, row1_run, row3_run
        strip = Image.new("RGBA", (64 * 8, 64), (48, 64, 52, 255))
        picks = [(0, 0), (4, 0), (4, 1), (0, 2), (4, 2), (4, 3), (12, 1), (14, 3)]
        for k, (cx, ry) in enumerate(picks):
            strip.alpha_composite(combined.crop((cx * 64, ry * 64, (cx + 1) * 64, (ry + 1) * 64)), (k * 64, 0))
        strip_2x = strip.resize((64 * 8 * 2, 128), Image.Resampling.NEAREST).convert("RGB")
        y = 14 + idx * 128
        preview.paste(strip_2x, (12, y))
        pd.text((16, y + 4), f"{char_id} (r0:idle,walk | r1:walk | r2:idle,walk | r3:walk | r1/r3:run)", fill=(255, 240, 180))

    prev_path = Path("/home/pengkai/.gemini/antigravity/brain/b0e1b489-ac89-48ad-bd35-43038dceb891/scratch/verify_lpc_chars.png")
    preview.save(prev_path)
    print("Saved preview:", prev_path)


if __name__ == "__main__":
    main()
