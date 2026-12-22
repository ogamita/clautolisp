#!/usr/bin/env python3
"""Write the slides that opendcl-slides.sexp shows, beside this file."""
import pathlib
import struct

here = pathlib.Path(__file__).resolve().parent


class Slide:
    def __init__(self, width, height, order="<"):
        self.order = order
        self.octets = (b"AutoCAD Slide\r\n\x1a\0" + bytes([86, 2]) +
                       struct.pack(order + "HHIHH", width, height, 10000000, 2,
                                   0x1234))

    def record(self, kind, low, *rest):
        self.octets += struct.pack(self.order + "H", kind << 8 | low & 255)
        self.octets += struct.pack("%db" % len(rest), *rest)
        return self

    def words(self, *numbers):
        self.octets += struct.pack("%s%dh" % (self.order, len(numbers)), *numbers)
        return self

    def color(self, number):
        return self.record(0xFF, number)

    def polygon(self, *points):
        self.record(0xFD, 0).words(len(points), -2)
        for point in points:
            self.record(0xFD, 0).words(*point)
        return self.record(0xFD, 0).words(len(points), -1)

    def end(self):
        return self.record(0xFC, 0).octets


def shapes(order):
    """A red square; in it a green one, filled; under it, near the bottom, a line
    of colour 7, made of a line near the last point and of one from it."""
    slide = Slide(100, 100, order)
    slide.color(1).words(10, 10, 90, 10)            # its first point is the last
    slide.record(0xFE, 0, 80).record(0xFE, 80, 0).record(0xFE, 0, -80)
    slide.color(3).polygon((40, 40), (60, 40), (60, 60), (40, 60))
    slide.color(7)
    slide.record(0xFB, -80, -5, -40, -5)            # from 10 5 to 50 5
    slide.record(0xFE, 80, 0)                       # from 10 5 to 90 5
    return slide.end()


little, big = shapes("<"), shapes(">")
wide = Slide(200, 100).color(5).words(0, 50, 199, 50).end()
(here / "shapes.sld").write_bytes(little)
(here / "big-endian.sld").write_bytes(big)
(here / "wide.sld").write_bytes(wide)
(here / "cut.sld").write_bytes(little[:len(little) - 20])
(here / "level1.sld").write_bytes(little[:18] + b"\1" + little[19:])
start = 32 + 3 * 36
library = b"AutoCAD Slide Library 1.0\r\n\x1a".ljust(32, b"\0")
library += b"SHAPES".ljust(32, b"\0") + struct.pack("<I", start)
library += b"WIDE".ljust(32, b"\0") + struct.pack("<I", start + len(little))
library += bytes(36)
(here / "both.slb").write_bytes(library + little + wide)
