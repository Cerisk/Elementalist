"""
Elementalist - enemy pixel-art generator (matches the heroes' chunky, dark-outlined,
3-tone shaded style from docs/art_character_sprite_sheet.png).

Output: assets/sprites/enemy_<kind>.png  -  4 animation frames in one row, facing RIGHT
        (the game mirrors them to face left). Each frame is drawn at "art pixel" size and
        upscaled 2x with nearest-neighbour, the same pixel size as the hero sprites.
        The bottom row of each frame is the ground line (feet / hover point).

Run:  python tools/generate_enemies.py     (needs Pillow)
"""
import math
from pathlib import Path
from PIL import Image

SCALE = 2
OUTLINE = (34, 22, 26, 255)
LIGHT = (-0.45, -0.65, 0.62)  # light from top-left, toward viewer


def C(r, g, b):
    return (r, g, b, 255)


def ramp(base, n=4):
    """dark -> light 4-tone palette from a base color."""
    r, g, b = base[:3]
    fs = [0.55, 0.78, 1.0, 1.22]
    return [C(*(max(0, min(255, int(v * f))) for v in (r, g, b))) for f in fs]


class Art:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = {}
        self.top = {}  # details drawn after outline (eyes, highlights)

    def put(self, x, y, c, top=False):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            (self.top if top else self.px)[(x, y)] = c

    def sphere(self, cx, cy, rx, ry, base, top=False):
        pal = ramp(base)
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                d = nx * nx + ny * ny
                if d <= 1.0:
                    nz = math.sqrt(max(0.0, 1.0 - d))
                    l = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
                    idx = 0 if l < 0.05 else 1 if l < 0.45 else 2 if l < 0.85 else 3
                    self.put(x, y, pal[idx], top)

    def tri(self, pts, c, top=False):
        xs, ys = [p[0] for p in pts], [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            for x in range(int(min(xs)), int(max(xs)) + 1):
                if _inside(x + 0.5, y + 0.5, pts):
                    self.put(x, y, c, top)

    def rect(self, x0, y0, x1, y1, c, top=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c, top)

    def image(self):
        img = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        for (x, y), c in self.px.items():
            img.putpixel((x, y), c)
        out = img.copy()
        op = lambda x, y: 0 <= x < self.w and 0 <= y < self.h and img.getpixel((x, y))[3] > 0
        for y in range(self.h):
            for x in range(self.w):
                if not op(x, y) and any(op(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out.putpixel((x, y), OUTLINE)
        for (x, y), c in self.top.items():
            out.putpixel((x, y), c)
        return out.resize((self.w * SCALE, self.h * SCALE), Image.NEAREST)


def _inside(x, y, pts):
    s = 0
    for i in range(3):
        (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % 3]
        v = (x2 - x1) * (y - y1) - (y2 - y1) * (x - x1)
        if v != 0:
            if s == 0:
                s = 1 if v > 0 else -1
            elif (v > 0) != (s > 0):
                return False
    return True


def eye(a, x, y, r=1, iris=C(30, 10, 10), white=C(255, 236, 140), look=1):
    a.rect(x - r, y - r, x + r, y + r, white, top=True)
    a.put(x + (look if r > 0 else 0), y, iris, top=True)
    if r > 1:
        a.put(x + look, y + 1, iris, top=True)


# ------------------------------------------------------------------ enemies

def grunt(frame):
    """Hopping horned imp (red)."""
    a = Art(28, 28)
    hop = [0, 2, 3, 2][frame]
    squash = [1, 0, -1, 0][frame]
    cy = 17 - hop
    body = C(196, 52, 52)
    # feet (stay closer to the ground)
    for fx, ph in ((9, 0), (17, 2)):
        lift = 1 if frame in (ph, ph + 1) else 0
        a.sphere(fx, 25 - lift - (hop // 2), 3, 2, C(140, 34, 40))
    # tail
    for i in range(6):
        a.put(4 - i * 0.4, cy + 2 - i, C(150, 36, 40))
    a.tri([(1, cy - 5), (4, cy - 3), (2, cy - 1)], C(150, 36, 40))
    # body
    a.sphere(14, cy, 9 + (1 if squash > 0 else 0), 8 - squash, body)
    # horns
    horn = C(238, 222, 180)
    a.tri([(8, cy - 5), (10, cy - 7), (6, cy - 13)], horn)
    a.tri([(17, cy - 7), (20, cy - 5), (22, cy - 13)], horn)
    # face (looking right)
    eye(a, 15, cy - 2, 1)
    eye(a, 20, cy - 2, 1)
    a.rect(14, cy - 4, 16, cy - 4, C(90, 20, 24), top=True)  # angry brows
    a.rect(19, cy - 4, 21, cy - 4, C(90, 20, 24), top=True)
    a.rect(15, cy + 3, 21, cy + 3, C(60, 12, 18), top=True)  # mouth
    a.put(16, cy + 4, C(250, 245, 230), top=True)
    a.put(20, cy + 4, C(250, 245, 230), top=True)
    return a.image()


def spitter(frame):
    """Floating purple spore-eye that spits orbs."""
    a = Art(30, 38)
    bob = [0, -1, -2, -1][frame]
    cy = 12 + bob
    body = C(132, 72, 186)
    # dangling tendrils (wave per frame)
    for i, tx in enumerate((10, 15, 20)):
        for k in range(12):
            x = tx + math.sin(k * 0.6 + frame * 1.4 + i) * 1.3
            a.put(x, cy + 8 + k, C(96, 50, 140))
            if k % 3 == 0:
                a.put(x + 1, cy + 8 + k, C(120, 66, 170))
    # spikes
    for ang in range(0, 360, 45):
        r = math.radians(ang + frame * 6)
        a.tri([(15 + math.cos(r) * 8, cy + math.sin(r) * 8), (15 + math.cos(r + 0.35) * 8, cy + math.sin(r + 0.35) * 8),
               (15 + math.cos(r + 0.17) * 12, cy + math.sin(r + 0.17) * 12)], C(170, 110, 220))
    a.sphere(15, cy, 9, 9, body)
    # big eye looking right + spout
    a.sphere(18, cy - 1, 4.5, 4.5, C(240, 236, 228), top=True)
    a.rect(19, cy - 2, 21, cy, C(200, 40, 60), top=True)
    a.rect(20, cy - 1, 20, cy - 1, C(20, 6, 20), top=True)
    a.put(17, cy - 4, C(255, 255, 255), top=True)
    a.sphere(23, cy + 5, 2, 1.5, C(210, 150, 240))
    return a.image()


def brute(frame):
    """Hulking ogre with tusks and big fists."""
    a = Art(44, 44)
    step = [0, 1, 0, -1][frame]
    skin = C(150, 70, 58)
    # legs
    for lx, s in ((15, step), (27, -step)):
        a.sphere(lx, 39 - max(0, s), 4, 3, C(96, 52, 44))
    # back fist
    a.sphere(8, 27 - step, 5, 5, C(120, 56, 48))
    # body
    a.sphere(21, 25, 14, 12, skin)
    a.sphere(23, 29, 7, 6, C(178, 104, 84))  # belly
    a.rect(10, 31, 32, 32, C(70, 44, 30))  # belt
    a.rect(20, 31, 23, 32, C(196, 160, 70))  # buckle
    # head
    a.sphere(27, 11, 7, 6, skin)
    a.tri([(22, 7), (24, 5), (21, 1)], C(238, 222, 180))  # horns
    a.tri([(30, 5), (32, 7), (34, 1)], C(238, 222, 180))
    eye(a, 27, 10, 0, look=0)
    eye(a, 31, 10, 0, look=0)
    a.rect(26, 8, 28, 8, C(60, 20, 16), top=True)
    a.rect(30, 8, 32, 8, C(60, 20, 16), top=True)
    a.rect(27, 14, 32, 14, C(60, 16, 14), top=True)
    a.put(27, 13, C(250, 245, 225), top=True)  # tusks
    a.put(32, 13, C(250, 245, 225), top=True)
    # front fist (swings)
    a.sphere(36, 26 + step, 5, 5, skin)
    return a.image()


KINDS = {"grunt": grunt, "spitter": spitter, "brute": brute}


def main():
    out_dir = Path(__file__).resolve().parent.parent / "assets" / "sprites"
    for kind, fn in KINDS.items():
        frames = [fn(i) for i in range(4)]
        w, h = frames[0].size
        sheet = Image.new("RGBA", (w * 4, h), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            sheet.alpha_composite(f, (i * w, 0))
        sheet.save(out_dir / f"enemy_{kind}.png")
        print("wrote", out_dir / f"enemy_{kind}.png", sheet.size)


if __name__ == "__main__":
    main()
