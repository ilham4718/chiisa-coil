"""Buat ikon toolbar Chiisa Coil (24 dan 32 px) - helix dilihat dari samping."""
import math
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "chiisa_coil", "icons")

PINK = (255, 143, 177, 255)
LIGHT = (255, 214, 227, 255)


def coil(size):
    ss = 8                      # supersample supaya garisnya halus
    w = size * ss
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    pad = w * 0.10
    span = w - 2 * pad
    turns = 3.0
    tilt = 0.62                 # kemiringan pandangan (0 = dari samping)
    amp = span * 0.34
    rise = span * 0.80
    cx = w / 2.0
    y0 = pad + span * 0.10
    n = 140

    pts = []
    for i in range(n + 1):
        t = turns * i / n
        th = 2 * math.pi * t
        x = cx + amp * math.cos(th)
        y = y0 + rise * (i / float(n)) + amp * tilt * math.sin(th)
        pts.append((x, y))

    # normalisasi supaya pas di dalam kotak
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    sx = (w - 2 * pad) / max(1e-6, (max(xs) - min(xs)))
    sy = (w - 2 * pad) / max(1e-6, (max(ys) - min(ys)))
    s = min(sx, sy)
    ox = pad + ((w - 2 * pad) - (max(xs) - min(xs)) * s) / 2.0
    oy = pad + ((w - 2 * pad) - (max(ys) - min(ys)) * s) / 2.0
    pts = [((x - min(xs)) * s + ox, (y - min(ys)) * s + oy) for (x, y) in pts]

    lw = max(2, int(w * 0.085))
    d.line(pts, fill=PINK, width=lw, joint="curve")

    # ujung kawat
    r = lw * 0.55
    for p in (pts[0], pts[-1]):
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=PINK)

    return img.resize((size, size), Image.LANCZOS)


def main():
    if not os.path.isdir(OUT):
        os.makedirs(OUT)
    for s in (24, 32):
        path = os.path.join(OUT, "coil%d.png" % s)
        coil(s).save(path)
        print("tulis", path)


if __name__ == "__main__":
    main()
