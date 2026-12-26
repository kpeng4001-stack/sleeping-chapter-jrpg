#!/usr/bin/env python3
"""Generate crisp 16-bit pixel-art PNG assets for 《风信纪行：苍环大陆》."""

import json
import pathlib
import struct
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
MANIFEST_PATH = ROOT / "data" / "asset_manifest.json"


def _load_protected_paths() -> set[str]:
    if not MANIFEST_PATH.exists():
        return set()
    try:
        data = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        return {
            str(entry.get("path", "")).replace("\\", "/")
            for entry in data.get("assets", {}).values()
            if entry.get("protected", False)
        }
    except Exception:
        return set()


PROTECTED_PATHS = _load_protected_paths()


def hex_rgba(code: str, alpha: int = 255) -> tuple[int, int, int, int]:
    code = code.lstrip("#")
    return (int(code[0:2], 16), int(code[2:4], 16), int(code[4:6], 16), alpha)


def write_png(path: pathlib.Path, width: int, height: int, pixels: bytearray) -> None:
    rel = str(path.relative_to(ROOT)).replace("\\", "/")
    if rel in PROTECTED_PATHS and path.exists():
        print(f"[Protected] Skipping finalized asset: {rel}")
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + chunk(b"IEND", b"")
    )
    path.write_bytes(png)


class Canvas:
    def __init__(self, w: int, h: int, bg: tuple[int, int, int, int] = (0, 0, 0, 0)):
        self.w = w
        self.h = h
        self.buf = bytearray(w * h * 4)
        if bg[3] > 0:
            for y in range(h):
                for x in range(w):
                    self.px(x, y, bg)

    def px(self, x: int, y: int, c: tuple[int, int, int, int]) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            if c[3] == 255:
                self.buf[i : i + 4] = bytes(c)
            elif c[3] > 0:
                a = c[3] / 255.0
                inv = 1.0 - a
                self.buf[i] = int(c[0] * a + self.buf[i] * inv)
                self.buf[i + 1] = int(c[1] * a + self.buf[i + 1] * inv)
                self.buf[i + 2] = int(c[2] * a + self.buf[i + 2] * inv)
                self.buf[i + 3] = min(255, int(c[3] + self.buf[i + 3] * inv))

    def rect(self, x: int, y: int, w: int, h: int, c: tuple[int, int, int, int]) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, c)

    def box(self, x: int, y: int, w: int, h: int, fill: tuple[int, int, int, int], border: tuple[int, int, int, int]) -> None:
        self.rect(x, y, w, h, border)
        if w > 2 and h > 2:
            self.rect(x + 1, y + 1, w - 2, h - 2, fill)

    def blit_ascii(self, ox: int, oy: int, rows: list[str], pal: dict[str, tuple[int, int, int, int]]) -> None:
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch in pal:
                    self.px(ox + x, oy + y, pal[ch])

    def save(self, rel: str) -> None:
        write_png(ASSETS / rel, self.w, self.h, self.buf)


