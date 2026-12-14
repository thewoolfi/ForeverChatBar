#!/usr/bin/env python3
"""Shows how the bar will look in the game: composites media/*.tga the way Bar.lua stacks them
(tints, BLEND/ADD), shrunk to a real screen size the way mipmaps do, over a game-like background.

    python3 tools/render_bar.py OUT.png [--ppu 0.86] [--zoom 8] [--large] [--square] [--light]

--ppu: screen pixels per UI unit (0.86: a 1030 px tall window with UI scale 0.64; 1.41: 1080p
with the UI scale off; 1.88: 1440p). --zoom: blow the pixels up for a close look.
Button 2 is drawn hovered, button 3 pressed, button 4 flashing.
Needs ImageMagick (`magick`) to write the PNG. Geometry mirrors Bar.lua; keep them in step.
"""
import argparse
import os
import struct
import subprocess
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "media")

GAP, GRIP, PAD = 2, 7, 3
STRIP_SHARE = 0.6
HALO_MARGIN = 0.3
COLORS = [  # the game's default chat colours: Say, Yell, Guild, Whisper, Emote, channels
    (1, 1, 1), (1, 0.251, 0.251), (0.251, 1, 0.251), (1, 0.502, 1), (1, 0.502, 0.251),
    (1, 0.753, 0.753), (1, 0.753, 0.753), (0.667, 0.667, 1), (1, 0.498, 0),
]


def read_tga(path):
    with open(path, "rb") as f:
        data = f.read()
    idlen, _, kind, _, _, _, _, _, w, h, bpp, desc = struct.unpack("<BBBHHBHHHHBB", data[:18])
    assert kind == 2 and bpp == 32, path
    px = data[18 + idlen:]
    rows = []
    for j in range(h):
        row = []
        for i in range(w):
            b, g, r, a = px[(j * w + i) * 4:(j * w + i) * 4 + 4]
            row.append((r / 255, g / 255, b / 255, a / 255))
        rows.append(row)
    if not desc & 0x20:  # bottom-left origin
        rows.reverse()
    return rows


