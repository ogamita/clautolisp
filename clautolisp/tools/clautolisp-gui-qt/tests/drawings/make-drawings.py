#!/usr/bin/env python3
"""Write the files that opendcl-drawings.sexp shows, beside this one. They have
the beginning of a .dwg file and its preview, and no drawing."""
import pathlib
import struct
import zlib

here = pathlib.Path(__file__).resolve().parent
MARK = bytes.fromhex("1f256d07d43628289d57ca3f9d44102b")


def dwg(*previews):
    """Each preview is what it is, 1, 2 or 6, and its octets."""
    start = 0x40
    head = b"AC1032" + bytes(7) + struct.pack("<I", start)
    at = start + 16 + 5 + 9 * len(previews)
    entries = data = b""
    for kind, octets in previews:
        entries += struct.pack("<BII", kind, at + len(data), len(octets))
        data += octets
    return (head.ljust(start, b"\0") + MARK +
            struct.pack("<IB", len(entries) + 1, len(previews)) + entries + data)


def bitmap(width, height, pixel):
    """256 colours, of which 4 are given; rows from below."""
    colors = [(0, 0, 0), (255, 0, 0), (255, 255, 255), (0, 0, 255)]
    colors += [(0, 0, 0)] * 252
    octets = struct.pack("<IiiHHIIiiII", 40, width, height, 1, 8, 0, 0, 0, 0, 0, 0)
    octets += b"".join(bytes((b, g, r, 0)) for r, g, b in colors)
    for y in reversed(range(height)):
        row = bytes(pixel(x, y) for x in range(width))
        octets += row.ljust((width + 3) & ~3, b"\0")
    return octets


def png(width, height, pixel):
    def chunk(name, data):
        return (struct.pack(">I", len(data)) + name + data +
                struct.pack(">I", zlib.crc32(name + data)))
    rows = b"".join(b"\0" + b"".join(bytes(pixel(x, y)) for x in range(width))
                    for y in range(height))
    return (b"\x89PNG\r\n\x1a\n" +
            chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


def left_half(width, one, other):
    return lambda x, y: one if x < width // 2 and y < 10 else other


# a red rectangle above on the left; the white line below is as the background of
# a light control
bmp = bitmap(40, 30, lambda x, y: 2 if y == 20 else 1 if x < 20 and y < 10 else 0)
(here / "bitmap.dwg").write_bytes(dwg((1, bytes(80)), (2, bmp)))
(here / "Png.DWG").write_bytes(
    dwg((6, png(300, 30, left_half(300, (0, 0, 255), (33, 40, 48))))))
(here / "none.dwg").write_bytes(dwg())
(here / "cut.dwg").write_bytes(dwg((2, bmp))[:300])
(here / "notes.txt").write_text("not a drawing\n")
(here / "Plans" / "inside.dwg").write_bytes(dwg((2, bmp)))
(here / "archive" / "empty.txt").write_text("a folder without drawings\n")
