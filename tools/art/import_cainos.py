"""Import Cainos Pixel Art Top Down - Basic (32x32) tileset & props and harmonize town buildings."""

from __future__ import annotations

from argparse import ArgumentParser
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance

ROOT = Path(__file__).resolve().parents[2]
CAINOS: Path
LPC_PROPS = ROOT / "assets" / "third_party" / "lpc" / "props"
LPC_TILES = ROOT / "assets" / "third_party" / "lpc" / "tilesets" / "greenfield_lpc_tiles.png"
OUT_TILES = ROOT / "assets" / "third_party" / "cainos" / "tilesets"
OUT_PROPS = ROOT / "assets" / "third_party" / "cainos" / "props"


def crop32(im: Image.Image, gx: int, gy: int, gw: int = 1, gh: int = 1) -> Image.Image:
    return im.crop((gx * 32, gy * 32, (gx + gw) * 32, (gy + gh) * 32)).copy()


def harmonize_to_cainos(im: Image.Image, sat: float = 0.80, warm: tuple[float, float, float] = (1.03, 1.00, 0.91)) -> Image.Image:
    """Gently warm & desaturate auxiliary buildings/water so they blend seamlessly with Cainos's earthy olive-stone palette."""
    rgba = im.convert("RGBA")
    r, g, b, a = rgba.split()
    rgb = Image.merge("RGB", (r, g, b))
    rgb = ImageEnhance.Color(rgb).enhance(sat)
    rgb = ImageEnhance.Contrast(rgb).enhance(0.96)
    rr, gg, bb = rgb.split()
    rr = rr.point(lambda v: min(255, int(v * warm[0])))
    gg = gg.point(lambda v: min(255, int(v * warm[1])))
    bb = bb.point(lambda v: min(255, int(v * warm[2])))
    return Image.merge("RGBA", (rr, gg, bb, a))