def bilinear(tex, x, y):
    """x, y in texels (0..n), clamped."""
    n = len(tex)
    x, y = x - 0.5, y - 0.5
    x0, y0 = int(x // 1), int(y // 1)
    fx, fy = x - x0, y - y0
    out = [0.0, 0.0, 0.0, 0.0]
    for dy, wy in ((0, 1 - fy), (1, fy)):
        for dx, wx in ((0, 1 - fx), (1, fx)):
            t = tex[min(max(y0 + dy, 0), n - 1)][min(max(x0 + dx, 0), n - 1)]
            w = wx * wy
            for c in range(4):
                out[c] += t[c] * w
    return out


class Layer:
    def __init__(self, tex, rect, tint=(1, 1, 1, 1), mode="BLEND"):
        self.tex, self.rect, self.tint, self.mode = tex, rect, tint, mode  # rect: x0, y0, x1, y1 (units, y up)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--ppu", type=float, default=0.86)
    ap.add_argument("--zoom", type=int, default=1)
    ap.add_argument("--large", action="store_true")
    ap.add_argument("--square", action="store_true")
    ap.add_argument("--light", action="store_true", help="a bright background")
    ap.add_argument("--count", type=int, default=7)
    args = ap.parse_args()

    prefix = "Square" if args.square else "Round"
    tex = {name: read_tga(os.path.join(MEDIA, "%s_%s.tga" % (prefix, name)))
           for name in ("Body", "Glow", "Overlay", "Press", "Shadow", "Halo")}
    size = 22 if args.large else 16
    overhang = int(size * (1 - STRIP_SHARE) / 2)
    strip = size - 2 * overhang
    n = args.count
    length = 2 * GRIP + 2 * PAD + n * size + (n - 1) * GAP
    margin = 8
    ppu = args.ppu
    width_u, height_u = length + 2 * margin, size + 2 * margin
    W, H = int(width_u * ppu + 0.5), int(height_u * ppu + 0.5)

    # flat shapes: strip (with its 1-unit border) and grip lines
    def flat(x, y):
        """Colour of the strip/grips at unit point (x, y) relative to the bar's bottom left."""
        layers = []
        if 0 <= x <= length and overhang <= y <= overhang + strip:
            border = x < 1 or x > length - 1 or y < overhang + 1 or y > overhang + strip - 1
            layers.append(((0, 0, 0), 0.8 if border else 0.45))
        mark = max(strip - 4, 2)
        for gx in (GRIP / 2, length - GRIP / 2):
            if abs(x - gx) <= 1 and abs(y - size / 2) <= mark / 2:
                layers.append(((0.85, 0.85, 0.85), 0.6))
        return layers

    buttons = []
    for i in range(n):
        x0 = GRIP + PAD + i * (size + GAP)
        rect = (x0, 0, x0 + size, size)
        e = size * HALO_MARGIN
        big = (x0 - e, -e, x0 + size + e, size + e)
        r, g, b = COLORS[i % len(COLORS)]
        pressed = i == 2
        k = 0.78 if pressed else 1.0
        glow = 1 - 0.6 * (0.3 * r + 0.59 * g + 0.11 * b) ** 2  # Bar.lua: GlowAlpha
        stack = [Layer(tex["Shadow"], big),
                 Layer(tex["Body"], rect, (r * k, g * k, b * k, 1)),
                 Layer(tex["Glow"], rect, (r, g, b, glow * (0.85 if pressed else 1)), "ADD"),
                 Layer(tex["Overlay"], rect, (1, 1, 1, 0.7 if pressed else 1))]
        if pressed:
            stack.append(Layer(tex["Press"], rect))
        if i == 1:  # hovered
            stack.append(Layer(tex["Body"], rect, (1, 1, 1, 0.25), "ADD"))
        if i == 3:  # flashing, at the top of its pulse
            stack.append(Layer(tex["Halo"], big, (r, g, b, 0.85), "ADD"))
        buttons.append(stack)

    bg_top, bg_bottom = ((0.78, 0.80, 0.83), (0.62, 0.66, 0.70)) if args.light else ((0.16, 0.27, 0.25), (0.11, 0.19, 0.18))
    sub = 6  # samples per pixel per axis: the mipmap's averaging
    out = bytearray()
    for py in range(H):
        for px in range(W):
            t = py / max(H - 1, 1)
            col = [bg_top[c] * (1 - t) + bg_bottom[c] * t for c in range(3)]
            x = (px + 0.5) / ppu - margin
            y = height_u - (py + 0.5) / ppu - margin
            for rgb, a in flat(x, y):
                col = [rgb[c] * a + col[c] * (1 - a) for c in range(3)]
            for stack in buttons:
                for layer in stack:
                    x0, y0, x1, y1 = layer.rect
                    if not (x0 - 1 / ppu <= x <= x1 + 1 / ppu and y0 - 1 / ppu <= y <= y1 + 1 / ppu):
                        continue
                    nt = len(layer.tex)
                    acc = [0.0, 0.0, 0.0, 0.0]
                    for sy in range(sub):
                        for sx in range(sub):
                            ux = (px + (sx + 0.5) / sub) / ppu - margin
                            uy = height_u - (py + (sy + 0.5) / sub) / ppu - margin
                            tx = (ux - x0) / (x1 - x0) * nt
                            ty = (y1 - uy) / (y1 - y0) * nt
                            if 0 <= tx <= nt and 0 <= ty <= nt:
                                s = bilinear(layer.tex, tx, ty)
                                for c in range(4):
                                    acc[c] += s[c]
                    acc = [v / (sub * sub) for v in acc]
                    tr, tg, tb, ta = layer.tint
                    a = acc[3] * ta
                    src = (acc[0] * tr, acc[1] * tg, acc[2] * tb)
                    if layer.mode == "ADD":
                        col = [min(1.0, col[c] + src[c] * a) for c in range(3)]
                    else:
                        col = [src[c] * a + col[c] * (1 - a) for c in range(3)]
            out += bytes(round(255 * max(0.0, min(1.0, v))) for v in col)

    with tempfile.NamedTemporaryFile(suffix=".ppm", delete=False) as f:
        f.write(b"P6 %d %d 255\n" % (W, H))
        f.write(out)
        ppm = f.name
    try:
        cmd = ["magick", ppm]
        if args.zoom > 1:
            cmd += ["-filter", "point", "-resize", "%d%%" % (100 * args.zoom)]
        subprocess.run(cmd + [args.out], check=True)
    finally:
        os.remove(ppm)
    print("%s: %dx%d px at %.2f px/unit, %s %s" % (args.out, W, H, ppu, prefix.lower(), "large" if args.large else ""))


if __name__ == "__main__":
    main()
