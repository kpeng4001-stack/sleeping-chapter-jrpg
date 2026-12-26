"""Build authentic ElizaWy LPC Revised (OGA-BY 3.0) 32x32 tileset."""

from __future__ import annotations

from argparse import ArgumentParser
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LPC: Path
OUT_TILES = ROOT / "assets" / "third_party" / "lpc" / "tilesets"


def crop_grid(im: Image.Image, gx: int, gy: int, gw: int = 1, gh: int = 1, cell: int = 32) -> Image.Image:
    return im.crop((gx * cell, gy * cell, (gx + gw) * cell, (gy + gh) * cell)).copy()


def load_lpc(rel: str) -> Image.Image:
    return Image.open(LPC / rel).convert("RGBA")


def build_tileset() -> None:
    OUT_TILES.mkdir(parents=True, exist_ok=True)
    T = 32
    # 16 cols x 8 rows of 32x32 artisan LPC tiles (512x256)
    # Rows 0..3: WALKABLE (grass, wildflowers, dirt + 9-slice grass edges, plaza stone, stairs, hardwood floors)
    # Rows 4..7: SOLID (water + 9-slice shore edges, 2.5D earthen cliffs, fences, forest canopy, indoor walls)
    sheet = Image.new("RGBA", (T * 16, T * 8), (0, 0, 0, 0))

    terrain = load_lpc("Terrain/terrain_spring.png")
    cliff = load_lpc("Terrain/cliff_spring.png")
    trees = load_lpc("Terrain/trees_spring.png")
    wild = load_lpc("Terrain/wildflowers_spring.png")
    plants = load_lpc("Terrain/plants_spring.png")
    tile_a = load_lpc("Structure/Floor/Tile A.png")
    herring = load_lpc("Structure/Floor/Herringbone A.png")
    subfloor = load_lpc("Structure/Floor/Subfloor.png")
    panel_w = load_lpc("Structure/Walls/Half-Wall Paneling A.png")
    brick_w = load_lpc("Structure/Walls/Brick Wall A.png")
    fence_a = load_lpc("Structure/Fences/Plain Fence A.png")
    steps_a = load_lpc("Structure/Stairs/Short Steps A.png")
    hay = load_lpc("Objects/Small Items/Hay & Straw.png")

    def put(cx: int, cy: int, im: Image.Image) -> None:
        sheet.paste(im.resize((T, T), Image.Resampling.NEAREST) if im.size != (T, T) else im, (cx * T, cy * T))

    # --- ROW 0: Walkable Grass, Wildflowers & Plain Dirt ---
    g0 = crop_grid(terrain, 3, 1)
    g1 = crop_grid(terrain, 4, 1)
    g2 = crop_grid(terrain, 5, 1)
    g3 = crop_grid(terrain, 4, 2)
    # Grass + wildflowers overlay
    gf1 = g1.copy()
    gf1.alpha_composite(wild.crop((0, 0, 16, 16)), (4, 6))
    gf1.alpha_composite(wild.crop((32, 16, 48, 32)), (14, 14))
    gf2 = g2.copy()
    gf2.alpha_composite(wild.crop((48, 0, 64, 16)), (12, 4))
    gf2.alpha_composite(wild.crop((16, 32, 32, 48)), (3, 15))
    d0 = crop_grid(terrain, 3, 3)
    d1 = crop_grid(terrain, 4, 3)
    d2 = crop_grid(terrain, 5, 4)

    put(0, 0, g0)
    put(1, 0, g1)
    put(2, 0, g2)
    put(3, 0, g3)
    put(4, 0, gf1)
    put(5, 0, gf2)
    put(6, 0, d0)
    put(7, 0, d1)
    put(8, 0, d2)

    # Organic Grass-over-Dirt transitions directly from terrain_spring cols 6..8, rows 0..2!
    # Look at grid_terrain.png: (6..8, 0..2) has a grass ring around a center hole over dirt.
    # Let's ALSO use cols 0..2, rows 0..2 (grass island on transparent!) composited on dirt!
    # Wait: (6,0)=NW dirt-outside/grass-inside, (7,0)=N dirt/S grass, (8,0)=NE, (6,1)=W dirt/E grass, (8,1)=E dirt/W grass, (7,2)=S dirt/N grass!
    # Even cleaner: for a dirt road surrounded by grass, we want grass on the OUTSIDE edges and dirt on the INSIDE:
    # From terrain_spring (6..8, 0..2) the dirt is on the outer ring, and (0..2, 0..2) is a grass patch on transparent!
    # So putting dirt underneath + cropping edges of (0..2, 0..2) gives TRUE artisan grass-tuft borders on any side!
    # Better yet: look at terrain_spring (6..8, 3..4) -> wait: (6,3)-(7,4) is a 2x2 dirt patch inside grass!
    # Let's extract exact directional grass-fringe overlays from (6..8, 0..2) where grass meets dirt cleanly:
    # (7,2) = grass TOP, dirt BOTTOM -> top edge of a horizontal dirt road!
    # (7,0) = dirt TOP, grass BOTTOM -> bottom edge of a horizontal dirt road!
    # (8,1) = grass LEFT, dirt RIGHT -> left edge of a vertical dirt road!
    # (6,1) = dirt LEFT, grass RIGHT -> right edge of a vertical dirt road!
    # Corners: (8,2)=grass NW corner, (6,2)=grass NE corner, (8,0)=grass SW corner, (6,0)=grass SE corner!
    put(9, 0, crop_grid(terrain, 7, 2))   # Dirt road TOP grass edge
    put(10, 0, crop_grid(terrain, 7, 0))  # Dirt road BOTTOM grass edge
    put(11, 0, crop_grid(terrain, 8, 1))  # Dirt road LEFT grass edge
    put(12, 0, crop_grid(terrain, 6, 1))  # Dirt road RIGHT grass edge
    put(13, 0, crop_grid(terrain, 8, 2))  # Dirt road NW inner grass corner
    put(14, 0, crop_grid(terrain, 6, 2))  # Dirt road NE inner grass corner
    put(15, 0, crop_grid(terrain, 8, 0))  # Dirt road SW inner grass corner

    # --- ROW 1: More Walkable Paths, Plaza Limestone, Stairs, Cobble & Indoor Floors ---
    put(0, 1, crop_grid(terrain, 6, 0))   # Dirt road SE inner grass corner
    # Sandy cobble transition (terrain_spring 9..11, 0..2)
    put(1, 1, crop_grid(terrain, 10, 1))  # Warm sandstone cobble center
    put(2, 1, crop_grid(terrain, 9, 1))   # Cobble edge W
    put(3, 1, crop_grid(terrain, 11, 1))  # Cobble edge E
    # Plaza Stone tiles from Structure/Floor/Tile A.png (warm limestone col 0, cool slate col 1)
    put(4, 1, crop_grid(tile_a, 0, 0))    # Warm limestone plaza A
    put(5, 1, crop_grid(tile_a, 0, 1))    # Warm limestone plaza B
    put(6, 1, crop_grid(tile_a, 0, 2))    # Warm limestone plaza C (beveled)
    put(7, 1, crop_grid(tile_a, 1, 0))    # Subtle slate plaza border
    # Cliff Stairs (walkable!) directly from cliff_spring (12..13, 9..11) + stone Short Steps A!
    put(8, 1, crop_grid(cliff, 12, 9))    # Carved wooden cliff stairs upper
    put(9, 1, crop_grid(cliff, 12, 11))   # Carved wooden cliff stairs base (with grass lip!)
    put(10, 1, crop_grid(steps_a, 0, 1))  # Stone steps
    # Indoor Floors from Structure/Floor/Herringbone A.png & Subfloor.png
    wood_fl = crop_grid(herring, 2, 0)    # Warm golden-oak herringbone parquet!
    wood_fl2 = crop_grid(herring, 2, 1)
    wood_sun = wood_fl.copy()
    wood_sun.alpha_composite(Image.new("RGBA", (T, T), (255, 232, 152, 58)))
    put(11, 1, wood_fl)
    put(12, 1, wood_fl2)
    put(13, 1, wood_sun)
    put(14, 1, crop_grid(subfloor, 2, 0)) # Rustic plank floor
    # Walkable Bridge Plank center (for player walking over brook under arched bridge sprite)
    put(15, 1, crop_grid(terrain, 1, 11)) # Water under bridge (walkable bridge tile!)

    # --- ROW 2: Golden Wheat / Hayfield Walkable Accent & Tall Grass ---
    put(0, 2, g0)
    # Soft garden mulch / stone border
    put(1, 2, crop_grid(terrain, 10, 3))  # Pebbled courtyard stone
    put(2, 2, crop_grid(terrain, 10, 6))  # Warm golden sand path

    # --- ROW 4 (SOLID): Authentic LPC Water + 9-Slice Organic Shoreline! ---
    # Look at grid_terrain.png rows 10..12, cols 0..2:
    # (1,11)=deep pond water, (1,10)=N grassy shore, (1,12)=S grassy shore,
    # (0,11)=W grassy shore, (2,11)=E grassy shore,
    # (0,10)=NW, (2,10)=NE, (0,12)=SW, (2,12)=SE
    put(0, 4, crop_grid(terrain, 1, 11))  # Water center
    put(1, 4, crop_grid(terrain, 1, 10))  # Water N shore (grass top)
    put(2, 4, crop_grid(terrain, 1, 12))  # Water S shore (grass bottom)
    put(3, 4, crop_grid(terrain, 0, 11))  # Water W shore (grass left)
    put(4, 4, crop_grid(terrain, 2, 11))  # Water E shore (grass right)
    put(5, 4, crop_grid(terrain, 0, 10))  # Water NW corner
    put(6, 4, crop_grid(terrain, 2, 10))  # Water NE corner
    put(7, 4, crop_grid(terrain, 0, 12))  # Water SW corner
    put(8, 4, crop_grid(terrain, 2, 12))  # Water SE corner
    # Water with lily pad!
    w_lily = crop_grid(terrain, 1, 11)
    w_lily.alpha_composite(crop_grid(plants, 13, 2))
    put(9, 4, w_lily)

    # --- ROW 5 (SOLID): Authentic LPC 2.5D Layered Earthen Cliffs! ---
    # Seamless horizontal repeating cliff center: (2,7) upper grass rim & (2,8) lower rock base!
    put(0, 5, crop_grid(cliff, 2, 7))     # Cliff upper face (seamless grass overhang + rock!)
    put(1, 5, crop_grid(cliff, 2, 8))     # Cliff lower face (seamless rock + grass contact!)
    put(2, 5, crop_grid(cliff, 1, 7))     # Cliff left bevel upper
    put(3, 5, crop_grid(cliff, 3, 7))     # Cliff right bevel upper
    put(4, 5, crop_grid(cliff, 1, 8))     # Cliff left bevel lower
    put(5, 5, crop_grid(cliff, 3, 8))     # Cliff right bevel lower
    put(6, 5, crop_grid(cliff, 4, 10))    # Cliff vine rock middle
    put(7, 5, crop_grid(cliff, 4, 12))    # Cliff vine lower with grass

    # --- ROW 6 (SOLID): Authentic LPC Fences, Seamless Lush Woodland Canopy & Golden Wheatfield ---
    # Horizontal & vertical wooden fence on grass from Plain Fence A.png
    f_h = g0.copy(); f_h.alpha_composite(crop_grid(fence_a, 1, 0))
    f_l = g0.copy(); f_l.alpha_composite(crop_grid(fence_a, 0, 0))
    f_r = g0.copy(); f_r.alpha_composite(crop_grid(fence_a, 2, 0))
    f_v = g0.copy(); f_v.alpha_composite(crop_grid(fence_a, 0, 1))
    put(0, 6, f_h)
    put(1, 6, f_l)
    put(2, 6, f_r)
    put(3, 6, f_v)

    # Seamless lush deep forest canopy interior (zero square seams — topped with real trees!)
    canopy = Image.new("RGBA", (T, T), (44, 92, 42, 255))
    leaf_patch = trees.crop((156, 28, 188, 60)).convert("RGBA")
    canopy.alpha_composite(leaf_patch, (0, 0))
    # Soften border pixels by blending inner 28x28 across edges
    cpx = canopy.load()
    for y in range(T):
        for x in range(T):
            if x == 0 or x == T - 1 or y == 0 or y == T - 1:
                cpx[x, y] = (54, 106, 48, 255)
    put(4, 6, canopy)
    forest_edge = g0.copy()
    forest_edge.alpha_composite(trees.crop((152, 54, 184, 86)), (0, 0))
    put(5, 6, forest_edge)

    # Seamless Golden Wheatfield (sampled from inner hay core with zero square edges!)
    inner_hay = hay.crop((78, 22, 110, 54)).convert("RGBA")
    wheat_t = Image.new("RGBA", (T, T), (218, 174, 76, 255))
    wheat_t.alpha_composite(inner_hay, (0, 0))
    wd = ImageDraw.Draw(wheat_t)
    for wy in range(2, 31, 5):
        for wx in range(1, 31, 5):
            ox = (wy // 5) % 2 * 2
            wd.line([(wx + ox, wy + 3), (wx + ox + 1, wy - 1)], fill=(184, 134, 48, 255))
            wd.point((wx + ox + 1, wy - 1), fill=(252, 228, 132, 255))
    put(6, 6, wheat_t)

    # --- ROW 7 (SOLID): Authentic LPC Indoor Attic Walls & Framing ---
    # Upper warm brick/wood beam wall + Cream plaster with Half-Wall Paneling A + Void!
    put(0, 7, crop_grid(brick_w, 4, 7))   # Dark warm timber/brick upper rafter wall
    put(1, 7, crop_grid(panel_w, 1, 1))   # Cream plaster + warm oak wainscot back wall!
    void_t = Image.new("RGBA", (T, T), (20, 24, 36, 255))
    put(2, 7, void_t)
    # Interior wood railing
    rail_t = wood_fl.copy(); rail_t.alpha_composite(crop_grid(fence_a, 1, 0))
    put(3, 7, rail_t)

    out_png = OUT_TILES / "greenfield_lpc_tiles.png"
    sheet.save(out_png, "PNG", optimize=True)

    # Write Godot 4.8 TileSet (.tres): Rows 0..3 walkable, Rows 4..7 solid!
    lines = [
        '[gd_resource type="TileSet" load_steps=3 format=3]',
        '',
        '[ext_resource type="Texture2D" path="res://assets/third_party/lpc/tilesets/greenfield_lpc_tiles.png" id="1_tiles"]',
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
    (OUT_TILES / "greenfield_lpc_tileset.tres").write_text("\n".join(lines), encoding="utf-8")
    print("Built LPC 32x32 tileset:", out_png.relative_to(ROOT))


def main() -> None:
    global LPC
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Source directory containing Terrain/terrain_spring.png")
    LPC = parser.parse_args().source.expanduser()
    required = LPC / "Terrain/terrain_spring.png"
    if not required.is_file():
        parser.error(f"Missing source file: {required}")
    build_tileset()


if __name__ == "__main__":
    main()
