"""Single source of truth for Master & 7-region palettes (synced with docs/art_bible.md)."""

from typing import Tuple

RGBA = Tuple[int, int, int, int]
RGB = Tuple[int, int, int]


def hex_rgb(code: str) -> RGB:
    c = code.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16))


def hex_rgba(code: str, alpha: int = 255) -> RGBA:
    r, g, b = hex_rgb(code)
    return (r, g, b, alpha)


MASTER = {
    "outline": "#2A1F2D",
    "shadow": "#1D1B2E",
    "parchment": "#F4EBD0",
    "parchment_mid": "#E6D6AE",
    "parchment_edge": "#B59B70",
    "parchment_ink": "#2E261E",
    "walnut_dark": "#261A16",
    "walnut": "#3B2820",
    "walnut_light": "#553B2E",
    "walnut_hover": "#664838",
    "brass_dark": "#8F6A2E",
    "brass": "#E5B756",
    "brass_bright": "#FCE08B",
    "wind_teal_dark": "#267B78",
    "wind_teal": "#4ECDC4",
    "wind_teal_bright": "#9BF2EA",
    "cream_text": "#F5F2E8",
    "muted_text": "#C8BCA8",
    "slate_dark": "#23293D",
    "slate_mid": "#35405C",
    "crimson": "#D95B43",
    "leaf_green": "#6FA85B",
    "ice_blue": "#7BA8C7",
    "thunder_gold": "#F7E36B",
}

REGIONS = {
    "greenfield": ["#E8C56B", "#6FA85B", "#3D5E43", "#D95B43", "#F4EBD0", "#A6784B", "#4ECDC4", "#2A1F2D"],
    "copper": ["#D97236", "#9C4A33", "#4A2322", "#F2E9E4", "#E5B756", "#785231", "#2A1F2D"],
    "frost": ["#E6F2F8", "#7BA8C7", "#354C6B", "#F29F4B", "#1D1B2E", "#2A1F2D"],
    "coral": ["#3BB2B8", "#F2C6A0", "#264A66", "#F26B7A", "#E5B756", "#2A1F2D"],
    "forest": ["#4FB06D", "#2E6E52", "#1B3B36", "#F7E36B", "#8F6A2E", "#2A1F2D"],
    "desert": ["#F2CA7E", "#C98A4B", "#5E384D", "#3DA88E", "#F4EBD0", "#2A1F2D"],
    "starisland": ["#D8E4F0", "#5C73A8", "#1E2442", "#7CE8FF", "#E5B756", "#2A1F2D"],
}

PORTRAIT_HARMONY_PALETTE: list[str] = [
    "#2A1F2D", "#1D1B2E", "#3B2820", "#553B2E", "#785231", "#A6784B",
    "#C98A4B", "#D97236", "#E8C56B", "#F2CA7E", "#F4EBD0", "#FAF6EA",
    "#FCE0D0", "#F2C6A0", "#D99B78", "#B36D52",
    "#D95B43", "#9C4A33", "#6B2A28", "#F26B7A",
    "#3D5E43", "#4F7D4E", "#6FA85B", "#9AC973",
    "#264A66", "#354C6B", "#5C73A8", "#7BA8C7", "#D8E4F0",
    "#267B78", "#4ECDC4", "#9BF2EA",
    "#8F6A2E", "#E5B756", "#FCE08B", "#6D6E7A", "#A8B0C2",
]