def generate_tileset() -> None:
    # 8 columns x 3 rows of 16x16 tiles = 128x48
    # Row 0 (Ground / walkable):
    # (0,0) wood_floor_a, (1,0) wood_floor_b, (2,0) grass_a, (3,0) grass_flowers,
    # (4,0) dirt_path, (5,0) cobble, (6,0) carpet_tile, (7,0) shadow_floor
    # Row 1 (Walls / solid - collision layer 1):
    # (0,1) attic_wall_top, (1,1) attic_wall_base, (2,1) wood_border, (3,1) stone_wall,
    # (4,1) plaster_wall, (5,1) wood_fence, (6,1) hedge_bush, (7,1) water_pond
    # Row 2 (Roofs / Overhead / Accents):
    # (0,2) red_roof_a, (1,2) red_roof_b, (2,2) roof_edge, (3,2) wheat_crop,
    # (4,2) door_mat, (5,2) sunlit_wood, (6,2) tree_canopy, (7,2) blank_dark
    c = Canvas(128, 48)
    T = 16

    def tile_wood(tx: int, ty: int, alt: bool, sunlit: bool = False) -> None:
        ox, oy = tx * T, ty * T
        a = hex_rgba("a6784b" if not alt else "9a6e43")
        b = hex_rgba("966a3f" if not alt else "8d6239")
        line = hex_rgba("785231")
        hi = hex_rgba("ba8a5a")
        for y in range(T):
            for x in range(T):
                col = a if (y // 8) % 2 == 0 else b
                if y % 8 == 0 or (x + (y // 8) * 8) % 16 == 0:
                    col = line
                elif y % 8 == 1:
                    col = hi
                c.px(ox + x, oy + y, col)
                if sunlit:
                    c.px(ox + x, oy + y, (255, 245, 200, 56))

    tile_wood(0, 0, False)
    tile_wood(1, 0, True)
    tile_wood(5, 2, False, sunlit=True)

    # (2,0) grass_a & (3,0) grass_flowers
    for tx, flowers in [(2, False), (3, True)]:
        ox, oy = tx * T, 0
        c.rect(ox, oy, T, T, hex_rgba("6ea354"))
        for x, y in [(2, 3), (7, 11), (12, 5), (4, 13), (13, 12)]:
            c.px(ox + x, oy + y, hex_rgba("5b8c44"))
            c.px(ox + x + 1, oy + y - 1, hex_rgba("82ba65"))
        if flowers:
            for fx, fy, fc in [(4, 5, "f5d75f"), (11, 9, "f598a6"), (8, 3, "fff6d6")]:
                c.px(ox + fx, oy + fy, hex_rgba(fc))
                c.px(ox + fx + 1, oy + fy, hex_rgba(fc))
                c.px(ox + fx, oy + fy + 1, hex_rgba("4a7536"))

    # (4,0) dirt_path
    ox, oy = 4 * T, 0
    c.rect(ox, oy, T, T, hex_rgba("c9a473"))
    for x, y in [(3, 2), (10, 6), (5, 12), (13, 11), (8, 9)]:
        c.px(ox + x, oy + y, hex_rgba("b08959"))
        c.px(ox + x + 1, oy + y, hex_rgba("d9b889"))

    # (5,0) cobble
    ox, oy = 5 * T, 0
    c.rect(ox, oy, T, T, hex_rgba("8e8982"))
    for rx, ry, rw, rh in [(1, 1, 6, 6), (8, 1, 7, 6), (1, 8, 8, 7), (10, 8, 5, 7)]:
        c.box(ox + rx, oy + ry, rw, rh, hex_rgba("aba69e"), hex_rgba("706b65"))
        c.px(ox + rx + 1, oy + ry + 1, hex_rgba("c2bdb5"))

    # (6,0) carpet_tile
    ox, oy = 6 * T, 0
    c.rect(ox, oy, T, T, hex_rgba("b34747"))
    for y in range(T):
        for x in range(T):
            if x % 8 == 0 or y % 8 == 0:
                c.px(ox + x, oy + y, hex_rgba("3c527a"))
            elif (x + y) % 4 == 0:
                c.px(ox + x, oy + y, hex_rgba("c95b55"))

    # (7,0) shadow_floor (dark wood edge under wall)
    tile_wood(7, 0, False)
    c.rect(7 * T, 0, T, 4, (20, 14, 10, 80))

    # Row 1: Solid walls
    # (0,1) attic_wall_top
    ox, oy = 0, T
    c.rect(ox, oy, T, T, hex_rgba("d9c7aa"))
    for x in range(0, T, 8):
        c.rect(ox + x, oy, 1, T, hex_rgba("c8b392"))
    c.rect(ox, oy, T, 3, hex_rgba("5e402b"))

    # (1,1) attic_wall_base
    ox, oy = T, T
    c.rect(ox, oy, T, T, hex_rgba("d9c7aa"))
    for x in range(0, T, 8):
        c.rect(ox + x, oy, 1, T - 5, hex_rgba("c8b392"))
    c.rect(ox, oy + 11, T, 4, hex_rgba("704d34"))
    c.rect(ox, oy + 15, T, 1, hex_rgba("4a3121"))

    # (2,1) wood_border
    c.box(2 * T, T, T, T, hex_rgba("3d2a22"), hex_rgba("211715"))

    # (3,1) stone_wall
    ox, oy = 3 * T, T
    c.rect(ox, oy, T, T, hex_rgba("636873"))
    for rx, ry, rw, rh in [(0, 0, 8, 8), (8, 0, 8, 8), (0, 8, 5, 8), (5, 8, 11, 8)]:
        c.box(ox + rx, oy + ry, rw, rh, hex_rgba("868c99"), hex_rgba("4b4f59"))

    # (4,1) plaster_wall (outdoor house front)
    ox, oy = 4 * T, T
    c.rect(ox, oy, T, T, hex_rgba("ebe2cf"))
    c.rect(ox, oy, 2, T, hex_rgba("785235"))
    c.rect(ox + 14, oy, 2, T, hex_rgba("785235"))
    c.rect(ox, oy + 12, T, 4, hex_rgba("8c857b"))

    # (5,1) wood_fence
    ox, oy = 5 * T, T
    c.rect(ox, oy, T, T, hex_rgba("6ea354"))
    c.box(ox + 1, oy + 3, 4, 12, hex_rgba("9c6c44"), hex_rgba("4a301e"))
    c.box(ox + 11, oy + 3, 4, 12, hex_rgba("9c6c44"), hex_rgba("4a301e"))
    c.box(ox, oy + 5, T, 3, hex_rgba("b38156"), hex_rgba("4a301e"))
    c.box(ox, oy + 10, T, 3, hex_rgba("b38156"), hex_rgba("4a301e"))

    # (6,1) hedge_bush
    ox, oy = 6 * T, T
    c.rect(ox, oy, T, T, hex_rgba("5b8c44"))
    c.box(ox + 1, oy + 2, 14, 13, hex_rgba("3b753b"), hex_rgba("224a26"))
    c.rect(ox + 3, oy + 4, 4, 4, hex_rgba("559c4d"))
    c.rect(ox + 9, oy + 5, 4, 3, hex_rgba("559c4d"))

    # (7,1) water_pond
    ox, oy = 7 * T, T
    c.rect(ox, oy, T, T, hex_rgba("3c87b8"))
    c.rect(ox + 2, oy + 4, 5, 1, hex_rgba("8cd2f5"))
    c.rect(ox + 9, oy + 10, 4, 1, hex_rgba("8cd2f5"))

    # Row 2: Roofs & Accents
    for tx, col_a, col_b in [(0, "b84b3e", "9e3b30"), (1, "c9594b", "a84034")]:
        ox, oy = tx * T, 2 * T
        c.rect(ox, oy, T, T, hex_rgba(col_a))
        for y in range(0, T, 4):
            c.rect(ox, oy + y, T, 1, hex_rgba(col_b))
            for x in range((y // 4) % 2 * 4, T, 8):
                c.rect(ox + x, oy + y, 1, 4, hex_rgba(col_b))

    # (2,2) roof_edge
    ox, oy = 2 * T, 2 * T
    c.rect(ox, oy, T, 12, hex_rgba("9e3b30"))
    c.rect(ox, oy + 11, T, 3, hex_rgba("6e261f"))
    c.rect(ox, oy + 14, T, 2, (20, 15, 15, 110))

    # (3,2) wheat_crop
    ox, oy = 3 * T, 2 * T
    c.rect(ox, oy, T, T, hex_rgba("708f46"))
    for sx in [2, 6, 10, 14]:
        c.rect(ox + sx, oy + 3, 2, 11, hex_rgba("e0b84c"))
        c.rect(ox + sx - 1, oy + 2, 2, 4, hex_rgba("f5d773"))

    # (4,2) door_mat
    tile_wood(4, 2, False)
    c.box(4 * T + 2, 2 * T + 4, 12, 8, hex_rgba("c9a26b"), hex_rgba("634329"))

    # (6,2) tree_canopy
    ox, oy = 6 * T, 2 * T
    c.box(ox + 1, oy + 1, 14, 14, hex_rgba("3a783d"), hex_rgba("1f4725"))
    c.rect(ox + 3, oy + 3, 5, 4, hex_rgba("5ea655"))
    c.rect(ox + 8, oy + 6, 4, 4, hex_rgba("4d8f4a"))

    # (7,2) blank_dark
    c.rect(7 * T, 2 * T, T, T, hex_rgba("151824"))

    c.save("tilesets/greenfield_tiles.png")


def generate_character_sheet(
    rel_path: str,
    hair_dark: str,
    hair_light: str,
    cloak: str,
    cloak_hi: str,
    shirt: str,
    pants: str,
    accent: str,
) -> None:
    # 3 frames (idle, walk_a, walk_b) x 4 directions (down, up, left, right)
    # Each frame is 16x24 => sheet size 48x96
    c = Canvas(48, 96)
    pal = {
        "K": hex_rgba("1a1b26"),
        "H": hex_rgba(hair_dark),
        "h": hex_rgba(hair_light),
        "S": hex_rgba("f7d2ab"),
        "s": hex_rgba("dfb086"),
        "E": hex_rgba("1c2033"),
        "C": hex_rgba(cloak),
        "c": hex_rgba(cloak_hi),
        "W": hex_rgba(shirt),
        "P": hex_rgba(pants),
        "O": hex_rgba("5e3d28"),
        "A": hex_rgba(accent),
    }

    dirs = ["down", "up", "left", "right"]
    for row_idx, d in enumerate(dirs):
        for col_idx in range(3):
            ox, oy = col_idx * 16, row_idx * 24
            bob = -1 if col_idx in (1, 2) else 0
            # Soft shadow under feet
            c.rect(ox + 4, oy + 21, 8, 2, (15, 15, 25, 90))

            if d == "down":
                rows = [
                    "....KKKKKKKK....",
                    "...KHHhhhhHHK...",
                    "..KHHhHHHHhHHK..",
                    "..KHAAAAAAAAHK..",
                    "..KHSSSSSSSSHK..",
                    "..KHSEsSSsESHK..",
                    "..KHSSSSSSSSHK..",
                    "...KSSssssSSK...",
                    "...KCCWAAWCCK...",
                    "..KCCcWWWWcCCK..",
                    "..KCCcWWWWcCCK..",
                    "..KSKCCWWCCKSK..",
                    "..KSKCCCCCCKSK..",
                    "...KKPPPPPPKK...",
                    "....KPPKKPPK....",
                    "....KPPKKPPK....",
                    "....KOOKKOOK....",
                    ".....KK..KK.....",
                ]
                if col_idx == 1:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "...KOOK..KPPK..."
                    rows[16] = "....KK....KOOK.."
                elif col_idx == 2:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "...KPPK..KOOK..."
                    rows[16] = "..KOOK....KK...."
            elif d == "up":
                rows = [
                    "....KKKKKKKK....",
                    "...KHHHHHHHHK...",
                    "..KHHhhHHhhHHK..",
                    "..KHHHHHHHHHHK..",
                    "..KHHHHHHHHHHK..",
                    "..KHHHHHHHHHHK..",
                    "..KHHHHHHHHHHK..",
                    "...KAAAAAAAAK...",
                    "...KCCCCCCCCK...",
                    "..KCCcCCCCcCCK..",
                    "..KCCcCCCCcCCK..",
                    "..KSKCCCCCCKSK..",
                    "..KSKCCCCCCKSK..",
                    "...KKPPPPPPKK...",
                    "....KPPKKPPK....",
                    "....KPPKKPPK....",
                    "....KOOKKOOK....",
                    ".....KK..KK.....",
                ]
                if col_idx == 1:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "...KOOK..KPPK..."
                    rows[16] = "....KK....KOOK.."
                elif col_idx == 2:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "...KPPK..KOOK..."
                    rows[16] = "..KOOK....KK...."
            elif d == "left":
                rows = [
                    "....KKKKKKKK....",
                    "...KHHhhhHHHK...",
                    "..KHHhHHHHHHHK..",
                    "..KAAAHHHHHHHK..",
                    "..KSSSHHHHHHHK..",
                    "..KESSsHHHHHHK..",
                    "..KSSSSHHHHHHK..",
                    "...KSSSHHHHHK...",
                    "....KCCWWCCK....",
                    "...KCCcWWCCCk..." if False else "...KCCcWWCCCK...",
                    "...KCCcWWCCCK...",
                    "....KSSCCCCK....",
                    "....KCCCCCCK....",
                    "....KPPPPPPK....",
                    "....KPPKKPPK....",
                    "....KPPKKPPK....",
                    "....KOOKKOOK....",
                    ".....KK..KK.....",
                ]
                if col_idx == 1:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "...KOOK...KPPK.."
                    rows[16] = "....KK....KOOK.."
                elif col_idx == 2:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "..KPPK...KOOK..."
                    rows[16] = "..KOOK....KK...."
            else:
                rows = [
                    "....KKKKKKKK....",
                    "...KHHHhhhHHK...",
                    "..KHHHHHHHhHHK..",
                    "..KHHHHHHHAAAK..",
                    "..KHHHHHHHSSSK..",
                    "..KHHHHHHsSSEK..",
                    "..KHHHHHHSSSSK..",
                    "...KHHHHHSSSK...",
                    "....KCCWWCCK....",
                    "...KCCCWWcCCK...",
                    "...KCCCWWcCCK...",
                    "....KCCCCSSK....",
                    "....KCCCCCCK....",
                    "....KPPPPPPK....",
                    "....KPPKKPPK....",
                    "....KPPKKPPK....",
                    "....KOOKKOOK....",
                    ".....KK..KK.....",
                ]
                if col_idx == 1:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "..KPPK...KOOK..."
                    rows[16] = "..KOOK....KK...."
                elif col_idx == 2:
                    rows[14] = "...KPPK..KPPK..."
                    rows[15] = "...KOOK...KPPK.."
                    rows[16] = "....KK....KOOK.."

            c.blit_ascii(ox, oy + 4 + bob, rows, pal)

    c.save(rel_path)


def generate_portrait(
    rel_path: str,
    bg: str,
    hair: str,
    hair_hi: str,
    outfit: str,
    accent: str,
    skin: str = "f7d2ab",
    emblem: str = "compass",
) -> None:
    # 64x64 crisp pixel portrait
    c = Canvas(64, 64, hex_rgba(bg))
    c.box(0, 0, 64, 64, hex_rgba(bg), hex_rgba("e3c274"))
    c.box(2, 2, 60, 60, hex_rgba(bg), hex_rgba("22273b"))
    # Shoulders
    c.box(10, 44, 44, 18, hex_rgba(outfit), hex_rgba("1a1b26"))
    c.rect(24, 46, 16, 14, hex_rgba(accent))
    # Neck & head
    c.rect(26, 38, 12, 8, hex_rgba("dfb086"))
    c.box(16, 12, 32, 30, hex_rgba(skin), hex_rgba("1a1b26"))
    # Hair
    c.box(14, 8, 36, 12, hex_rgba(hair), hex_rgba("1a1b26"))
    c.rect(14, 14, 5, 16, hex_rgba(hair))
    c.rect(45, 14, 5, 16, hex_rgba(hair))
    c.rect(18, 10, 20, 4, hex_rgba(hair_hi))
    # Eyes & smile
    c.rect(22, 24, 4, 6, hex_rgba("1c2033"))
    c.rect(38, 24, 4, 6, hex_rgba("1c2033"))
    c.px(23, 25, hex_rgba("ffffff"))
    c.px(39, 25, hex_rgba("ffffff"))
    c.rect(27, 34, 10, 2, hex_rgba("a85c4c"))
    # Emblem accent
    if emblem == "goggles":
        c.box(18, 13, 11, 6, hex_rgba("78c9e8"), hex_rgba("755131"))
        c.box(35, 13, 11, 6, hex_rgba("78c9e8"), hex_rgba("755131"))
    elif emblem == "chili":
        c.box(46, 46, 10, 12, hex_rgba("d9453a"), hex_rgba("1a1b26"))
    elif emblem == "plume":
        c.box(44, 6, 10, 14, hex_rgba("fff6e0"), hex_rgba("c9a242"))
    elif emblem == "hat":
        c.box(10, 6, 44, 7, hex_rgba("c99e57"), hex_rgba("5c4120"))
    c.save(rel_path)


def generate_props() -> None:
    k = hex_rgba("1d1924")

    # 1. bed.png (24x32)
    c = Canvas(24, 32)
    c.box(0, 0, 24, 32, hex_rgba("f2efe6"), k)
    c.rect(1, 1, 22, 4, hex_rgba("6e452c"))
    c.rect(1, 28, 22, 3, hex_rgba("6e452c"))
    c.box(4, 6, 16, 6, hex_rgba("fff8eb"), hex_rgba("c9bfb0"))
    c.rect(2, 13, 20, 15, hex_rgba("3c7863"))
    for x in range(2, 22, 4):
        c.rect(x, 14, 1, 13, hex_rgba("529c82"))
    c.save("sprites/props/bed.png")

    # 2. drafting_desk.png (32x20)
    c = Canvas(32, 20)
    c.box(0, 0, 32, 15, hex_rgba("9a6a44"), k)
    c.rect(1, 10, 30, 4, hex_rgba("724b2e"))
    c.box(1, 14, 5, 6, hex_rgba("593822"), k)
    c.box(26, 14, 5, 6, hex_rgba("593822"), k)
    c.box(6, 2, 15, 7, hex_rgba("f5ead0"), hex_rgba("b5a076"))
    c.rect(9, 4, 8, 1, hex_rgba("3b6e52"))
    c.rect(10, 6, 6, 1, hex_rgba("4a75a8"))
    c.box(23, 3, 5, 5, hex_rgba("2e3b5c"), k)
    c.save("sprites/props/drafting_desk.png")

    # 3. compass_table.png (16x16)
    c = Canvas(16, 16)
    c.box(1, 6, 14, 10, hex_rgba("784d30"), k)
    c.box(3, 1, 10, 8, hex_rgba("d9b24c"), k)
    c.rect(5, 3, 6, 4, hex_rgba("243b59"))
    c.rect(7, 3, 2, 4, hex_rgba("78f0d8"))
    c.save("sprites/props/compass_table.png")

    # 4. bookshelf.png (28x28)
    c = Canvas(28, 28)
    c.box(0, 0, 28, 28, hex_rgba("6e472b"), k)
    colors = ["d6534b", "4b82c9", "5ca864", "e3b34c", "9b66b8", "e0ddd1"]
    for row_i, sy in enumerate([3, 11, 19]):
        c.rect(3, sy, 22, 6, hex_rgba("3b271a"))
        for slot in range(7):
            bc = hex_rgba(colors[(slot * 3 + row_i) % len(colors)])
            c.rect(3 + slot * 3, sy + (slot % 2), 2, 6 - (slot % 2), bc)
    c.save("sprites/props/bookshelf.png")

    # 5. window_attic.png (32x24)
    c = Canvas(32, 24)
    c.box(0, 0, 32, 24, hex_rgba("7d5235"), k)
    c.rect(3, 3, 26, 18, hex_rgba("78c2f5"))
    c.rect(3, 12, 26, 9, hex_rgba("bae6ff"))
    c.rect(8, 6, 6, 3, hex_rgba("ffffff"))
    c.rect(19, 13, 6, 2, hex_rgba("ffffff"))
    c.rect(15, 2, 2, 20, hex_rgba("7d5235"))
    c.rect(2, 11, 28, 2, hex_rgba("7d5235"))
    c.save("sprites/props/window_attic.png")

    # 6. map_poster.png (20x18)
    c = Canvas(20, 18)
    c.box(0, 0, 20, 18, hex_rgba("f0e0ba"), k)
    c.box(4, 4, 12, 10, hex_rgba("5291bf"), hex_rgba("759e54"))
    c.rect(9, 8, 2, 2, hex_rgba("f5d256"))
    c.save("sprites/props/map_poster.png")

    # 7. wardrobe.png (24x30)
    c = Canvas(24, 30)
    c.box(0, 0, 24, 30, hex_rgba("694228"), k)
    c.box(3, 4, 8, 22, hex_rgba("573520"), hex_rgba("825536"))
    c.box(13, 4, 8, 22, hex_rgba("573520"), hex_rgba("825536"))
    c.px(9, 15, hex_rgba("f0c654"))
    c.px(14, 15, hex_rgba("f0c654"))
    c.save("sprites/props/wardrobe.png")

    # 8. stairs_down.png (24x16)
    c = Canvas(24, 16)
    c.box(0, 0, 24, 16, hex_rgba("6e472b"), k)
    for step in range(4):
        col = hex_rgba("a8784e") if step % 2 == 0 else hex_rgba("875d3b")
        c.rect(2, 2 + step * 3, 20, 3, col)
    c.save("sprites/props/stairs_down.png")

    # 9. pickle_jar.png (20x22) - iconic glowing Green Wind Seal on ceramic pickle jar!
    c = Canvas(20, 22)
    c.box(3, 6, 14, 15, hex_rgba("96583b"), k)
    c.rect(5, 8, 3, 10, hex_rgba("b57251"))
    c.box(4, 4, 12, 4, hex_rgba("78422a"), k)
    # Red paper label on jar
    c.rect(8, 11, 5, 6, hex_rgba("d9453a"))
    c.rect(10, 12, 1, 4, hex_rgba("2b1919"))
    # Glowing Green Wind Seal resting on lid!
    c.box(5, 0, 10, 6, hex_rgba("67e8c3"), hex_rgba("267a69"))
    c.rect(7, 2, 6, 2, hex_rgba("d6fff2"))
    c.save("sprites/props/pickle_jar.png")

    # 10. cat_dough.png (20x16) - chubby orange cat Dough
    c = Canvas(20, 16)
    pal = {
        "K": k,
        "O": hex_rgba("e8913a"),
        "o": hex_rgba("f7b55c"),
        "d": hex_rgba("b86425"),
        "W": hex_rgba("fff4de"),
        "P": hex_rgba("f299a8"),
    }
    rows = [
        "....................",
        ".....KK....KK.......",
        "....KooKKKKooK......",
        "...KoooOOOOoooK.....",
        "..KooOKooooKOooK....",
        "..KooOoPWWOoOooK....",
        "..KooooooooooooK....",
        ".KooOOdOOdOOooooK...",
        ".KooooooooooooooK...",
        ".KooOdOOOOdOooooK...",
        "..KooooooooooooK....",
        "..KOOooooooooOOK....",
        "...KKKKKKKKKKKK.....",
        "....................",
        "....................",
        "....................",
    ]
    c.blit_ascii(0, 1, rows, pal)
    c.save("sprites/props/cat_dough.png")

    # 11. notice_board.png (28x24)
    c = Canvas(28, 24)
    c.box(4, 16, 4, 8, hex_rgba("6e472b"), k)
    c.box(20, 16, 4, 8, hex_rgba("6e472b"), k)
    c.box(0, 0, 28, 18, hex_rgba("9c6c44"), k)
    c.box(3, 3, 7, 8, hex_rgba("f7f0dc"), hex_rgba("b5a88d"))
    c.box(11, 2, 7, 9, hex_rgba("f7e4b5"), hex_rgba("b59f6e"))
    c.box(19, 4, 6, 8, hex_rgba("f5d7d5"), hex_rgba("b88886"))
    c.save("sprites/props/notice_board.png")

    # 12. windmill.png (40x48)
    c = Canvas(40, 48)
    c.box(11, 14, 18, 32, hex_rgba("ebe2cf"), k)
    c.box(9, 10, 22, 8, hex_rgba("b84b3e"), k)
    c.box(16, 34, 8, 12, hex_rgba("70492d"), k)
    # Four wooden sails
    c.box(18, 0, 4, 34, hex_rgba("d9b882"), hex_rgba("6e4a2c"))
    c.box(3, 15, 34, 4, hex_rgba("d9b882"), hex_rgba("6e4a2c"))
    c.box(17, 14, 6, 6, hex_rgba("8c5c38"), k)
    c.save("sprites/props/windmill.png")

    # 13. haystack.png (24x18) - with Roland's white boots sticking out option!
    c = Canvas(24, 18)
    c.box(2, 4, 20, 13, hex_rgba("e3be56"), hex_rgba("8c6923"))
    c.rect(5, 6, 14, 3, hex_rgba("f5d77a"))
    for x, y in [(6, 10), (12, 12), (17, 9), (9, 14)]:
        c.rect(x, y, 3, 1, hex_rgba("b58c31"))
    c.save("sprites/props/haystack.png")

    # 14. well.png (24x24)
    c = Canvas(24, 24)
    c.box(3, 11, 18, 12, hex_rgba("868c99"), k)
    c.rect(6, 12, 12, 4, hex_rgba("3c87b8"))
    c.box(4, 3, 3, 10, hex_rgba("754d30"), k)
    c.box(17, 3, 3, 10, hex_rgba("754d30"), k)
    c.box(1, 0, 22, 6, hex_rgba("b84b3e"), k)
    c.save("sprites/props/well.png")

    # 15. mailbox.png (14x20)
    c = Canvas(14, 20)
    c.box(5, 9, 4, 11, hex_rgba("70492d"), k)
    c.box(2, 2, 10, 8, hex_rgba("4473b8"), k)
    c.rect(4, 4, 6, 2, hex_rgba("fff4d6"))
    c.rect(11, 3, 2, 4, hex_rgba("d9453a"))
    c.save("sprites/props/mailbox.png")

    # 16. door_house.png (20x22)
    c = Canvas(20, 22)
    c.box(0, 0, 20, 22, hex_rgba("784d30"), k)
    c.box(3, 3, 14, 17, hex_rgba("9c6a43"), hex_rgba("52321e"))
    c.rect(14, 11, 2, 2, hex_rgba("f5cc58"))
    c.save("sprites/props/door_house.png")

    # 17. indicator_new.png & indicator_done.png (12x10)
    for fname, bg_col, mark_col in [
        ("sprites/props/indicator_new.png", "f6c84c", "1a1b26"),
        ("sprites/props/indicator_done.png", "eef6ff", "54b878"),
    ]:
        ic = Canvas(12, 10)
        ic.box(1, 0, 10, 8, hex_rgba(bg_col), k)
        ic.rect(5, 8, 2, 2, k)
        if "new" in fname:
            ic.rect(5, 2, 2, 3, hex_rgba(mark_col))
            ic.rect(5, 6, 2, 1, hex_rgba(mark_col))
        else:
            ic.rect(3, 4, 2, 2, hex_rgba(mark_col))
            ic.rect(7, 4, 2, 2, hex_rgba(mark_col))
        ic.save(fname)


def main() -> None:
    generate_tileset()
    # Protagonists & NPCs (16x24 sprite sheets)
    generate_character_sheet(
        "sprites/characters/raine.png",
        hair_dark="734d34", hair_light="9e6c4b",
        cloak="2f6b53", cloak_hi="478f71",
        shirt="f2ead8", pants="3b4659", accent="d9a84e",
    )
    generate_character_sheet(
        "sprites/characters/hilda.png",
        hair_dark="993d2e", hair_light="c75742",
        cloak="b85f32", cloak_hi="d97d4c",
        shirt="fff5e6", pants="473936", accent="d9382e",
    )
    generate_character_sheet(
        "sprites/characters/uncle_ba.png",
        hair_dark="8c8c94", hair_light="b8b8c2",
        cloak="7a5b3e", cloak_hi="9c7754",
        shirt="e6dec8", pants="4d463f", accent="c49a52",
    )
    generate_character_sheet(
        "sprites/characters/roland.png",
        hair_dark="d4a73d", hair_light="f5cf67",
        cloak="e8eef7", cloak_hi="ffffff",
        shirt="446cb3", pants="374566", accent="e8b948",
    )

    generate_props()
    print("Generated base tileset, character walk sheets, and props cleanly!")


if __name__ == "__main__":
    main()
