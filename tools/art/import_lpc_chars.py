"""Composite portrait-faithful ElizaWy LPC Revised (OGA-BY 3.0) 64x64 4-dir Idle(3f) + Walk(8f) + Run(8f) sprites.

Uses ElizaWy's HeadPlacement.json for exact per-frame (dx, dy) attachment of signature portrait gear:
- Raine: brass turquoise-lens goggles, emerald explorer cloak + golden compass clasp + back map scroll tube
- Hilda: high crimson ponytail, white chili apron, bronze shoulder pauldrons, giant silver griddle-shield on back
- Uncle Ba: warm tanned skin, olive-green flat cap with patch, cream shirt + brown vest + cream apron + gray beard
- Roland: spiky blond hair + wheat ahoge, ornate silver-gold armor + winged pauldrons + flowing snow-white cape
- Postman Joe: navy-blue postman visor cap, olive-khaki courier coat, leather strap + mailbag with wax-sealed letters
- Mayor Barton: white parted hair + walrus mustache + gold spectacles, crimson waistcoat + gold watch chain + scroll
"""

from __future__ import annotations

import json
from argparse import ArgumentParser
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LPC_ROOT: Path
OUT_DIR = ROOT / "assets" / "third_party" / "lpc" / "characters"
SHADOW_COL = (24, 22, 38, 92)
OUTLINE = (34, 24, 38, 255)

HEAD_PLACEMENTS: dict

# Base authentic ElizaWy LPC layers (bottom -> top)
CHAR_RECIPES: dict[str, list[str]] = {
    "raine": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 02 - Masculine/Peach",
        "Characters/Head/Head Overlay - Eyes/Green",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 02 - Boots/Leather",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Umber",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/Tan",
        "Characters/Hair/Short 04 - Cowlick/Chestnut",
    ],
    "hilda": [
        "Characters/Body/Body 01 - Feminine, Thin/Peach",
        "Characters/Head/Head 01 - Feminine/Peach",
        "Characters/Head/Head Overlay - Eyes/Hazel",
        "Characters/Clothing/Feminine, Thin/Feet/Shoes 02 - Boots/Chocolate",
        "Characters/Clothing/Feminine, Thin/Legs/Pants 04 - Cuffed Pants/Umber",
        "Characters/Clothing/Feminine, Thin/Torso/Shirt 03 - Scoop Longsleeve Shirt/Ivory",
        "Characters/Hair/Medium 03 - Idol/Red",
    ],
    "uncle_ba": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 03 - Elderly/Peach",
        "Characters/Head/Head Overlay - Eyes/Brown",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 02 - Boots/Umber",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Umber",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/Ivory",
        "Characters/Clothing/Masculine, Thin/Torso 2/Sweater 01 - Cardigan/Oak",
        "Characters/Hair/Short 02 - Parted/Silver",
        "Characters/Hair/Facial Hair 07 - Medium Beard/Silver",
    ],
    "roland": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 02 - Masculine/Peach",
        "Characters/Head/Head Overlay - Eyes/Blue",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 02 - Boots/Silver",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Royal",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/Silver",
        "Characters/Hair/Medium 03 - Idol/Blonde",
    ],
    "postman_joe": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 02 - Masculine/Peach",
        "Characters/Head/Head Overlay - Eyes/Brown",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 01 - Shoes/Leather",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Umber",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/Sepia",
        "Characters/Hair/Short 02 - Parted/Brown",
    ],
    "mayor_barton": [
        "Characters/Body/Body 02 - Masculine, Thin/Peach",
        "Characters/Head/Head 03 - Elderly/Peach",
        "Characters/Head/Head Overlay - Eyes/Gray",
        "Characters/Clothing/Masculine, Thin/Feet/Shoes 01 - Shoes/Charcoal",
        "Characters/Clothing/Masculine, Thin/Legs/Pants 03 - Pants/Charcoal",
        "Characters/Clothing/Masculine, Thin/Torso/Shirt 07 - Buttoned Longsleeve Shirt/White",
        "Characters/Clothing/Masculine, Thin/Torso 2/Sweater 01 - Cardigan/Wine",
        "Characters/Hair/Short 02 - Parted/White",
        "Characters/Hair/Facial Hair 01 - Walrus Mustache/White",
        "Characters/Head Accessories/Eyewear 01 - Glasses/Gold",
    ],
}


