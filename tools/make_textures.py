#!/usr/bin/env python3
"""Draws the button textures in media/ - a glossy glass bead (Round_*) and a glass tile (Square_*).

    python3 tools/make_textures.py

Every button is built from layers the addon stacks and tints with the chat colour:

  Body     grey shading of the bead (tinted with the chat colour)       button rect
  Glow     light gathered at the bottom inside the glass (ADD, tinted)  button rect
  Overlay  dark rim + white gloss (not tinted)                          button rect
  Press    shadow along the top inside edge, shown while pressed        button rect
  Shadow   soft drop shadow under the button                            button rect + margins
  Halo     soft glow around the button for flashing (ADD, tinted)       button rect + margins

"button rect" textures cover the button exactly; the two others cover it plus MARGIN of its size on
every side (Bar.lua anchors them the same way - keep HALO_MARGIN there equal to MARGIN here).

Sizes are designed for the screen: the rim is ~1 pixel when a button is ~14 pixels (the smallest
common case), and the game's mipmaps shrink the 64x64 textures to the button's size. Transparent
texels carry the colour of the nearby shape, so shrinking adds no dark fringes.

Writes uncompressed 32-bit TGA (top-left origin), the format the game reads without conversion.
Pure Python, so the result is the same on every machine.
"""
import math
import os
import struct

N = 64            # texture size
MARGIN = 0.3      # Shadow/Halo: share of the button size added on each side
HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "media")

# The shape in button units: u, v in [-1, 1] (v up). Inset so the antialiased edge stays inside.
EDGE = 1 - 0.8 / (N / 2)
RIM = 0.14        # rim width (~7% of the button: 1 px at 14 px)
CORNER = 0.42     # rounded tile: corner radius


def clamp(x, lo=0.0, hi=1.0):
    return lo if x < lo else hi if x > hi else x


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3 - 2 * t)


def cover(d, aa):
    """Coverage from a signed distance (negative inside), antialiased over `aa` units."""
    return clamp(0.5 - d / aa)


# ---------------------------------------------------------------------------
# shapes: signed distance (button units, negative inside)
# ---------------------------------------------------------------------------
def sd_circle(u, v, r=EDGE, cx=0.0, cy=0.0):
    return math.hypot(u - cx, v - cy) - r


def sd_tile(u, v, half=EDGE, corner=CORNER, cy=0.0):
    qx = abs(u) - (half - corner)
    qy = abs(v - cy) - (half - corner)
    outside = math.hypot(max(qx, 0.0), max(qy, 0.0))
    return outside + min(max(qx, qy), 0.0) - corner


def ellipse(u, v, cx, cy, rx, ry):
    """<1 inside the ellipse, 1 on its edge."""
    return math.hypot((u - cx) / rx, (v - cy) / ry)


# ---------------------------------------------------------------------------
# the layers: functions of (u, v) -> (grey, alpha)
# ---------------------------------------------------------------------------
class Shape:
    def __init__(self, round_):
        self.round = round_

    def sd(self, u, v, cy=0.0):
        return sd_circle(u, v, cy=cy) if self.round else sd_tile(u, v, cy=cy)

    def depth(self, u, v):
        """0 in the middle .. 1 at the edge (for shading towards the rim)."""
        if self.round:
            return min(math.hypot(u, v) / EDGE, 1.0)
        return clamp(1 + self.sd(u, v) / 0.55)


def body(s, aa):
    # glass seen from the front: deeper colour at the top, lighter at the bottom, darker to the rim
    def f(u, v):
        grey = (0.92 - 0.08 * v) * (1 - 0.28 * smoothstep(0.55, 1.0, s.depth(u, v)))
        return clamp(grey), cover(s.sd(u, v), aa)
    return f


def glow(s, aa):
    # light gathered at the bottom inside the glass; kept off the rim
    def f(u, v):
        if s.round:
            e = ellipse(u, v, 0.0, -0.52, 0.82, 0.56)
        else:
            e = ellipse(u, v, 0.0, -0.60, 1.05, 0.50)
        a = 0.40 * (1 - smoothstep(0.0, 1.0, e)) ** 2
        a *= cover(s.sd(u, v) + RIM + 0.04, aa * 3)
        return 1.0, a
    return f