def build_tileset() -> None:
    OUT_TILES.mkdir(parents=True, exist_ok=True)
    T = 32
    # 16 cols x 8 rows of 32x32 tiles (512x256):
    # Rows 0..3: WALKABLE (Cainos grass, wildflowers, mossy cobble roads, stone plaza, stairs, bridge water)
    # Rows 4..7: SOLID (Cainos 2.5D stone retaining walls + parapet + cellar windows, harmonized brook/pond, wheatfield, perimeter wall/hedges)
    sheet = Image.new("RGBA", (T * 16, T * 8), (0, 0, 0, 0))

    grass = Image.open(CAINOS / "TX Tileset Grass.png").convert("RGBA")
    stone = Image.open(CAINOS / "TX Tileset Stone Ground.png").convert("RGBA")
    wall = Image.open(CAINOS / "TX Tileset Wall.png").convert("RGBA")
    struct = Image.open(CAINOS / "TX Struct.png").convert("RGBA")
    lpc_t = Image.open(LPC_TILES).convert("RGBA")

    def put(cx: int, cy: int, tile: Image.Image) -> None:
        sheet.paste(tile, (cx * T, cy * T))

    # --- ROW 0 (WALKABLE): Cainos Sunlit Grass & Wildflowers (8 organic variants) + Mossy Cobble Paths ---
    put(0, 0, crop32(grass, 0, 0))
    put(1, 0, crop32(grass, 1, 1))
    put(2, 0, crop32(grass, 2, 2))
    put(3, 0, crop32(grass, 3, 3))
    put(4, 0, crop32(grass, 4, 1))   # Grass with tiny white flowers
    put(5, 0, crop32(grass, 6, 1))   # Grass with tiny gold flowers
    put(6, 0, crop32(grass, 5, 2))   # Grass with mixed wildflowers
    put(7, 0, crop32(grass, 5, 3))   # Grass with golden flowers
    # Mossy cracked cobble path tiles directly from Cainos TX Tileset Grass rows 4..6!
    put(8, 0, crop32(grass, 0, 4))   # Full cobble pavers A
    put(9, 0, crop32(grass, 1, 4))   # Full cobble pavers B (mossy)
    put(10, 0, crop32(grass, 0, 5))  # Weathered mossy cobble C
    put(11, 0, crop32(grass, 1, 5))  # Cracked grassy cobble D
    put(12, 0, crop32(grass, 4, 4))  # Horizontal cobble edge top-grass
    put(13, 0, crop32(grass, 4, 5))  # Horizontal cobble edge bottom-grass
    put(14, 0, crop32(grass, 2, 4))  # Vertical cobble edge left-grass
    put(15, 0, crop32(grass, 3, 4))  # Vertical cobble edge right-grass

    # --- ROW 1 (WALKABLE): Cainos Stone Plaza Ground & 2.5D Stone Terrace Stairs ---
    put(0, 1, crop32(stone, 1, 1))   # Smooth weathered stone plaza center
    put(1, 1, crop32(stone, 0, 0))   # Plaza NW beveled corner
    put(2, 1, crop32(stone, 1, 0))   # Plaza N edge
    put(3, 1, crop32(stone, 2, 0))   # Plaza NE beveled corner
    put(4, 1, crop32(stone, 0, 1))   # Plaza W edge
    put(5, 1, crop32(stone, 2, 1))   # Plaza E edge
    put(6, 1, crop32(stone, 0, 2))   # Plaza SW beveled corner
    put(7, 1, crop32(stone, 1, 2))   # Plaza S edge
    put(8, 1, crop32(stone, 2, 2))   # Plaza SE beveled corner
    put(9, 1, crop32(stone, 6, 1))   # Plaza recessed inlay stone tile
    # Cainos 2-tile-wide mossy stone stairs (TX Struct cols 1..2, rows 1..2 -> walkable!)
    put(10, 1, crop32(struct, 1, 1)) # Stairs upper-left
    put(11, 1, crop32(struct, 2, 1)) # Stairs upper-right
    put(12, 1, crop32(struct, 1, 2)) # Stairs lower-left
    put(13, 1, crop32(struct, 2, 2)) # Stairs lower-right
    # Walkable harmonized bridge water tile
    put(14, 1, harmonize_to_cainos(crop32(lpc_t, 0, 4), sat=0.72, warm=(0.95, 1.00, 0.94)))
    # Scattered stepping stones on grass
    put(15, 1, crop32(grass, 5, 4))

    # --- ROW 4 (SOLID): Cainos 2.5D Beveled Stone Terrace Retaining Walls! ---
    # TX Tileset Wall: (1..3, 6..7) = 2-tile-tall stone terrace wall; (6, 6..7) = cellar window wall
    g_base = crop32(grass, 0, 0)
    def over_grass(fg: Image.Image) -> Image.Image:
        c = g_base.copy()
        c.alpha_composite(fg)
        return c

    put(0, 4, over_grass(crop32(wall, 1, 6)))  # Terrace wall left upper
    put(1, 4, over_grass(crop32(wall, 2, 6)))  # Terrace wall mid upper
    put(2, 4, over_grass(crop32(wall, 3, 6)))  # Terrace wall right upper
    put(3, 4, over_grass(crop32(wall, 1, 7)))  # Terrace wall left lower
    put(4, 4, over_grass(crop32(wall, 2, 7)))  # Terrace wall mid lower
    put(5, 4, over_grass(crop32(wall, 3, 7)))  # Terrace wall right lower
    put(6, 4, over_grass(crop32(wall, 6, 6)))  # Terrace wall cellar-window upper
    put(7, 4, over_grass(crop32(wall, 6, 7)))  # Terrace wall cellar-window lower
    put(8, 4, over_grass(crop32(wall, 1, 1)))  # Stone parapet NW corner
    put(9, 4, over_grass(crop32(wall, 2, 1)))  # Stone parapet N horizontal cap
    put(10, 4, over_grass(crop32(wall, 3, 1))) # Stone parapet NE corner
    put(11, 4, over_grass(crop32(wall, 9, 2))) # Stone parapet vertical left
    put(12, 4, over_grass(crop32(wall, 10, 2)))# Stone parapet vertical right

    # --- ROW 5 (SOLID): Harmonized Brook Water + Shorelines + Warm Golden Wheatfield + Fence ---
    # Re-tint LPC 9-slice water shores so grass rim matches Cainos's olive meadow grass!
    for ci in range(10):
        wt = crop32(lpc_t, ci, 4)
        # Shift bright green shoreline grass toward Cainos warm olive-gold grass
        px = wt.load()
        for yy in range(T):
            for xx in range(T):
                r, g, b, a = px[xx, yy]
                if g > r + 15 and g > b + 15:
                    # Meadow grass pixel -> Cainos olive-gold (#7D8C2B)
                    lum = (0.3 * r + 0.59 * g + 0.11 * b) / 145.0
                    px[xx, yy] = (
                        min(255, int(124 * lum)),
                        min(255, int(138 * lum)),
                        min(255, int(44 * lum)),
                        a,
                    )
                else:
                    px[xx, yy] = (int(r * 0.88), int(g * 0.94), int(b * 0.86), a)
        put(ci, 5, wt)

    # Golden wheatfield harmonized to Cainos palette
    put(10, 5, harmonize_to_cainos(crop32(lpc_t, 6, 6), sat=0.82, warm=(1.02, 0.98, 0.85)))
    # Wooden fence on Cainos grass
    f_lpc = crop32(lpc_t, 0, 6)
    # Extract only fence wood pixels (non-green) onto Cainos grass!
    fence_c = g_base.copy()
    fpx = f_lpc.load()
    dpx = fence_c.load()
    for yy in range(T):
        for xx in range(T):
            r, g, b, a = fpx[xx, yy]
            if not (g > r + 14 and g > b + 14):
                dpx[xx, yy] = (min(255, int(r * 0.98)), min(255, int(g * 0.94)), min(255, int(b * 0.86)), 255)
    put(11, 5, fence_c)

    # Deep olive woodland floor border (solid perimeter underneath Cainos trees!)
    deep_grass = harmonize_to_cainos(g_base, sat=0.95, warm=(0.82, 0.84, 0.82))
    put(12, 5, deep_grass)

    out_png = OUT_TILES / "greenfield_cainos_tiles.png"
    sheet.save(out_png, "PNG", optimize=True)

    # Write Godot 4.8 TileSet (.tres): Rows 0..3 walkable, Rows 4..7 solid!
    lines = [
        '[gd_resource type="TileSet" load_steps=3 format=3]',
        '',
        '[ext_resource type="Texture2D" path="res://assets/third_party/cainos/tilesets/greenfield_cainos_tiles.png" id="1_tiles"]',
        '',
        '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_main"]',
        'texture = ExtResource("1_tiles")',
        'texture_region_size = Vector2i(32, 32)',
    ]
    for cy in range(8):
        for cx in range(16):
            lines.append(f'{cx}:{cy}/0 = 0')
            if cy >= 4:
                lines.append(f'{cx}:{cy}/0/physics_layer_0/polygon_0/points = PackedVector2Array(-16, -16, 16, -16, 16, 16, -16, 16)')
    lines.extend([
        '',
        '[resource]',
        'tile_size = Vector2i(32, 32)',
        'physics_layer_0/collision_layer = 1',
        'physics_layer_0/collision_mask = 0',
        'sources/0 = SubResource("TileSetAtlasSource_main")',
        '',
    ])
    (OUT_TILES / "greenfield_cainos_tileset.tres").write_text("\n".join(lines), encoding="utf-8")
    print("Built Cainos 32x32 tileset:", out_png.relative_to(ROOT))


