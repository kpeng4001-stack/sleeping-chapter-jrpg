"""Build authentic ElizaWy LPC Revised (OGA-BY 3.0) 32x32 tileset, buildings, trees, and props."""

from __future__ import annotations

import math
from argparse import ArgumentParser
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LPC: Path
OUT_TILES = ROOT / "assets" / "third_party" / "lpc" / "tilesets"
OUT_PROPS = ROOT / "assets" / "third_party" / "lpc" / "props"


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


def build_props_and_buildings() -> None:
    OUT_PROPS.mkdir(parents=True, exist_ok=True)

    trees = load_lpc("Terrain/trees_spring.png")
    plants = load_lpc("Terrain/plants_spring.png")
    rocks = load_lpc("Terrain/Rocks, Grasslands.png")
    roofs = load_lpc("Structure/Roofing/Hipped Shingle Roof A.png")
    chimney = load_lpc("Structure/Roofing/Brick Chimney A.png")
    stucco = load_lpc("Structure/Walls/Adobe Stucco Wall.png")
    brick = load_lpc("Structure/Walls/Brick Wall A.png")
    windows = load_lpc("Structure/Windows/Ornamental Windows A.png")
    awnings = load_lpc("Structure/Windows/Window Awnings A.png")
    doors = load_lpc("Structure/Doors/32x48px Doors/12 Panel Door A.png")
    door_fr = load_lpc("Structure/Doors/32x48px Doors/Doorframe A.png")
    steps = load_lpc("Structure/Stairs/Short Steps A.png")
    bridge = load_lpc("Structure/Bridges/Wood Bridge A - Rails.png")
    fountain = load_lpc("Structure/Misc/Fountain A.png")
    signs = load_lpc("Structure/Signs/Sign Backgrounds A.png")
    lamp = load_lpc("Objects/Furniture/Lighting, Outdoors.png")
    barrel = load_lpc("Objects/Furniture/Barrel.png")
    crate = load_lpc("Objects/Furniture/Crate.png")
    planter = load_lpc("Objects/Furniture/Planter.png")
    hay = load_lpc("Objects/Small Items/Hay & Straw.png")
    beds = load_lpc("Objects/Furniture/Beds/Beds, Single B.png")
    shelf = load_lpc("Objects/Furniture/Shelf.png")
    dresser = load_lpc("Objects/Furniture/Dresser.png")
    desk = load_lpc("Objects/Furniture/Desk, Office.png")
    endtbl = load_lpc("Objects/Furniture/End Table.png")
    rug = load_lpc("Objects/Furniture/Rugs/Swirling Vine Rug.png")
    istairs = load_lpc("Structure/Stairs/Wood Interior Stairs A.png")
    chair = load_lpc("Objects/Furniture/Seating/Chair, Dining A.png")

    def save_p(name: str, im: Image.Image) -> None:
        out = OUT_PROPS / f"{name}.png"
        im.save(out, "PNG", optimize=True)
        print(f"  lpc prop {out.relative_to(ROOT)} ({im.size[0]}x{im.size[1]})")

    def paste_shadow_under(base: Image.Image, sx: int, sy: int, sw: int, sh: int) -> Image.Image:
        out = Image.new("RGBA", base.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(out)
        d.ellipse([sx, sy, sx + sw, sy + sh], fill=(24, 22, 38, 86))
        out.alpha_composite(base)
        return out

    # --- 1. Authentic ElizaWy Trees & Flora (with matching LPC shadows!) ---
    tree_sh = trees.crop((0, 0, 96, 64))
    for name, gx, gy, gw, gh in [
        ("lpc_tree_oak", 4, 0, 3, 4),
        ("lpc_tree_oak_tall", 10, 0, 3, 4),
        ("lpc_tree_blossom", 4, 4, 3, 4),
        ("lpc_tree_pine", 4, 12, 3, 4),
    ]:
        t_im = Image.new("RGBA", (gw * 32, gh * 32), (0, 0, 0, 0))
        sh = tree_sh.copy()
        # soften shadow alpha
        sh_px = sh.load()
        for yy in range(sh.height):
            for xx in range(sh.width):
                r, g, b, a = sh_px[xx, yy]
                if a > 0:
                    sh_px[xx, yy] = (20, 22, 36, 95)
        t_im.alpha_composite(sh, (0, gh * 32 - 52))
        t_im.alpha_composite(crop_grid(trees, gx, gy, gw, gh), (0, 0))
        save_p(name, t_im)

    save_p("lpc_bush_pink", crop_grid(plants, 0, 1, 2, 1))
    save_p("lpc_bush_green", crop_grid(plants, 2, 0, 2, 2))
    save_p("lpc_boulder", crop_grid(rocks, 0, 0, 2, 2))
    save_p("lpc_lamp_lit", lamp.crop((0, 0, 32, lamp.height)))
    save_p("lpc_fountain", paste_shadow_under(fountain, 4, 72, 56, 22))
    save_p("lpc_bridge_h", bridge.crop((128, 128, 224, 212)))  # Warm cedar arched bridge with rails!
    save_p("lpc_planter_flowers", crop_grid(planter, 0, 0, 2, 2))
    save_p("lpc_barrel_cluster", barrel.crop((0, 0, 64, 64)))

    # --- 2. Assemble Authentic LPC 2.5D Buildings (ZERO seams, exact 32px roof tiling!) ---
    def assemble_house(wall_src: Image.Image, wgx: int, wgy: int, roof_gx: int, roof_gy: int,
                       cols: int, has_awning: bool = False, chimney_col: tuple[int, int] | None = None,
                       meteor_hole: bool = False) -> Image.Image:
        bw = cols * 32
        bh = 192
        canvas = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
        sd = ImageDraw.Draw(canvas)
        sd.rectangle([4, bh - 26, bw - 2, bh - 6], fill=(20, 22, 36, 92))
        for c in range(cols):
            wx = wgx if c == 0 else (wgx + 2 if c == cols - 1 else wgx + 1)
            canvas.alpha_composite(crop_grid(wall_src, wx, wgy), (c * 32, 92))
            canvas.alpha_composite(crop_grid(wall_src, wx, wgy + 1), (c * 32, 124))
            canvas.alpha_composite(crop_grid(wall_src, wx, wgy + 2).crop((0, 12, 32, 32)), (c * 32, 156))
        door_x = (cols // 2) * 32 - (16 if cols % 2 == 0 else 0)
        canvas.alpha_composite(door_fr.crop((0, 0, 32, 48)), (door_x, 126))
        canvas.alpha_composite(doors.crop((160, 0, 192, 48)), (door_x, 126))
        canvas.alpha_composite(crop_grid(steps, 0, 1).crop((0, 0, 32, 16)), (door_x, 172))
        win_lit = windows.crop((64, 0, 96, 48))
        win_spots = [14, bw - 46] if cols >= 5 else [10]
        for wx0 in win_spots:
            if abs(wx0 - door_x) >= 30:
                canvas.alpha_composite(win_lit, (wx0, 108))
                if has_awning:
                    canvas.alpha_composite(awnings.crop((160, 0, 192, 32)), (wx0, 96))
                else:
                    canvas.alpha_composite(crop_grid(planter, 0, 0, 1, 2).crop((0, 28, 32, 56)), (wx0, 148))
        # Exact 32px seamless hipped shingle roof (col+0=left, col+1=repeat mid, col+2=right)
        r_l = crop_grid(roofs, roof_gx, roof_gy, 1, 3)
        r_m = crop_grid(roofs, roof_gx + 1, roof_gy, 1, 3)
        r_r = crop_grid(roofs, roof_gx + 2, roof_gy, 1, 3)
        ry = 14
        canvas.alpha_composite(r_l, (0, ry))
        for c in range(1, cols - 1):
            canvas.alpha_composite(r_m, (c * 32, ry))
        canvas.alpha_composite(r_r, ((cols - 1) * 32, ry))
        if chimney_col is not None:
            canvas.alpha_composite(crop_grid(chimney, chimney_col[0], chimney_col[1], 1, 2), (22, 0))
        if meteor_hole:
            hd = ImageDraw.Draw(canvas)
            hd.ellipse([bw - 70, 30, bw - 20, 70], fill=(78, 224, 214, 128))
            hd.polygon([(bw - 60, 40), (bw - 44, 33), (bw - 28, 42), (bw - 24, 56), (bw - 40, 63), (bw - 58, 58)],
                       fill=(22, 28, 42, 255), outline=(124, 248, 238, 255), width=2)
            canvas.alpha_composite(barrel.crop((0, 0, 32, 48)), (bw - 38, 134))
        return canvas

    # Raine's Cottage: warm cream brick + terracotta shingle roof + red brick chimney!
    save_p("lpc_cottage_raine", assemble_house(brick, 0, 0, 16, 10, cols=5, has_awning=False, chimney_col=(4, 2)))
    # Uncle Ba's Shed: warm brown timber/brick + cedar brown shingle roof + meteor crater!
    save_p("lpc_shed_uncle_ba", assemble_house(brick, 3, 6, 16, 5, cols=4, has_awning=False, chimney_col=None, meteor_hole=True))
    # Windbell Inn & Bakery: red-brick cottage + slate-blue shingle roof + striped awnings + slate chimney!
    save_p("lpc_inn_windbell", assemble_house(brick, 3, 3, 1, 5, cols=6, has_awning=True, chimney_col=(1, 2)))

    # --- 3. Keep Windmill Tower (upgraded with real LPC stone brick texture!) + Sails ---
    wm = Image.new("RGBA", (128, 208), (0, 0, 0, 0))
    wd = ImageDraw.Draw(wm)
    wd.ellipse([18, 174, 114, 202], fill=(20, 22, 36, 92))
    # Stone masonry base cropped from LPC Brick Wall A (gray stone cols 3..5, rows 0..2)
    stone_patch = crop_grid(brick, 3, 0, 3, 3)
    cream_patch = crop_grid(brick, 0, 0, 3, 3)
    # Mask tapered windmill tower onto real LPC textures!
    tower_mask = Image.new("L", (128, 208), 0)
    ImageDraw.Draw(tower_mask).polygon([(40, 58), (88, 58), (102, 188), (26, 188)], fill=255)
    tex_layer = Image.new("RGBA", (128, 208), (0, 0, 0, 0))
    tex_layer.paste(cream_patch, (16, 54))
    tex_layer.paste(stone_patch, (16, 128))
    wm.paste(tex_layer, (0, 0), tower_mask)
    # Conical LPC terracotta roof cap
    roof_patch = crop_grid(roofs, 16, 10, 3, 3)
    cap_mask = Image.new("L", (128, 208), 0)
    ImageDraw.Draw(cap_mask).polygon([(32, 64), (64, 12), (96, 64)], fill=255)
    cap_layer = Image.new("RGBA", (128, 208), (0, 0, 0, 0))
    cap_layer.paste(roof_patch, (16, 10))
    wm.paste(cap_layer, (0, 0), cap_mask)
    # LPC Door + Window on windmill!
    wm.alpha_composite(door_fr.crop((0, 0, 32, 48)), (48, 140))
    wm.alpha_composite(doors.crop((160, 0, 192, 48)), (48, 140))
    wm.alpha_composite(windows.crop((64, 0, 96, 36)), (48, 86))
    # Outline windmill silhouette cleanly
    src = wm.load()
    out_wm = wm.copy()
    dst = out_wm.load()
    for y in range(1, 207):
        for x in range(1, 127):
            if src[x, y][3] == 0:
                if any(src[nx, ny][3] > 200 for nx, ny in ((x-1,y),(x+1,y),(x,y-1),(x,y+1))):
                    dst[x, y] = (42, 31, 45, 255)
    save_p("lpc_windmill_tower", out_wm)

    # --- 4. Outdoor Interactables built from LPC Haystack, Signs, Barrels ---
    # Haystack with knight dent & fluttering white kerchief!
    hs = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ImageDraw.Draw(hs).ellipse([4, 44, 60, 62], fill=(20, 22, 36, 86))
    hs.alpha_composite(hay.crop((64, 0, 128, 64)), (0, 0))
    hd = ImageDraw.Draw(hs)
    dent = (138, 102, 42, 220)
    hd.ellipse([27, 16, 37, 26], fill=dent)
    hd.line([(18, 26), (46, 26)], fill=dent, width=4)
    hd.line([(32, 25), (32, 39)], fill=dent, width=5)
    hd.line([(32, 38), (24, 48)], fill=dent, width=4)
    hd.line([(32, 38), (40, 48)], fill=dent, width=4)
    hd.polygon([(38, 29), (47, 31), (45, 40), (38, 37)], fill=(252, 250, 246, 255), outline=(42, 31, 45, 255))
    save_p("lpc_haystack", hs)

    # Notice Board from LPC Sign Backgrounds + shingle cap
    nb = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    nd = ImageDraw.Draw(nb)
    nd.ellipse([6, 48, 58, 60], fill=(20, 22, 36, 86))
    nd.rectangle([10, 24, 15, 56], fill=(92, 60, 38, 255), outline=(42, 31, 45, 255))
    nd.rectangle([49, 24, 54, 56], fill=(92, 60, 38, 255), outline=(42, 31, 45, 255))
    nb.alpha_composite(signs.crop((0, 0, 32, 32)), (4, 16))
    nb.alpha_composite(signs.crop((0, 0, 32, 32)), (28, 16))
    # Mini flyers pinned
    for fx, fy in [(12, 22), (24, 20), (38, 23), (28, 32)]:
        nd.rectangle([fx, fy, fx + 9, fy + 10], fill=(246, 236, 206, 255), outline=(126, 98, 68, 255))
    nb.alpha_composite(roofs.crop((16 * 32, 5 * 32, 18 * 32, 5 * 32 + 16)), (0, 6))
    save_p("lpc_notice_board", nb)

    # --- 5. Authentic LPC Attic Furniture (clean single-piece crops!) ---
    # Green Quilt Single Bed (Beds, Single B.png cols 12..13, rows 0..2 = 64x96)
    save_p("lpc_bed_green", crop_grid(beds, 12, 0, 2, 3))
    # Tall Pine Bookshelf (built from Shelf.png warm wood frame + colorful pixel books!)
    bs = Image.new("RGBA", (64, 80), (0, 0, 0, 0))
    ImageDraw.Draw(bs).rectangle([4, 66, 60, 78], fill=(20, 22, 36, 78))
    bs.alpha_composite(crop_grid(dresser, 1, 0, 2, 2), (0, 8))
    # Fill top two shelves with colorful book spines
    bd = ImageDraw.Draw(bs)
    bcols = [(186, 66, 58, 255), (62, 118, 174, 255), (68, 138, 86, 255), (218, 174, 72, 255), (144, 78, 142, 255)]
    for sy in (20, 36):
        bd.rectangle([8, sy, 56, sy + 11], fill=(54, 34, 24, 255))
        for i in range(7):
            bd.rectangle([10 + i * 6, sy + 1, 14 + i * 6, sy + 10], fill=bcols[(i + sy) % 5])
    save_p("lpc_bookshelf", bs)
    # Warm Oak Wardrobe / Tall Dresser (Dresser.png cols 5..6, rows 0..1 = 64x64)
    wd_im = Image.new("RGBA", (64, 72), (0, 0, 0, 0))
    ImageDraw.Draw(wd_im).rectangle([4, 58, 60, 70], fill=(20, 22, 36, 78))
    wd_im.alpha_composite(crop_grid(dresser, 5, 0, 2, 2), (0, 4))
    save_p("lpc_wardrobe", wd_im)
    # Office / Drafting Desk (Desk, Office.png cols 0..2, rows 0..1 = 96x64) + dining chair
    dk = Image.new("RGBA", (96, 72), (0, 0, 0, 0))
    dk.alpha_composite(crop_grid(desk, 0, 0, 3, 2), (0, 0))
    dk.alpha_composite(crop_grid(chair, 0, 0, 1, 2).crop((0, 16, 32, 56)), (32, 30))
    save_p("lpc_desk", dk)
    # Single Wooden Nightstand (End Table.png col 0, row 2 = 32x32) with glowing brass Star-Compass!
    nt = Image.new("RGBA", (32, 44), (0, 0, 0, 0))
    ImageDraw.Draw(nt).ellipse([3, 30, 29, 42], fill=(20, 22, 36, 78))
    nt.alpha_composite(crop_grid(endtbl, 0, 2, 1, 1), (0, 8))
    nd2 = ImageDraw.Draw(nt)
    nd2.ellipse([8, 8, 24, 20], fill=(228, 188, 88, 255), outline=(42, 31, 45, 255))
    nd2.ellipse([11, 10, 21, 18], fill=(92, 236, 224, 255))
    save_p("lpc_nightstand_compass", nt)
    # Seamless Ornate Swirling Vine Rug (160x112 — zero middle seam!)
    rg = crop_grid(rug, 0, 0, 5, 2)  # 160x64
    rg_big = Image.new("RGBA", (160, 112), (0, 0, 0, 0))
    rg_big.paste(rg.crop((0, 0, 160, 44)), (0, 0))
    rg_big.paste(rg.crop((0, 20, 160, 44)), (0, 44))
    rg_big.paste(rg.crop((0, 20, 160, 64)), (0, 68))
    save_p("lpc_rug", rg_big)
    # Attic Lit Window (Ornamental Windows A.png golden sunlit panes!)
    win_a = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    win_a.alpha_composite(windows.crop((64, 0, 96, 64)), (0, 0))
    win_a.alpha_composite(windows.crop((64, 0, 96, 64)), (32, 0))
    save_p("lpc_window_lit", win_a)
    # Clean Front-Facing Descending Wood Stairs (Wood Interior Stairs A.png cols 1..2, rows 9..10 = 64x64)
    save_p("lpc_stairs_down", crop_grid(istairs, 1, 9, 2, 2))


def main() -> None:
    global LPC
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Source directory containing Terrain/terrain_spring.png")
    LPC = parser.parse_args().source.expanduser()
    required = LPC / "Terrain/terrain_spring.png"
    if not required.is_file():
        parser.error(f"Missing source file: {required}")
    build_tileset()
    build_props_and_buildings()


if __name__ == "__main__":
    main()
