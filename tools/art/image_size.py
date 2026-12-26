"""Shared PNG and SVG dimensions for manifest generation and validation."""

import pathlib
import struct
import xml.etree.ElementTree as ET


def _read_png_size(path: pathlib.Path) -> tuple[int, int] | None:
    try:
        with path.open("rb") as stream:
            header = stream.read(24)
        if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
            return None
        w, h = struct.unpack(">II", header[16:24])
        return (w, h)
    except (OSError, struct.error):
        return None


def _read_svg_size(path: pathlib.Path) -> tuple[int, int] | None:
    try:
        svg = ET.parse(path).getroot()
        if svg.tag not in ("svg", "{http://www.w3.org/2000/svg}svg"):
            return None
        w, h = (float(svg.attrib[k].removesuffix("px")) for k in ("width", "height"))
        if w.is_integer() and h.is_integer() and min(w, h) > 0:
            return int(w), int(h)
    except (ET.ParseError, KeyError, ValueError, OSError):
        return None
    return None


def image_size(path: pathlib.Path) -> tuple[int, int] | None:
    if path.suffix.lower() == ".svg":
        return _read_svg_size(path)
    return _read_png_size(path)