def build_props() -> None:
    OUT_PROPS.mkdir(parents=True, exist_ok=True)
    plant = Image.open(CAINOS / "Extra/TX Plant with Shadow.png").convert("RGBA")
    props = Image.open(CAINOS / "Extra/TX Props with Shadow.png").convert("RGBA")
    struct = Image.open(CAINOS / "TX Struct.png").convert("RGBA")

    def save_p(name: str, im: Image.Image) -> None:
        out = OUT_PROPS / f"{name}.png"
        im.save(out, "PNG", optimize=True)
        print(f"  cainos prop {out.relative_to(ROOT)} ({im.size[0]}x{im.size[1]})")

    # 1. Authentic Cainos Painterly Trees & Shrubs with Feathered Cast Shadows!
    save_p("cainos_tree_1", plant.crop((16, 0, 144, 160)))
    save_p("cainos_tree_2", plant.crop((156, 0, 268, 160)))
    save_p("cainos_tree_3", plant.crop((284, 16, 388, 160)))
    save_p("cainos_bush_1", plant.crop((28, 188, 70, 224)))
    save_p("cainos_bush_2", plant.crop((152, 184, 200, 228)))
    save_p("cainos_bush_3", plant.crop((212, 180, 266, 232)))
    save_p("cainos_bush_4", plant.crop((344, 184, 392, 228)))

    # 2. Authentic Cainos Stone Landmarks, Well, Altar, Pillars, Benches, Barrels, Crates, Signpost!
    save_p("cainos_altar", props.crop((348, 262, 456, 354)))
    save_p("cainos_well", props.crop((414, 354, 478, 418)))
    save_p("cainos_bench", props.crop((288, 14, 352, 66)))
    save_p("cainos_pillar", props.crop((350, 164, 384, 246)))
    save_p("cainos_pillar_ruin", props.crop((414, 182, 448, 246)))
    save_p("cainos_lantern", props.crop((448, 106, 480, 164)))
    save_p("cainos_statue", props.crop((442, 12, 486, 102)))
    save_p("cainos_signpost", props.crop((96, 152, 130, 204)))
    save_p("cainos_barrel", props.crop((158, 152, 194, 200)))
    save_p("cainos_crate", props.crop((158, 8, 194, 72)))
    save_p("cainos_boulder", props.crop((0, 410, 66, 468)))
    save_p("cainos_archway", struct.crop((404, 22, 484, 98)))

    # Glowing Cyan Rune Monolith (Sol Empire Ancient Waystone!)
    mono = props.crop((220, 4, 256, 86)).copy()
    runes = props.crop((256, 4, 292, 86))
    mono.alpha_composite(runes, (-2, 0))
    save_p("cainos_monolith_rune", mono)

    # Uncle Ba's Pickle Jar: Authentic Cainos Earthenware Jar + Glowing Cyan Wind Seal on lid!
    jar = Image.new("RGBA", (40, 52), (0, 0, 0, 0))
    jar.alpha_composite(props.crop((160, 276, 192, 322)), (4, 6))
    jd = ImageDraw.Draw(jar)
    jd.ellipse([9, 8, 31, 20], fill=(78, 228, 218, 255), outline=(42, 34, 42, 255))
    jd.ellipse([13, 10, 27, 17], fill=(194, 255, 248, 255))
    jd.rectangle([17, 25, 23, 35], fill=(208, 66, 56, 255))
    save_p("cainos_pickle_jar_seal", jar)

    # 3. Color-Harmonized Town Buildings with Cainos's own closed arched medieval oak door!
    cainos_door = props.crop((32, 98, 64, 146))
    door_offsets = {
        "lpc_cottage_raine.png": (64, 126),
        "lpc_shed_uncle_ba.png": (48, 126),
        "lpc_inn_windbell.png": (80, 126),
        "lpc_windmill_tower.png": (48, 140),
    }
    for src_name, dst_name in [
        ("lpc_cottage_raine.png", "town_cottage_raine"),
        ("lpc_shed_uncle_ba.png", "town_shed_uncle_ba"),
        ("lpc_inn_windbell.png", "town_inn_windbell"),
        ("lpc_windmill_tower.png", "town_windmill_tower"),
        ("lpc_bridge_h.png", "town_bridge_h"),
        ("lpc_haystack.png", "town_haystack"),
        ("lpc_notice_board.png", "town_notice_board"),
    ]:
        im = Image.open(LPC_PROPS / src_name).convert("RGBA")
        im = harmonize_to_cainos(im, sat=0.78, warm=(1.03, 0.99, 0.89))
        if src_name in door_offsets:
            im.alpha_composite(cainos_door, door_offsets[src_name])
        save_p(dst_name, im)


def main() -> None:
    global CAINOS
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Source directory containing TX Tileset Grass.png")
    CAINOS = parser.parse_args().source.expanduser()
    required = CAINOS / "TX Tileset Grass.png"
    if not required.is_file():
        parser.error(f"Missing source file: {required}")
    build_tileset()
    build_props()


if __name__ == "__main__":
    main()
