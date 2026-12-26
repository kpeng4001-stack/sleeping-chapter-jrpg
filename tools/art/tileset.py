"""Shared Godot atlas layout for the two Greenfield imports."""

from pathlib import Path


def greenfield_atlas(texture: Path) -> str:
    """The first four rows are walkable. The last four block a full 32×32 cell."""
    lines = [
        '[gd_resource type="TileSet" load_steps=3 format=3]',
        '',
        f'[ext_resource type="Texture2D" path="res://{texture.as_posix()}" id="1_tiles"]',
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
    return "\n".join(lines)
