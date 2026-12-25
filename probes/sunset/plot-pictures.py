"""Make the images that plot-pictures-1.scr to -4.scr attach, in the directory given.

The scripts were run on 2026-12-25 in the core console of AutoCAD 2022, with (setq okw-result-file "DIR/results.txt") put
before them, on a new drawing. The colours of the plotted pictures were read with pdfimages. Brightness b, contrast c and
fade f, from 0 to 1, change a value x, from 0 to 1, thus:
  x = x ^ (ln 0.5 / ln (1 - b));  d = 2x - 1;  x = (1 + sign d * |d| ^ (ln 0.5 / ln (1 - c))) / 2;  x = x + f (1 - x)
"""
import sys
from PIL import Image

D = sys.argv[1]
W, H = 60, 40
im = Image.new('RGB', (W, H))
for y in range(H):
    for x in range(W):
        c = ((255, 0, 0) if x < W // 2 else (0, 200, 0)) if y < H // 2 else ((0, 0, 255) if x < W // 2 else (255, 255, 255))
        if (x - 15) ** 2 + (y - 10) ** 2 < 36: c = (255, 255, 0)
        if x > 45 and y > 30: c = (0, 0, 0)
        im.putpixel((x, y), c)
im.save(D + '/rgb.png'); im.convert('L').save(D + '/gray.png'); im.convert('1', dither=0).save(D + '/bit.png')
im.save(D + '/pic.jpg', quality=90); im.save(D + '/a1.bmp'); im.quantize(16).save(D + '/a2.bmp')
im.quantize(16).save(D + '/a3.gif'); im.save(D + '/a4.tif'); im.convert('L').save(D + '/a5.jpg', quality=90)
a = im.convert('RGBA')
for y in range(H):
    for x in range(W):
        r, g, b, _ = a.getpixel((x, y))
        a.putpixel((x, y), (r, g, b, 0 if y < 10 else 128 if y < 30 else 255))
a.save(D + '/alpha.png')
g = Image.new('RGB', (272, 32))
for x in range(272):
    v = min(255, 16 * (x // 16))
    for y in range(32): g.putpixel((x, y), (v, 255 - v, v // 2))
g.save(D + '/ramp.png')