def get_head_offset(anim_key: str, frame_idx: int, direction: str) -> tuple[int, int]:
    entries = HEAD_PLACEMENTS.get(anim_key, [])
    if not entries:
        return (0, 0)
    entry = entries[min(frame_idx, len(entries) - 1)]
    key = "Front" if direction == "down" else ("Back" if direction == "up" else "Side")
    raw = entry.get(key)
    if not raw:
        return (0, 0)
    dx_s, dy_s = raw.split(",")
    dx, dy = int(dx_s.strip()), int(dy_s.strip())
    if direction == "right":
        dx = -dx
    return (dx, dy)


def outline_cell(im: Image.Image) -> Image.Image:
    w, h = im.size
    src = im.load()
    out = im.copy()
    dst = out.load()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if src[x, y][3] > 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if src[nx, ny][3] > 180:
                    dst[x, y] = OUTLINE
                    break
    return out


def draw_signature_gear(char_id: str, direction: str, hx: int, hy: int, sway: int) -> tuple[Image.Image, Image.Image]:
    """Return (behind_layer, front_layer) 64x64 RGBA images matching the character's dialogue portrait."""
    behind = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    front = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    bd = ImageDraw.Draw(behind)
    fd = ImageDraw.Draw(front)

    # Reference LPC 64x64 anchors at (0,0) offset:
    # Head top ~ y=12, forehead ~ y=18..21, eyes ~ y=23..25, neck ~ y=31, shoulders ~ y=32..36, waist ~ y=44
    cx = 32 + hx
    ty = 32 + hy

    if char_id == "raine":
        cloak_d = (26, 86, 70, 255)
        cloak_m = (42, 128, 98, 255)
        cloak_h = (72, 166, 128, 255)
        gold = (226, 188, 90, 255)
        cyan = (96, 236, 228, 255)
        leather = (118, 72, 42, 255)
        scroll = (232, 212, 168, 255)

        if direction == "down":
            # Flowing emerald cloak peeking behind both sides + map scroll peeking over right shoulder
            bd.polygon([(cx - 12, ty + 2), (cx + 12, ty + 2), (cx + 13 + sway, ty + 18), (cx - 13 + sway, ty + 18)], fill=cloak_d)
            bd.polygon([(cx + 6, ty - 4), (cx + 12, ty - 7), (cx + 14, ty - 2), (cx + 8, ty + 2)], fill=scroll)
            # Draped explorer hood/mantle across shoulders & chest + glowing compass brooch + diagonal strap
            fd.polygon([(cx - 11, ty + 1), (cx + 11, ty + 1), (cx + 10, ty + 8), (cx + 2, ty + 10), (cx - 10, ty + 8)], fill=cloak_m)
            fd.line([(cx - 9, ty + 2), (cx + 8, ty + 2)], fill=cloak_h, width=2)
            fd.line([(cx - 6, ty + 8), (cx + 6, ty + 14)], fill=leather, width=2)
            # Glowing compass clasp
            fd.ellipse([cx - 2, ty + 4, cx + 3, ty + 9], fill=gold)
            fd.rectangle([cx, ty + 6, cx + 1, ty + 7], fill=cyan)
            # Forehead brass goggles with glowing turquoise lenses
            gy = 17 + hy
            fd.rectangle([cx - 8, gy + 1, cx + 8, gy + 3], fill=leather)
            fd.rectangle([cx - 6, gy, cx - 1, gy + 4], fill=gold)
            fd.rectangle([cx + 1, gy, cx + 6, gy + 4], fill=gold)
            fd.rectangle([cx - 5, gy + 1, cx - 2, gy + 3], fill=cyan)
            fd.rectangle([cx + 2, gy + 1, cx + 5, gy + 3], fill=cyan)
        elif direction == "up":
            # Full sweeping emerald explorer cape + diagonal parchment map scroll tube on back!
            fd.polygon([(cx - 12, ty), (cx + 12, ty), (cx + 13 + sway, ty + 18), (cx - 13 + sway, ty + 18)], fill=cloak_m)
            fd.polygon([(cx - 9, ty + 1), (cx + 6, ty + 1), (cx + 5 + sway, ty + 14), (cx - 9 + sway, ty + 14)], fill=cloak_h)
            fd.line([(cx - 12 + sway, ty + 17), (cx + 12 + sway, ty + 17)], fill=gold, width=2)
            # Diagonal map scroll tube strapped across cloak
            fd.line([(cx + 9, ty - 5), (cx - 6, ty + 11)], fill=scroll, width=4)
            fd.line([(cx + 7, ty - 2), (cx - 4, ty + 9)], fill=leather, width=1)
            # Goggle leather strap around back of head
            fd.rectangle([cx - 8, 17 + hy, cx + 8, 19 + hy], fill=leather)
        else:
            # Side view ("left" drawn first, mirrored cleanly for "right")
            sgn = -1 if direction == "left" else 1
            # Flowing emerald cape trailing behind
            fd.polygon([
                (cx - sgn * 2, ty), (cx - sgn * 11, ty + 1),
                (cx - sgn * (12 - sway), ty + 17), (cx - sgn * 3, ty + 16),
            ], fill=cloak_m)
            fd.line([(cx - sgn * 4, ty + 1), (cx - sgn * 10, ty + 2)], fill=cloak_h, width=2)
            # Map scroll peeking up behind shoulder
            fd.line([(cx - sgn * 6, ty + 4), (cx - sgn * 11, ty - 5)], fill=scroll, width=4)
            # Front mantle & goggles on forehead
            fd.rectangle([cx - 6, ty, cx + 6, ty + 5], fill=cloak_m)
            gy = 16 + hy
            fd.rectangle([cx - 7, gy + 1, cx + 7, gy + 3], fill=leather)
            gx0 = cx + sgn * 2 if sgn > 0 else cx - 7
            fd.rectangle([gx0, gy, gx0 + 5, gy + 4], fill=gold)
            fd.rectangle([gx0 + 1, gy + 1, gx0 + 4, gy + 3], fill=cyan)

    elif char_id == "hilda":
        hair_m = (196, 68, 46, 255)
        hair_h = (238, 114, 72, 255)
        hair_d = (138, 42, 34, 255)
        bronze = (198, 144, 72, 255)
        bronze_h = (242, 198, 116, 255)
        shield_m = (182, 194, 210, 255)
        shield_h = (232, 240, 250, 255)
        shield_d = (118, 128, 146, 255)
        chili = (224, 48, 38, 255)
        leaf = (66, 158, 72, 255)

        if direction == "down":
            # Giant gleaming silver griddle-shield peeking over right shoulder + high crimson ponytail behind!
            bd.ellipse([cx + 2, ty - 6, cx + 16, ty + 10], fill=shield_m)
            bd.ellipse([cx + 4, ty - 4, cx + 14, ty + 8], fill=shield_h)
            bd.ellipse([cx + 1, 10 + hy, cx + 13, 25 + hy], fill=hair_m)
            bd.ellipse([cx + 4, 12 + hy, cx + 11, 20 + hy], fill=hair_h)
            # Crisp white chef apron bib & skirt over brown trousers + leather waist tie
            fd.rectangle([cx - 5, ty + 3, cx + 5, ty + 17], fill=(246, 242, 232, 255))
            fd.line([(cx - 5, ty + 10), (cx + 5, ty + 10)], fill=(142, 86, 52, 255), width=2)
            # Bronze shoulder pauldrons
            fd.ellipse([cx - 11, ty - 1, cx - 5, ty + 6], fill=bronze)
            fd.rectangle([cx - 10, ty, cx - 7, ty + 2], fill=bronze_h)
            fd.ellipse([cx + 5, ty - 1, cx + 11, ty + 6], fill=bronze)
            fd.rectangle([cx + 6, ty, cx + 9, ty + 2], fill=bronze_h)
            # Crisp red chili icon embroidered on white apron chest!
            fd.line([(cx - 2, ty + 8), (cx + 2, ty + 6)], fill=chili, width=2)
            fd.point((cx + 3, ty + 5), fill=leaf)
        elif direction == "up":
            # Giant round gleaming silver griddle-shield strapped across her back + flowing high ponytail!
            fd.ellipse([cx - 10, ty - 2, cx + 10, ty + 17], fill=bronze)
            fd.ellipse([cx - 8, ty, cx + 8, ty + 15], fill=shield_m)
            fd.ellipse([cx - 6, ty + 2, cx + 5, ty + 11], fill=shield_h)
            fd.ellipse([cx - 2, ty + 6, cx + 2, ty + 10], fill=shield_d)
            # High flowing crimson ponytail
            fd.polygon([
                (cx - 4, 12 + hy), (cx + 4, 12 + hy),
                (cx + 6 + sway, 27 + hy), (cx - 4 + sway, 27 + hy),
            ], fill=hair_m)
            fd.line([(cx - 1, 14 + hy), (cx + 1 + sway, 24 + hy)], fill=hair_h, width=2)
            fd.rectangle([cx - 3, 12 + hy, cx + 3, 14 + hy], fill=bronze_h)
        else:
            sgn = -1 if direction == "left" else 1
            # Silver griddle-shield strapped diagonally on back (trailing behind)
            bx = cx - sgn * 8
            fd.ellipse([bx - 4, ty - 2, bx + 4, ty + 15], fill=bronze)
            fd.ellipse([bx - 2, ty, bx + 2, ty + 13], fill=shield_h)
            # Bronze shoulder pauldron
            fd.ellipse([cx - 4, ty - 1, cx + 4, ty + 6], fill=bronze)
            fd.rectangle([cx - 2, ty, cx + 2, ty + 2], fill=bronze_h)
            # High flowing ponytail streaming behind head
            px0 = cx - sgn * 5
            fd.polygon([
                (px0, 12 + hy), (px0 - sgn * 7, 15 + hy),
                (px0 - sgn * (9 - sway), 27 + hy), (px0 - sgn * 2, 24 + hy),
            ], fill=hair_m)
            fd.line([(px0 - sgn * 2, 15 + hy), (px0 - sgn * 6, 23 + hy)], fill=hair_h, width=2)

    elif char_id == "uncle_ba":
        # Olive-green flat peasant cap with warm brown patch + cream linen craftsman apron!
        cap_m = (82, 134, 72, 255)
        cap_h = (118, 174, 96, 255)
        cap_d = (48, 86, 48, 255)
        patch = (152, 108, 62, 255)
        apron = (224, 218, 204, 255)
        apron_s = (184, 178, 166, 255)
        cy = 15 + hy
        if direction == "down":
            fd.ellipse([cx - 10, cy - 2, cx + 10, cy + 5], fill=cap_m)
            fd.ellipse([cx - 8, cy - 2, cx + 6, cy + 2], fill=cap_h)
            fd.rectangle([cx + 2, cy, cx + 7, cy + 3], fill=patch)
            fd.rectangle([cx - 8, cy + 4, cx + 8, cy + 6], fill=cap_d)
            # Cream linen craftsman apron over brown vest (matching uncle_ba.png!)
            fd.rectangle([cx - 5, ty + 4, cx + 5, ty + 18], fill=apron)
            fd.line([(cx - 5, ty + 11), (cx + 5, ty + 11)], fill=apron_s, width=2)
            fd.line([(cx - 4, ty + 1), (cx - 4, ty + 4)], fill=apron_s, width=1)
            fd.line([(cx + 4, ty + 1), (cx + 4, ty + 4)], fill=apron_s, width=1)
        elif direction == "up":
            fd.ellipse([cx - 10, cy - 2, cx + 10, cy + 6], fill=cap_m)
            fd.ellipse([cx - 7, cy - 1, cx + 7, cy + 3], fill=cap_h)
            fd.rectangle([cx - 8, cy + 4, cx + 8, cy + 6], fill=cap_d)
            # Apron waist ties on back of brown vest
            fd.line([(cx - 5, ty + 11), (cx + 5, ty + 11)], fill=apron, width=2)
        else:
            sgn = -1 if direction == "left" else 1
            fd.ellipse([cx - 9, cy - 2, cx + 9, cy + 5], fill=cap_m)
            fd.ellipse([cx - 7, cy - 2, cx + 5, cy + 2], fill=cap_h)
            bx0 = cx + 2 if sgn > 0 else cx - 11
            fd.rectangle([bx0, cy + 3, bx0 + 9, cy + 6], fill=cap_d)
            # Apron side flap
            ax0 = cx if sgn > 0 else cx - 5
            fd.rectangle([ax0, ty + 5, ax0 + 5, ty + 17], fill=apron)

    elif char_id == "roland":
        cape_w = (242, 246, 252, 255)
        cape_s = (196, 208, 226, 255)
        plate = (212, 222, 236, 255)
        gold = (236, 194, 78, 255)
        gold_h = (255, 232, 138, 255)
        royal = (56, 102, 184, 255)

        # Signature cute golden wheat stalk sprig in his blond hair!
        fd.line([(cx + 3, 13 + hy), (cx + 6, 9 + hy)], fill=gold, width=1)
        fd.point((cx + 6, 9 + hy), fill=gold_h)

        if direction == "down":
            # Flowing white knight cape billowing behind shoulders
            bd.polygon([(cx - 13, ty + 1), (cx + 12, ty + 1), (cx + 13 + sway, ty + 20), (cx - 14 + sway, ty + 20)], fill=cape_w)
            bd.line([(cx - 13 + sway, ty + 19), (cx + 12 + sway, ty + 19)], fill=cape_s, width=2)
            # Ornate silver-gold knight breastplate + winged gold shoulder pauldrons
            fd.rectangle([cx - 7, ty + 1, cx + 7, ty + 11], fill=plate)
            fd.rectangle([cx - 2, ty + 2, cx + 2, ty + 10], fill=royal)
            fd.line([(cx - 6, ty + 2), (cx + 6, ty + 2)], fill=gold, width=2)
            fd.rectangle([cx - 7, ty + 10, cx + 7, ty + 12], fill=gold)
            fd.ellipse([cx - 12, ty - 2, cx - 5, ty + 6], fill=gold)
            fd.ellipse([cx + 5, ty - 2, cx + 12, ty + 6], fill=gold)
            fd.rectangle([cx - 11, ty - 1, cx - 7, ty + 2], fill=gold_h)
            fd.rectangle([cx + 7, ty - 1, cx + 11, ty + 2], fill=gold_h)
        elif direction == "up":
            # Majestic snow-white knight cape covering back + winged gold pauldrons
            fd.polygon([(cx - 12, ty), (cx + 12, ty), (cx + 13 + sway, ty + 20), (cx - 13 + sway, ty + 20)], fill=cape_w)
            fd.polygon([(cx + 2, ty + 2), (cx + 11, ty + 2), (cx + 12 + sway, ty + 19), (cx + 3 + sway, ty + 19)], fill=cape_s)
            fd.line([(cx - 12 + sway, ty + 19), (cx + 12 + sway, ty + 19)], fill=gold, width=2)
            fd.ellipse([cx - 12, ty - 2, cx - 5, ty + 5], fill=gold)
            fd.ellipse([cx + 5, ty - 2, cx + 12, ty + 5], fill=gold)
        else:
            sgn = -1 if direction == "left" else 1
            # Billowing white knight cape trailing behind + gold winged pauldron + silver breastplate
            fd.polygon([
                (cx - sgn * 2, ty), (cx - sgn * 10, ty + 1),
                (cx - sgn * (14 - sway), ty + 19), (cx - sgn * 4, ty + 18),
            ], fill=cape_w)
            fd.line([(cx - sgn * (14 - sway), ty + 18), (cx - sgn * 4, ty + 18)], fill=gold, width=2)
            fd.rectangle([cx - 4, ty + 1, cx + 4, ty + 11], fill=plate)
            fd.ellipse([cx - 5, ty - 2, cx + 5, ty + 5], fill=gold)
            fd.rectangle([cx - 3, ty - 1, cx + 2, ty + 2], fill=gold_h)

    elif char_id == "postman_joe":
        cap_b = (52, 92, 152, 255)
        cap_h = (90, 134, 194, 255)
        cap_d = (34, 58, 98, 255)
        leather = (128, 82, 46, 255)
        leather_h = (166, 112, 68, 255)
        gold = (232, 194, 88, 255)
        letter = (248, 244, 232, 255)
        wax = (212, 54, 48, 255)
        cy = 15 + hy

        if direction == "down":
            # Navy-blue postman visor cap + brass badge
            fd.ellipse([cx - 10, cy - 2, cx + 10, cy + 5], fill=cap_b)
            fd.ellipse([cx - 8, cy - 2, cx + 7, cy + 2], fill=cap_h)
            fd.rectangle([cx - 9, cy + 3, cx + 9, cy + 5], fill=leather)
            fd.rectangle([cx - 8, cy + 5, cx + 8, cy + 7], fill=cap_d)
            fd.rectangle([cx - 2, cy + 1, cx + 2, cy + 3], fill=gold)
            # Diagonal courier leather strap + mailbag with wax-sealed letter at hip!
            fd.line([(cx - 6, ty), (cx + 7, ty + 12)], fill=leather, width=2)
            fd.rectangle([cx + 5, ty + 9, cx + 12, ty + 16], fill=leather)
            fd.rectangle([cx + 6, ty + 7, cx + 11, ty + 10], fill=letter)
            fd.point((cx + 8, ty + 8), fill=wax)
        elif direction == "up":
            fd.ellipse([cx - 10, cy - 2, cx + 10, cy + 6], fill=cap_b)
            fd.ellipse([cx - 7, cy - 1, cx + 7, cy + 3], fill=cap_h)
            fd.rectangle([cx - 9, cy + 4, cx + 9, cy + 6], fill=leather)
            # Bulging leather mailbag on back with red-wax-sealed letters!
            fd.rectangle([cx + 1, ty + 6, cx + 11, ty + 16], fill=leather)
            fd.rectangle([cx + 2, ty + 7, cx + 10, ty + 11], fill=leather_h)
            fd.rectangle([cx + 3, ty + 4, cx + 9, ty + 7], fill=letter)
            fd.point((cx + 6, ty + 5), fill=wax)
        else:
            sgn = -1 if direction == "left" else 1
            fd.ellipse([cx - 9, cy - 2, cx + 9, cy + 5], fill=cap_b)
            fd.ellipse([cx - 7, cy - 2, cx + 6, cy + 2], fill=cap_h)
            fd.rectangle([cx - 8, cy + 3, cx + 8, cy + 5], fill=leather)
            bx0 = cx + 2 if sgn > 0 else cx - 11
            fd.rectangle([bx0, cy + 4, bx0 + 9, cy + 7], fill=cap_d)
            # Mailbag behind hip
            mx = cx - sgn * 8
            fd.rectangle([mx - 3, ty + 7, mx + 4, ty + 15], fill=leather)
            fd.rectangle([mx - 2, ty + 5, mx + 3, ty + 8], fill=letter)
            fd.point((mx, ty + 6), fill=wax)

    elif char_id == "mayor_barton":
        # Gold pocket-watch chain + rolled parchment scroll (matching portrait!)
        gold = (232, 194, 88, 255)
        scroll = (234, 214, 168, 255)
        if direction == "down":
            fd.line([(cx - 4, ty + 7), (cx, ty + 9), (cx + 4, ty + 7)], fill=gold, width=1)
            fd.rectangle([cx + 3, ty + 8, cx + 7, ty + 14], fill=scroll)

    return outline_cell(behind), outline_cell(front)