def overlay(s, aa):
    def f(u, v):
        d = s.sd(u, v)
        # the rim: a dark band inside the edge
        rim = 0.68 * (cover(d, aa) - cover(d + RIM, aa))
        # the gloss: a bright cap over the top half, fading downwards, inside the rim
        inner = cover(d + RIM + 0.05, aa * 1.5)
        if s.round:
            cx, cy, rx, ry = 0.0, 0.48, 0.56, 0.36
            cap_top, cap_bottom = cy + ry, cy - ry
            cap = cover((ellipse(u, v, cx, cy, rx, ry) - 1) * ry, aa)
        else:
            cap_top, cap_bottom = EDGE - RIM, 0.10
            curve = cap_bottom + 0.12 * u * u
            cap = cover(curve - v, aa)
        g = clamp((v - cap_bottom) / (cap_top - cap_bottom))
        gloss = (0.06 + 0.84 * g ** 1.4) * cap * inner
        if s.round:  # a small brighter spot at the top left
            spot = 1 - smoothstep(0.50, 1.0, ellipse(u, v, -0.28, 0.58, 0.20, 0.13))
            gloss = gloss + (1 - gloss) * 0.40 * spot * inner
        # black where the rim is, white elsewhere (also under transparent texels: no fringes)
        if d > -RIM - 0.02:
            return 0.0, rim
        return 1.0, gloss
    return f


def press(s, aa):
    # pressed in: a shadow along the top inside edge
    def f(u, v):
        d = s.sd(u, v)
        a = 0.55 * smoothstep(-0.25, 0.85, v) * smoothstep(-0.75, -0.05, d) * cover(d, aa)
        return 0.0, a
    return f


def shadow(s, aa):
    sigma = 0.11

    def f(u, v):
        d = s.sd(u, v, cy=-0.12)
        return 0.0, 0.60 * 0.5 * math.erfc(d / (sigma * math.sqrt(2)))
    return f


def halo(s, aa):
    def f(u, v):
        d = s.sd(u, v)
        if d <= 0:
            a = 0.30 + 0.60 * math.exp(-(d / 0.30) ** 2)
        else:
            a = 0.90 * math.exp(-(d / 0.30) ** 2)
        return 1.0, a
    return f


# ---------------------------------------------------------------------------
# rendering
# ---------------------------------------------------------------------------
def render(layer, margin):
    """Rows (top to bottom) of (grey, alpha) for a texture covering the button plus `margin` per side."""
    span = 2 * (1 + 2 * margin)          # button units across the texture
    texel = span / N
    aa = texel * 1.1                     # antialiasing: about one texel
    fn = layer(aa)
    rows = []
    for j in range(N):
        v = span / 2 - (j + 0.5) * texel
        rows.append([fn(-span / 2 + (i + 0.5) * texel, v) for i in range(N)])
    return rows


def write_tga(path, rows):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, N, N, 32, 0x28)
    body_ = bytearray()
    for row in rows:
        for grey, a in row:
            g = round(255 * clamp(grey))
            body_ += bytes((g, g, g, round(255 * clamp(a))))
    with open(path, "wb") as f:
        f.write(header)
        f.write(body_)


LAYERS = (
    ("Body", body, 0.0),
    ("Glow", glow, 0.0),
    ("Overlay", overlay, 0.0),
    ("Press", press, 0.0),
    ("Shadow", shadow, MARGIN),
    ("Halo", halo, MARGIN),
)

if __name__ == "__main__":
    os.makedirs(MEDIA, exist_ok=True)
    for old in ("Circle.tga", "Gloss.tga", "Ring.tga"):  # the first version's files
        if os.path.exists(os.path.join(MEDIA, old)):
            os.remove(os.path.join(MEDIA, old))
    written = []
    for prefix, round_ in (("Round", True), ("Square", False)):
        shape = Shape(round_)
        for name, make, margin in LAYERS:
            path = os.path.join(MEDIA, "%s_%s.tga" % (prefix, name))
            write_tga(path, render(lambda aa, make=make: make(shape, aa), margin))
            written.append(os.path.basename(path))
    print("wrote", ", ".join(written))
