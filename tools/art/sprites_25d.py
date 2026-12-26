"""Generate crisp 32x48 4-directional 6-frame JRPG pixel sprites + Godot SpriteFrames (.tres).

Sheet layout: 8 columns x 4 rows of 32x48 frames (256x192 PNG)
  Cols 0..1: idle breathing (2 frames)
  Cols 2..7: 6-frame walk / run cycle (L-contact, L-passing, L-push, R-contact, R-passing, R-push)
  Rows 0..3: down, up, left, right
"""

from __future__ import annotations

import os
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CHAR_DIR = ROOT / "assets" / "sprites" / "characters"
OUTLINE = (42, 31, 45, 255)
SHADOW_COL = (29, 27, 46, 95)


def shade(rgb: tuple[int, int, int], factor: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(rgb[0] * factor))),
        max(0, min(255, int(rgb[1] * factor))),
        max(0, min(255, int(rgb[2] * factor))),
        255,
    )


def rgba(rgb: tuple[int, int, int], a: int = 255) -> tuple[int, int, int, int]:
    return (rgb[0], rgb[1], rgb[2], a)


def put(px, w: int, h: int, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < w and 0 <= y < h:
        px[x, y] = col


def fill_rect(px, w: int, h: int, x0: int, y0: int, rw: int, rh: int, col) -> None:
    for y in range(y0, y0 + rh):
        for x in range(x0, x0 + rw):
            put(px, w, h, x, y, col)


def fill_ellipse(px, w: int, h: int, cx: float, cy: float, rx: float, ry: float, col) -> None:
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            dx = (x - cx) / max(rx, 0.1)
            dy = (y - cy) / max(ry, 0.1)
            if dx * dx + dy * dy <= 1.0:
                put(px, w, h, x, y, col)


def add_outline(im: Image.Image) -> Image.Image:
    w, h = im.size
    src = im.load()
    out = im.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                    dst[x, y] = OUTLINE
                    break
    return out


SPECS: dict[str, dict] = {
    "raine": {
        "skin": (244, 203, 168),
        "hair": (118, 72, 46),
        "hair_hi": (168, 112, 72),
        "eye": (46, 98, 72),
        "tunic": (222, 212, 184),
        "cloak": (42, 118, 86),
        "cloak_trim": (224, 184, 92),
        "pants": (74, 62, 54),
        "boots": (92, 54, 34),
        "hat": "goggles",
        "back_gear": "cape_scroll",
        "hair_style": "spiky",
    },
    "hilda": {
        "skin": (246, 206, 174),
        "hair": (188, 66, 48),
        "hair_hi": (236, 114, 76),
        "eye": (152, 64, 36),
        "tunic": (244, 236, 222),
        "cloak": (176, 84, 44),
        "cloak_trim": (226, 178, 74),
        "pants": (92, 52, 46),
        "boots": (106, 56, 36),
        "hat": "headband",
        "back_gear": "shield",
        "hair_style": "ponytail",
    },
    "uncle_ba": {
        "skin": (232, 186, 152),
        "hair": (176, 172, 164),
        "hair_hi": (216, 212, 204),
        "eye": (64, 52, 44),
        "tunic": (236, 226, 204),
        "cloak": (118, 88, 62),
        "cloak_trim": (78, 134, 78),
        "pants": (76, 68, 56),
        "boots": (82, 52, 34),
        "hat": "flatcap",
        "back_gear": "apron_ties",
        "hair_style": "beard",
    },
    "roland": {
        "skin": (246, 208, 176),
        "hair": (236, 194, 78),
        "hair_hi": (255, 232, 138),
        "eye": (58, 118, 188),
        "tunic": (196, 208, 224),
        "cloak": (66, 116, 196),
        "cloak_trim": (236, 196, 86),
        "pants": (74, 96, 146),
        "boots": (164, 176, 196),
        "hat": "wheat_ahoge",
        "back_gear": "white_cape",
        "hair_style": "spiky",
    },
    "postman_joe": {
        "skin": (244, 198, 164),
        "hair": (98, 66, 46),
        "hair_hi": (138, 96, 68),
        "eye": (58, 44, 36),
        "tunic": (146, 136, 98),
        "cloak": (64, 98, 148),
        "cloak_trim": (224, 184, 84),
        "pants": (78, 72, 58),
        "boots": (86, 54, 34),
        "hat": "postman_cap",
        "back_gear": "mailbag",
        "hair_style": "short",
    },
    "mayor_barton": {
        "skin": (240, 198, 168),
        "hair": (228, 232, 238),
        "hair_hi": (250, 252, 255),
        "eye": (64, 72, 86),
        "tunic": (242, 236, 224),
        "cloak": (144, 52, 52),
        "cloak_trim": (226, 186, 94),
        "pants": (62, 58, 66),
        "boots": (68, 44, 34),
        "hat": "glasses",
        "back_gear": "coat_tails",
        "hair_style": "mustache",
    },
}


# 6-frame walk cycle kinematics: (body_dy, l_leg_dx, l_leg_dy, r_leg_dx, r_leg_dy, arm_swing, cape_sway)
WALK_POSES = [
    (1, -4, 0, 4, -2, 4, -2),   # 0: L-contact (wide stride)
    (-1, -1, 0, 1, -3, 2, 0),   # 1: L-passing (clear lift)
    (0, 2, -2, -2, 0, -2, 1),   # 2: L-push
    (1, 4, -2, -4, 0, -4, 2),   # 3: R-contact (wide stride)
    (-1, 1, -3, -1, 0, -2, 0),  # 4: R-passing (clear lift)
    (0, -2, 0, 2, -2, 2, -1),   # 5: R-push
]


def draw_frame(spec: dict, direction: str, col_idx: int) -> Image.Image:
    W, H = 32, 48
    body = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = body.load()

    is_idle = col_idx < 2
    if is_idle:
        bob = 1 if col_idx == 1 else 0
        l_dx = l_dy = r_dx = r_dy = arm = 0
        sway = 1 if col_idx == 1 else 0
    else:
        bob, l_dx, l_dy, r_dx, r_dy, arm, sway = WALK_POSES[col_idx - 2]

    skin = rgba(spec["skin"])
    skin_sh = shade(spec["skin"], 0.84)
    skin_hi = shade(spec["skin"], 1.07)
    hair = rgba(spec["hair"])
    hair_sh = shade(spec["hair"], 0.74)
    hair_hi = rgba(spec["hair_hi"])
    tunic = rgba(spec["tunic"])
    tunic_sh = shade(spec["tunic"], 0.82)
    cloak = rgba(spec["cloak"])
    cloak_sh = shade(spec["cloak"], 0.74)
    cloak_hi = shade(spec["cloak"], 1.18)
    trim = rgba(spec["cloak_trim"])
    pants = rgba(spec["pants"])
    pants_sh = shade(spec["pants"], 0.76)
    boots = rgba(spec["boots"])
    boots_hi = shade(spec["boots"], 1.24)
    eye = rgba(spec["eye"])
    white = (252, 250, 246, 255)
    blush = (232, 146, 134, 255)

    # Anchor y coordinates (feet rest around y=43)
    hy = 7 + bob   # head top
    ty = 23 + bob  # torso top
    ly = 34        # hip y

    if direction == "down":
        # Back cloak / cape peeking behind torso
        if spec["back_gear"] in ("cape_scroll", "white_cape"):
            cc = (236, 240, 248, 255) if spec["back_gear"] == "white_cape" else cloak_sh
            fill_rect(px, W, H, 8 + sway // 2, ty + 2, 16, 13, cc)
            fill_rect(px, W, H, 9 + sway // 2, ty + 14, 14, 2, trim)

        # Legs & Boots (stepping depth via y offset)
        l_foot_y = 40 + l_dy
        r_foot_y = 40 + r_dy
        fill_rect(px, W, H, 11, ly, 4, max(4, l_foot_y - ly), pants)
        fill_rect(px, W, H, 17, ly, 4, max(4, r_foot_y - ly), pants_sh)
        fill_rect(px, W, H, 10, l_foot_y, 5, 4, boots)
        fill_rect(px, W, H, 11, l_foot_y, 3, 1, boots_hi)
        fill_rect(px, W, H, 17, r_foot_y, 5, 4, boots)
        fill_rect(px, W, H, 18, r_foot_y, 3, 1, boots_hi)

        # Arms swinging subtly in Y
        l_arm_y = ty + 2 + (arm // 2)
        r_arm_y = ty + 2 - (arm // 2)
        fill_rect(px, W, H, 8, l_arm_y, 3, 8, tunic_sh)
        fill_rect(px, W, H, 8, l_arm_y + 7, 3, 3, skin)
        fill_rect(px, W, H, 21, r_arm_y, 3, 8, tunic)
        fill_rect(px, W, H, 21, r_arm_y + 7, 3, 3, skin)

        # Torso & Outfit
        fill_rect(px, W, H, 11, ty, 10, 12, tunic)
        fill_rect(px, W, H, 11, ty + 9, 10, 3, tunic_sh)
        # Vest / Mantle / Apron / Armor details
        if spec["back_gear"] == "cape_scroll":
            fill_rect(px, W, H, 10, ty, 12, 5, cloak)
            fill_rect(px, W, H, 11, ty + 1, 10, 2, cloak_hi)
            fill_rect(px, W, H, 14, ty + 3, 4, 2, trim)
            fill_rect(px, W, H, 11, ty + 9, 10, 2, (96, 62, 38, 255))
            put(px, W, H, 15, ty + 9, trim); put(px, W, H, 16, ty + 9, trim)
        elif spec["back_gear"] == "shield":
            # Hilda red chili apron + shoulder pauldrons
            fill_rect(px, W, H, 9, ty, 3, 4, trim)
            fill_rect(px, W, H, 20, ty, 3, 4, trim)
            fill_rect(px, W, H, 12, ty + 2, 8, 10, white)
            fill_rect(px, W, H, 11, ty + 7, 10, 2, cloak)
            put(px, W, H, 15, ty + 5, (214, 52, 42, 255))
            put(px, W, H, 16, ty + 6, (214, 52, 42, 255))
        elif spec["back_gear"] == "white_cape":
            # Roland gleaming silver chestplate + blue surcoat + gold pauldrons
            fill_rect(px, W, H, 8, ty, 4, 4, trim)
            fill_rect(px, W, H, 20, ty, 4, 4, trim)
            fill_rect(px, W, H, 11, ty + 1, 10, 7, tunic)
            fill_rect(px, W, H, 14, ty + 2, 4, 5, cloak)
            fill_rect(px, W, H, 12, ty + 8, 8, 3, trim)
        elif spec["back_gear"] == "mailbag":
            # Joe courier jacket + diagonal leather strap
            fill_rect(px, W, H, 10, ty, 12, 12, tunic)
            for k in range(10):
                put(px, W, H, 11 + k, ty + k + 1, (116, 72, 42, 255))
                put(px, W, H, 12 + k, ty + k + 1, (146, 94, 56, 255))
            fill_rect(px, W, H, 20, ty + 7, 5, 6, (132, 86, 48, 255))
            fill_rect(px, W, H, 21, ty + 6, 3, 2, white)
        elif spec["back_gear"] == "coat_tails":
            # Mayor Barton crimson waistcoat + white shirt + gold chain
            fill_rect(px, W, H, 11, ty, 10, 11, cloak)
            fill_rect(px, W, H, 14, ty, 4, 4, white)
            fill_rect(px, W, H, 15, ty + 2, 2, 3, trim)
            put(px, W, H, 13, ty + 7, trim); put(px, W, H, 14, ty + 8, trim); put(px, W, H, 15, ty + 8, trim)
        else:
            # Uncle Ba green collar + apron
            fill_rect(px, W, H, 10, ty, 12, 4, cloak)
            fill_rect(px, W, H, 12, ty + 2, 8, 10, tunic)
            fill_rect(px, W, H, 12, ty + 7, 8, 2, cloak_sh)

        # Head & Face
        fill_ellipse(px, W, H, 15.5, hy + 8.5, 6.5, 6.2, skin)
        fill_rect(px, W, H, 11, hy + 13, 10, 2, skin_sh)
        fill_rect(px, W, H, 11, hy + 5, 6, 2, skin_hi)
        # Eyes
        fill_rect(px, W, H, 12, hy + 8, 2, 3, eye)
        fill_rect(px, W, H, 18, hy + 8, 2, 3, eye)
        put(px, W, H, 12, hy + 8, white)
        put(px, W, H, 18, hy + 8, white)
        # Cheeks & Smile
        put(px, W, H, 10, hy + 11, blush)
        put(px, W, H, 21, hy + 11, blush)
        put(px, W, H, 15, hy + 12, (164, 98, 76, 255))
        put(px, W, H, 16, hy + 12, (164, 98, 76, 255))

        # Facial hair / Glasses
        if spec["hair_style"] == "beard":
            fill_rect(px, W, H, 11, hy + 11, 10, 4, hair)
            fill_rect(px, W, H, 12, hy + 14, 8, 2, hair_sh)
            put(px, W, H, 15, hy + 12, (156, 86, 72, 255)); put(px, W, H, 16, hy + 12, (156, 86, 72, 255))
        elif spec["hair_style"] == "mustache":
            fill_rect(px, W, H, 12, hy + 11, 8, 2, hair_hi)
            put(px, W, H, 11, hy + 12, hair); put(px, W, H, 20, hy + 12, hair)
        if spec["hat"] == "glasses":
            for gx in (11, 17):
                fill_rect(px, W, H, gx, hy + 7, 4, 1, trim)
                fill_rect(px, W, H, gx, hy + 10, 4, 1, trim)
                put(px, W, H, gx, hy + 8, trim); put(px, W, H, gx + 3, hy + 8, trim)
                put(px, W, H, gx, hy + 9, trim); put(px, W, H, gx + 3, hy + 9, trim)
            put(px, W, H, 15, hy + 8, trim); put(px, W, H, 16, hy + 8, trim)

        # Hair Crown & Bangs
        fill_ellipse(px, W, H, 15.5, hy + 4.0, 7.2, 4.4, hair)
        fill_rect(px, W, H, 9, hy + 4, 2, 6, hair_sh)
        fill_rect(px, W, H, 21, hy + 4, 2, 6, hair_sh)
        fill_rect(px, W, H, 11, hy + 1, 8, 2, hair_hi)
        # Bangs texture
        for bx in (10, 13, 16, 19):
            fill_rect(px, W, H, bx, hy + 5, 2, 2, hair)
        if spec["hair_style"] == "spiky":
            put(px, W, H, 10, hy, hair); put(px, W, H, 14, hy - 1, hair_hi); put(px, W, H, 19, hy, hair)
        elif spec["hair_style"] == "ponytail":
            fill_rect(px, W, H, 21, hy + 3 + sway // 2, 4, 8, hair)
            fill_rect(px, W, H, 22, hy + 4 + sway // 2, 2, 5, hair_hi)

        # Headgear
        if spec["hat"] == "goggles":
            fill_rect(px, W, H, 9, hy + 3, 14, 2, (112, 68, 38, 255))
            fill_rect(px, W, H, 11, hy + 2, 4, 3, trim)
            fill_rect(px, W, H, 17, hy + 2, 4, 3, trim)
            fill_rect(px, W, H, 12, hy + 3, 2, 1, (108, 228, 232, 255))
            fill_rect(px, W, H, 18, hy + 3, 2, 1, (108, 228, 232, 255))
        elif spec["hat"] == "flatcap":
            fill_ellipse(px, W, H, 15.5, hy + 2.5, 7.5, 3.4, (74, 128, 76, 255))
            fill_rect(px, W, H, 10, hy + 4, 12, 2, (48, 86, 52, 255))
        elif spec["hat"] == "postman_cap":
            fill_ellipse(px, W, H, 15.5, hy + 2.2, 7.6, 3.4, cloak)
            fill_rect(px, W, H, 9, hy + 4, 14, 2, cloak_sh)
            fill_rect(px, W, H, 14, hy + 2, 4, 2, trim)
        elif spec["hat"] == "wheat_ahoge":
            put(px, W, H, 18, hy - 1, trim); put(px, W, H, 19, hy - 2, trim); put(px, W, H, 20, hy - 2, hair_hi)

    elif direction == "up":
        # Legs & Boots (rear view)
        l_foot_y = 40 + r_dy
        r_foot_y = 40 + l_dy
        fill_rect(px, W, H, 11, ly, 4, max(4, l_foot_y - ly), pants_sh)
        fill_rect(px, W, H, 17, ly, 4, max(4, r_foot_y - ly), pants)
        fill_rect(px, W, H, 10, l_foot_y, 5, 4, boots)
        fill_rect(px, W, H, 17, r_foot_y, 5, 4, boots)

        # Arms
        fill_rect(px, W, H, 8, ty + 2 - arm // 2, 3, 8, tunic_sh)
        fill_rect(px, W, H, 21, ty + 2 + arm // 2, 3, 8, tunic)

        # Torso back
        fill_rect(px, W, H, 11, ty, 10, 12, tunic_sh)

        # Iconic Back Gear (makes walking UP immediately readable and rich!)
        if spec["back_gear"] == "cape_scroll":
            fill_rect(px, W, H, 9 + sway // 2, ty, 14, 14, cloak)
            fill_rect(px, W, H, 10 + sway // 2, ty + 1, 10, 10, cloak_hi)
            fill_rect(px, W, H, 9 + sway // 2, ty + 13, 14, 2, trim)
            # Diagonal map scroll tube
            for k in range(8):
                fill_rect(px, W, H, 18 - k // 2, ty + 2 + k, 3, 2, (214, 176, 114, 255))
        elif spec["back_gear"] == "shield":
            # Hilda's huge round gleaming griddle-shield strapped on her back!
            fill_ellipse(px, W, H, 15.5, ty + 7.0, 7.2, 7.2, (164, 172, 184, 255))
            fill_ellipse(px, W, H, 15.5, ty + 6.5, 5.4, 5.4, (214, 222, 232, 255))
            fill_ellipse(px, W, H, 14.0, ty + 5.0, 2.2, 2.0, white)
            fill_ellipse(px, W, H, 15.5, ty + 7.0, 2.0, 2.0, trim)
        elif spec["back_gear"] == "white_cape":
            fill_rect(px, W, H, 8, ty, 4, 4, trim)
            fill_rect(px, W, H, 20, ty, 4, 4, trim)
            fill_rect(px, W, H, 9 + sway // 2, ty + 1, 14, 15, (238, 242, 250, 255))
            fill_rect(px, W, H, 10 + sway // 2, ty + 14, 12, 2, trim)
        elif spec["back_gear"] == "mailbag":
            fill_rect(px, W, H, 10, ty, 12, 12, tunic)
            fill_rect(px, W, H, 13, ty + 4, 9, 8, (132, 86, 48, 255))
            fill_rect(px, W, H, 14, ty + 3, 6, 3, white)
            put(px, W, H, 17, ty + 4, (206, 54, 48, 255))
        elif spec["back_gear"] == "coat_tails":
            fill_rect(px, W, H, 10, ty, 12, 13, cloak)
            fill_rect(px, W, H, 15, ty + 9, 2, 4, cloak_sh)
        else:
            fill_rect(px, W, H, 10, ty, 12, 11, cloak)
            fill_rect(px, W, H, 12, ty + 7, 8, 2, tunic)

        # Back of Head (full hair + hat/ponytail)
        fill_ellipse(px, W, H, 15.5, hy + 7.5, 6.8, 6.6, hair)
        fill_ellipse(px, W, H, 15.5, hy + 4.5, 5.6, 3.2, hair_hi)
        fill_rect(px, W, H, 10, hy + 11, 12, 3, hair_sh)
        if spec["hair_style"] == "ponytail":
            fill_rect(px, W, H, 13 + sway // 2, hy + 8, 6, 10, hair)
            fill_rect(px, W, H, 14 + sway // 2, hy + 9, 3, 7, hair_hi)
            fill_rect(px, W, H, 14, hy + 7, 4, 2, trim)
        if spec["hat"] == "goggles":
            fill_rect(px, W, H, 9, hy + 5, 14, 2, (112, 68, 38, 255))
        elif spec["hat"] == "flatcap":
            fill_ellipse(px, W, H, 15.5, hy + 3.2, 7.4, 3.4, (74, 128, 76, 255))
        elif spec["hat"] == "postman_cap":
            fill_ellipse(px, W, H, 15.5, hy + 3.0, 7.5, 3.4, cloak)
            fill_rect(px, W, H, 9, hy + 5, 14, 2, cloak_sh)

    else:
        # TRUE 3/4 SIDE PROFILE ("left", then mirrored cleanly for "right")
        # Far leg (behind)
        fill_rect(px, W, H, 14 + r_dx, ly, 4, 6 + r_dy, pants_sh)
        fill_rect(px, W, H, 13 + r_dx, 40 + r_dy, 5, 4, shade(spec["boots"], 0.78))

        # Back gear trailing right (behind left-facing character)
        if spec["back_gear"] in ("cape_scroll", "white_cape"):
            cc = (236, 240, 248, 255) if spec["back_gear"] == "white_cape" else cloak
            fill_rect(px, W, H, 17, ty + 1, 6 + max(0, sway), 13, cc)
            fill_rect(px, W, H, 17, ty + 13, 6 + max(0, sway), 2, trim)
        elif spec["back_gear"] == "shield":
            fill_ellipse(px, W, H, 20.5, ty + 6.5, 3.5, 6.8, (194, 204, 218, 255))
            fill_ellipse(px, W, H, 21.0, ty + 6.5, 1.5, 4.8, trim)
        elif spec["back_gear"] == "mailbag":
            fill_rect(px, W, H, 17, ty + 5, 6, 7, (132, 86, 48, 255))
            fill_rect(px, W, H, 18, ty + 4, 4, 2, white)

        # Near leg (in front, clear scissor stride!)
        fill_rect(px, W, H, 14 + l_dx, ly, 4, 6 + l_dy, pants)
        fill_rect(px, W, H, 12 + l_dx, 40 + l_dy, 6, 4, boots)
        fill_rect(px, W, H, 13 + l_dx, 40 + l_dy, 4, 1, boots_hi)

        # Side Torso
        fill_rect(px, W, H, 11, ty, 9, 12, tunic)
        fill_rect(px, W, H, 16, ty + 1, 4, 11, tunic_sh)
        if spec["back_gear"] == "cape_scroll":
            fill_rect(px, W, H, 11, ty, 10, 5, cloak)
            fill_rect(px, W, H, 11, ty + 9, 9, 2, (96, 62, 38, 255))
        elif spec["back_gear"] == "shield":
            fill_rect(px, W, H, 11, ty + 2, 7, 10, white)
            fill_rect(px, W, H, 12, ty, 5, 4, trim)
        elif spec["back_gear"] == "white_cape":
            fill_rect(px, W, H, 11, ty + 1, 9, 8, tunic)
            fill_rect(px, W, H, 12, ty, 5, 4, trim)
        elif spec["back_gear"] == "coat_tails":
            fill_rect(px, W, H, 11, ty, 9, 12, cloak)
            fill_rect(px, W, H, 11, ty, 3, 4, white)
        elif spec["back_gear"] == "mailbag":
            fill_rect(px, W, H, 11, ty, 9, 12, tunic)
            for k in range(8):
                put(px, W, H, 12 + k // 2, ty + 1 + k, (116, 72, 42, 255))

        # Swinging Near Arm
        arm_x = 14 - arm
        fill_rect(px, W, H, arm_x, ty + 2, 3, 7, tunic)
        fill_rect(px, W, H, arm_x, ty + 8, 3, 3, skin)

        # Side Head Profile facing left
        fill_ellipse(px, W, H, 15.0, hy + 8.5, 6.2, 6.2, skin)
        put(px, W, H, 8, hy + 10, skin)  # cute nose tip
        fill_rect(px, W, H, 11, hy + 8, 2, 3, eye)
        put(px, W, H, 11, hy + 8, white)
        put(px, W, H, 11, hy + 11, blush)

        if spec["hair_style"] == "beard":
            fill_rect(px, W, H, 9, hy + 11, 7, 4, hair)
        elif spec["hair_style"] == "mustache":
            fill_rect(px, W, H, 9, hy + 11, 5, 2, hair_hi)
        if spec["hat"] == "glasses":
            fill_rect(px, W, H, 10, hy + 7, 4, 1, trim)
            fill_rect(px, W, H, 10, hy + 10, 4, 1, trim)
            put(px, W, H, 10, hy + 8, trim); put(px, W, H, 13, hy + 8, trim)
            fill_rect(px, W, H, 14, hy + 8, 4, 1, trim)

        # Hair Crown & Side Locks
        fill_ellipse(px, W, H, 16.0, hy + 4.2, 6.8, 4.4, hair)
        fill_rect(px, W, H, 15, hy + 4, 7, 8, hair)
        fill_rect(px, W, H, 17, hy + 6, 5, 6, hair_sh)
        fill_rect(px, W, H, 12, hy + 1, 7, 2, hair_hi)
        if spec["hair_style"] == "ponytail":
            fill_rect(px, W, H, 21, hy + 5 + sway // 2, 5, 9, hair)
            fill_rect(px, W, H, 22, hy + 6 + sway // 2, 3, 6, hair_hi)
        if spec["hat"] == "goggles":
            fill_rect(px, W, H, 10, hy + 3, 12, 2, (112, 68, 38, 255))
            fill_rect(px, W, H, 9, hy + 2, 4, 3, trim)
            fill_rect(px, W, H, 10, hy + 3, 2, 1, (108, 228, 232, 255))
        elif spec["hat"] == "flatcap":
            fill_ellipse(px, W, H, 15.5, hy + 2.5, 7.2, 3.2, (74, 128, 76, 255))
            fill_rect(px, W, H, 7, hy + 4, 12, 2, (48, 86, 52, 255))
        elif spec["hat"] == "postman_cap":
            fill_ellipse(px, W, H, 15.5, hy + 2.2, 7.2, 3.2, cloak)
            fill_rect(px, W, H, 7, hy + 4, 12, 2, cloak_sh)
            fill_rect(px, W, H, 10, hy + 2, 3, 2, trim)
        elif spec["hat"] == "wheat_ahoge":
            put(px, W, H, 18, hy - 1, trim); put(px, W, H, 19, hy - 2, hair_hi)

    # Crisp 1px unified dark-berry outline
    outlined = add_outline(body)
    if direction == "right":
        outlined = outlined.transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    # Composite translucent 2.5D ground contact shadow underneath feet
    final = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fpx = final.load()
    srx = 8.5 if is_idle else (9.0 if bob > 0 else 7.8)
    fill_ellipse(fpx, W, H, 15.5, 44.0, srx, 3.0, SHADOW_COL)
    final.alpha_composite(outlined)
    return final


def write_sprite_frames_tres(char_id: str) -> None:
    tex_path = f"res://assets/sprites/characters/{char_id}_32x48.png"
    dirs = ["down", "up", "left", "right"]
    sub_defs = []
    for row_i, d in enumerate(dirs):
        for col_i in range(8):
            sub_defs.append(
                f'[sub_resource type="AtlasTexture" id="Atlas_{d}_{col_i}"]\n'
                f'atlas = ExtResource("1_sheet")\n'
                f'region = Rect2({col_i * 32}, {row_i * 48}, 32, 48)\n'
            )

    anims = []
    for d in dirs:
        idle_frames = ", ".join(
            f'{{"duration": 1.0, "texture": SubResource("Atlas_{d}_{c}")}}' for c in (0, 1)
        )
        walk_frames = ", ".join(
            f'{{"duration": 1.0, "texture": SubResource("Atlas_{d}_{c}")}}' for c in range(2, 8)
        )
        anims.append(f'{{"frames": [{idle_frames}], "loop": true, "name": &"idle_{d}", "speed": 2.2}}')
        anims.append(f'{{"frames": [{walk_frames}], "loop": true, "name": &"walk_{d}", "speed": 9.5}}')
        anims.append(f'{{"frames": [{walk_frames}], "loop": true, "name": &"run_{d}", "speed": 14.0}}')

    load_steps = len(sub_defs) + 2
    content = (
        f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]\n\n'
        f'[ext_resource type="Texture2D" path="{tex_path}" id="1_sheet"]\n\n'
        + "\n".join(sub_defs)
        + "\n[resource]\n"
        + f'animations = [{", ".join(anims)}]\n'
    )
    out_tres = CHAR_DIR / f"{char_id}_32x48_frames.tres"
    out_tres.write_text(content, encoding="utf-8")


def main() -> None:
    CHAR_DIR.mkdir(parents=True, exist_ok=True)
    for char_id, spec in SPECS.items():
        sheet = Image.new("RGBA", (32 * 8, 48 * 4), (0, 0, 0, 0))
        for row_i, d in enumerate(("down", "up", "left", "right")):
            for col_i in range(8):
                frame = draw_frame(spec, d, col_i)
                sheet.paste(frame, (col_i * 32, row_i * 48))
        out_png = CHAR_DIR / f"{char_id}_32x48.png"
        sheet.save(out_png, "PNG", optimize=True)
        write_sprite_frames_tres(char_id)
        print(f"Generated {out_png.relative_to(ROOT)} ({sheet.size[0]}x{sheet.size[1]}) + .tres")


if __name__ == "__main__":
    main()