def compose_anim(char_id: str, layers: list[str], anim_name: str) -> Image.Image:
    anim_file = f"{anim_name}.png"
    base_im: Image.Image | None = None
    for rel in layers:
        p = LPC_ROOT / rel / anim_file
        if not p.exists():
            alt = LPC_ROOT / rel / "Walk.png"
            if not alt.exists():
                raise FileNotFoundError(f"Missing {p}")
            p = alt
        layer = Image.open(p).convert("RGBA")
        if base_im is None:
            base_im = Image.new("RGBA", layer.size, (0, 0, 0, 0))
        if layer.size != base_im.size:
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

    cols = base_im.width // 64
    row_dirs = ["up", "left", "down", "right"]
    out = Image.new("RGBA", base_im.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(out)

    for r, dname in enumerate(row_dirs):
        for c in range(cols):
            # 1. Ground shadow
            cx = c * 64 + 32
            cy = r * 64 + 58
            od.ellipse([cx - 10, cy - 3, cx + 10, cy + 4], fill=SHADOW_COL)

            # 2. Compute exact HeadPlacement offset & gentle cloth sway
            hx, hy = get_head_offset(anim_name, c, dname)
            sway = 0 if anim_name == "Idle" else (-1 if c % 4 in (0, 1) else 1)
            behind_cell, front_cell = draw_signature_gear(char_id, dname, hx, hy, sway)

            # 3. Composite: shadow -> behind gear -> LPC character -> front gear
            char_cell = base_im.crop((c * 64, r * 64, (c + 1) * 64, (r + 1) * 64))
            out.alpha_composite(behind_cell, (c * 64, r * 64))
            out.alpha_composite(char_cell, (c * 64, r * 64))
            out.alpha_composite(front_cell, (c * 64, r * 64))

    return out


def write_lpc_frames_tres(char_id: str) -> None:
    tex_path = f"res://assets/third_party/lpc/characters/{char_id}_lpc.png"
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
    global LPC_ROOT, HEAD_PLACEMENTS
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Source directory containing Characters/_ Guides & Palettes/HeadPlacement.json")
    LPC_ROOT = parser.parse_args().source.expanduser()
    required = LPC_ROOT / "Characters/_ Guides & Palettes/HeadPlacement.json"
    if not required.is_file():
        parser.error(f"Missing source file: {required}")
    HEAD_PLACEMENTS = json.loads(required.read_text(encoding="utf-8"))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    # Build direct Portrait vs 4-Direction Sprite comparison sheet!
    comp = Image.new("RGB", (140 + 64 * 6 * 2 + 30, 140 * len(CHAR_RECIPES) + 20), (26, 32, 42))
    cd = ImageDraw.Draw(comp)

    for idx, (char_id, layers) in enumerate(CHAR_RECIPES.items()):
        idle = compose_anim(char_id, layers, "Idle")
        walk = compose_anim(char_id, layers, "Walk")
        run = compose_anim(char_id, layers, "Run")

        combined = Image.new("RGBA", (64 * 19, 64 * 4), (0, 0, 0, 0))
        combined.paste(idle, (0, 0))
        combined.paste(walk, (64 * 3, 0))
        combined.paste(run, (64 * 11, 0))

        out_png = OUT_DIR / f"{char_id}_lpc.png"
        combined.save(out_png, "PNG", optimize=True)
        write_lpc_frames_tres(char_id)
        print(f"Built portrait-matched {out_png.relative_to(ROOT)} ({combined.size[0]}x{combined.size[1]})")

        y = 12 + idx * 140
        port = Image.open(ROOT / f"assets/sprites/portraits/{char_id}.png").convert("RGB").resize((124, 124), Image.Resampling.LANCZOS)
        comp.paste(port, (12, y + 6))
        cd.rectangle([12, y + 6, 136, y + 130], outline=(206, 174, 104), width=2)

        # Show Down(idle,walk), Up(walk), Left(walk), Right(walk), Right(run)
        strip = Image.new("RGBA", (64 * 6, 64), (44, 62, 50, 255))
        picks = [(0, 2), (4, 2), (4, 0), (4, 1), (4, 3), (14, 3)]
        for k, (cx_i, ry_i) in enumerate(picks):
            strip.alpha_composite(combined.crop((cx_i * 64, ry_i * 64, (cx_i + 1) * 64, (ry_i + 1) * 64)), (k * 64, 0))
        comp.paste(strip.resize((64 * 6 * 2, 128), Image.Resampling.NEAREST).convert("RGB"), (148, y + 4))
        cd.text((154, y + 6), f"{char_id}  [down-idle | down-walk | up-back | left | right | run]", fill=(255, 240, 185))

    prev_path = ROOT / "build" / "verify_portrait_sprite_match.png"
    prev_path.parent.mkdir(parents=True, exist_ok=True)
    comp.save(prev_path)
    print("Saved side-by-side match sheet:", prev_path)


if __name__ == "__main__":
    main()
