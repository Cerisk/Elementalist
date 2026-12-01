"""
Elementalist - procedural pixel-art sprite sheet generator.

NOTE: the four HEROES now come from the concept-art sheet via tools/import_character_sheet.py.
This generator is only used for characters without hand-made art (currently Rook, the ally).
Its frames are converted to the game layout (6 cols x 4 rows of 64x80, see entity.gd).

Generates one PNG sheet per character into assets/sprites/<id>.png

Sheet layout (each frame FW x FH pixels):
    rows    = facing: 0 down (front), 1 left, 2 right, 3 up (back)
    columns = 0 idle, 1 walk A, 2 walk B, 3 cast (arm extended)
The character's feet touch y = FEET_Y inside every frame, centered on x = 16.

Run:  python tools/generate_sprites.py      (needs Pillow: pip install pillow)
Edit the CHARACTERS dict to recolor / restyle. Replace the PNGs with hand-drawn
art of the same layout at any time - the game only depends on the layout.
"""
from pathlib import Path
from PIL import Image

FW, FH = 32, 40          # frame size
OX, OY = 4, 5            # figure origin inside the frame (figure is 24 x 32)
FEET_Y = OY + 31         # = 36
DIRS = ["down", "left", "right", "up"]
FRAMES = ["idle", "walk1", "walk2", "cast"]
OUTLINE = (28, 20, 28, 255)
EYE_DARK = (25, 18, 30, 255)
WHITE = (250, 250, 245, 255)


def C(*rgb):
    return tuple(rgb) + (255,)


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


# Designs follow docs/art_reference_character_select.png
CHARACTERS = {
    # EARTH - steadfast burly monk: bald, heavy brows, two-tone ochre/brown robe with wide
    # sleeves and crossed lapels, black belt, sandals.
    "earth": dict(skin=C(214, 160, 112), hair=None, hair_style="bald",
                  top=C(204, 152, 50), bottom=C(112, 82, 46), shoes=C(150, 110, 70),
                  build="burly", eyes="small", lift=0, robe=28, lapel=C(112, 82, 46),
                  belt=C(38, 34, 36), belt_rows=2, belt_tail=True, brows=C(70, 45, 30)),
    # FIRE - battle-hungry, wild-eyed girl: messy red hair in a high ponytail, red sleeveless
    # top, red sash, arm wraps, dark baggy pants, boots.
    "fire": dict(skin=C(240, 196, 160), hair=C(176, 40, 34), hair_hi=C(222, 84, 58), hair_style="ponytail",
                 top=C(186, 40, 36), bottom=C(84, 66, 60), shoes=C(130, 58, 40),
                 build="normal", eyes="crazy", lift=0, bare_arms=True, wraps=C(110, 70, 52),
                 belt=C(214, 56, 44), belt_rows=2, belt_tail=True, baggy=True, brows=C(130, 30, 24)),
    # WATER - adventurous teenage boy: white sailor cap with blue band, brown hair, open blue
    # short-sleeve shirt over a white tee, shoulder bag, denim shorts, white socks, sneakers.
    "water": dict(skin=C(240, 198, 160), hair=C(112, 72, 42), cap=C(245, 245, 250), cap_band=C(50, 95, 190),
                  hair_style="cap", top=C(62, 112, 200), bottom=C(84, 116, 176), shoes=C(64, 64, 76),
                  build="normal", eyes="big", lift=0, bare_legs=True, shorts=True, socks=True,
                  open_shirt=True, bag=C(140, 100, 60), brows=C(112, 72, 42)),
    # WIND - serene, slender woman: long flowing purple hair, closed calm eyes, white robe with
    # lavender skirt and sash, floating lavender ribbons.
    "wind": dict(skin=C(242, 216, 198), hair=C(82, 60, 128), hair_dark=C(58, 42, 98), hair_style="long",
                 top=C(244, 242, 250), bottom=C(176, 156, 226), shoes=C(150, 130, 200),
                 build="slim", eyes="calm", lift=1, robe=29, belt=C(150, 122, 212), belt_rows=2,
                 ribbons=C(170, 150, 230), brows=C(58, 42, 98)),
    # ALLY - Rook the archer (NPC teammate): green hood, leather vest.
    "rook": dict(skin=C(225, 180, 140), hair=C(60, 110, 55), hair_style="hood",
                 top=C(130, 90, 55), bottom=C(50, 75, 45), shoes=C(95, 65, 40),
                 build="normal", eyes="small", lift=0, belt=C(70, 45, 30), brows=C(80, 55, 35)),
}


class Frame:
    def __init__(self):
        self.px = {}
        self.overlay = {}  # drawn after lighting/outline (soft, unoutlined details)

    def soft(self, x, y, c):
        X, Y = x + OX, y + OY
        if 0 <= X < FW and 0 <= Y < FH and (X, Y) not in self.px:
            self.overlay[(X, Y)] = c

    def put(self, x, y, c):
        X, Y = x + OX, y + OY
        if 0 <= X < FW and 0 <= Y < FH:
            self.px[(X, Y)] = c

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c)

    def erase(self, x, y):
        self.px.pop((x + OX, y + OY), None)

    def image(self, mirror=False):
        img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        for (x, y), c in self.px.items():
            img.putpixel((FW - 1 - x if mirror else x, y), c)
        img = finish(img)
        for (x, y), c in self.overlay.items():
            X = FW - 1 - x if mirror else x
            if img.getpixel((X, y))[3] == 0:
                img.putpixel((X, y), c)
        return img


def finish(img):
    """Simple lighting (light from top-left) + 1px dark outline."""
    w, h = img.size
    src = img.copy()
    opaque = lambda x, y: 0 <= x < w and 0 <= y < h and src.getpixel((x, y))[3] > 0
    for y in range(h):
        for x in range(w):
            c = src.getpixel((x, y))
            if c[3] == 0 or c in (EYE_DARK, WHITE):
                continue
            if not opaque(x + 1, y):
                img.putpixel((x, y), shade(c, 0.78))
            elif not opaque(x, y - 1):
                img.putpixel((x, y), shade(c, 1.12))
    out = img.copy()
    for y in range(h):
        for x in range(w):
            if img.getpixel((x, y))[3] == 0 and any(opaque(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), OUTLINE)
    return out


# ------------------------------------------------------------------ body parts

def dims(s):
    lift = s["lift"]
    H0 = 2 - lift           # head top
    T0 = 13 - lift          # torso top
    L0 = 23 - lift          # legs top
    return H0, T0, L0


def draw_legs_front(f, s, frame):
    H0, T0, L0 = dims(s)
    lw = {"burly": 4, "normal": 3, "slim": 2}[s["build"]]
    lx = 11 - lw if s["build"] != "slim" else 9
    legs = [(lx, lx + lw - 1, "walk1"), (23 - (lx + lw - 1), 23 - lx, "walk2")]
    for x0, x1, lifted in legs:
        up = 1 if frame == lifted else 0
        leg_c = s["skin"] if s.get("bare_legs") else s["bottom"]
        bx0, bx1 = (x0 - 1, x1 + 1) if s.get("baggy") else (x0, x1)
        f.rect(bx0, L0, bx1, 28 - up, leg_c)
        f.rect(x0, 29 - up, x1, 29 - up, leg_c)
        if s.get("shorts"):
            f.rect(x0, L0, x1, min(L0 + 2, 29 - up), s["bottom"])
        if s.get("socks"):
            f.rect(x0, 28 - up, x1, 29 - up, WHITE)
        f.rect(x0, 30 - up, x1, 31 - up, s["shoes"])


def draw_legs_side(f, s, frame):
    H0, T0, L0 = dims(s)
    leg_c = s["skin"] if s.get("bare_legs") else s["bottom"]
    if frame in ("idle", "cast"):
        f.rect(10 - (1 if s.get("baggy") else 0), L0, 13 + (1 if s.get("baggy") else 0), 29, leg_c)
        if s.get("shorts"):
            f.rect(10, L0, 13, L0 + 2, s["bottom"])
        if s.get("socks"):
            f.rect(10, 28, 13, 29, WHITE)
        f.rect(9, 30, 13, 31, s["shoes"])
        return
    back_c = shade(leg_c, 0.8)
    near_front = frame == "walk1"
    # back leg first, then front leg
    for which in ("back", "front"):
        is_front = which == "front"
        c = leg_c if is_front else back_c
        if is_front:
            f.rect(8, L0 + 1, 10, 29, c)
            f.rect(7, 30, 10, 31, s["shoes"] if near_front else shade(s["shoes"], 0.85))
        else:
            f.rect(13, L0 + 1, 15, 28, c)
            f.rect(13, 29, 16, 30, shade(s["shoes"], 0.85) if near_front else s["shoes"])
        if s.get("shorts"):
            f.rect(8 if is_front else 13, L0 + 1, 10 if is_front else 15, L0 + 2, s["bottom"])
        if s.get("socks"):
            f.rect(8 if is_front else 13, 28 if is_front else 27, 10 if is_front else 15, 29 if is_front else 28, WHITE)


def torso_x(s, side=False):
    bw = {"burly": 14, "normal": 10, "slim": 8}[s["build"]] if not side else {"burly": 10, "normal": 7, "slim": 6}[s["build"]]
    x0 = 12 - bw // 2 if not side else 12 - bw // 2
    return x0, x0 + bw - 1


def draw_torso(f, s, side=False, back=False):
    H0, T0, L0 = dims(s)
    x0, x1 = torso_x(s, side)
    f.rect(x0, T0, x1, 22 - s["lift"] + s["lift"], s["top"])
    if s.get("robe"):
        # long robe flares out over the legs
        f.rect(x0 - 1, 20, x1 + 1, s["robe"], s["bottom"])
    if s.get("skirt"):
        f.rect(x0 - 1, 19, x1 + 1, 23, s["bottom"])
    if s.get("belt"):
        by = 19 if s.get("skirt") else 20
        rows = s.get("belt_rows", 1)
        f.rect(x0 - (1 if s.get("robe") else 0), by - rows + 1, x1 + (1 if s.get("robe") else 0), by, s["belt"])
        if s.get("belt_tail"):
            tx = (x1 - 2) if not back else (x0 + 1)
            if side:
                tx = x0 + 1
            f.rect(tx, by + 1, tx + 1, by + 4, s["belt"])
    if s.get("lapel") and not back:
        if side:
            for i in range(5):
                f.put(x0 + 1 + i // 2, T0 + i, s["lapel"])
        else:
            for i in range(5):
                f.put(x0 + 2 + i, T0 + i, s["lapel"]); f.put(x0 + 3 + i, T0 + i, s["lapel"])
                f.put(x1 - 2 - i, T0 + i, s["lapel"]); f.put(x1 - 3 - i, T0 + i, s["lapel"])
    if s.get("open_shirt") and not back:
        if side:
            f.rect(x0, T0, x0 + 1, 22, WHITE)
        else:
            f.rect(10, T0, 13, 22, WHITE)
            f.put(9, T0, WHITE); f.put(14, T0, WHITE)
            f.rect(15, T0 + 3, 15, T0 + 4, shade(s["top"], 1.3))  # pocket
    if s.get("sash"):
        n = x1 - x0
        for i in range(n + 1):
            y = T0 + round(i * (20 - T0) / max(n, 1))
            xx = x0 + i if not back else x1 - i
            f.put(xx, y, s["sash"])
            f.put(xx, y + 1, s["sash"])
    if s.get("beads") and not back:
        if side:
            for i, y in enumerate(range(T0, T0 + 5)):
                f.put(x0 + (1 if i in (0, 4) else 0), y, s["beads"] if i % 2 == 0 else shade(s["beads"], 1.6))
        else:
            pts = [(8, T0 + 1), (8, T0 + 2), (9, T0 + 3), (10, T0 + 4), (11, T0 + 5), (12, T0 + 5),
                   (13, T0 + 4), (14, T0 + 3), (15, T0 + 2), (15, T0 + 1)]
            for i, (x, y) in enumerate(pts):
                f.put(x, y, s["beads"] if i % 2 == 0 else C(235, 210, 150))
    if s.get("drawstrings") and not back:
        if side:
            f.rect(x0, T0 + 1, x0, T0 + 3, WHITE)
        else:
            f.rect(11, T0 + 1, 11, T0 + 3, WHITE)
            f.rect(12, T0 + 1, 12, T0 + 3, WHITE)
        f.rect(x0, T0, x1, T0, shade(s["top"], 0.75))  # hood collar
    if s.get("scarf"):
        f.rect(x0 - 1, T0, x1 + 1, T0 + 1, s["scarf"])
        if side:
            f.rect(x1 + 1, T0 + 1, x1 + 4, T0 + 2, s["scarf"])   # blown back by the wind
            f.put(x1 + 5, T0 + 2, s["scarf"])
        elif not back:
            f.rect(x1 - 1, T0 + 2, x1, T0 + 7, s["scarf"])


def draw_arms_front(f, s, frame):
    H0, T0, L0 = dims(s)
    x0, x1 = torso_x(s)
    aw = 3 if s["build"] == "burly" else 2
    sleeve = s["skin"] if s.get("bare_arms") else s["top"]
    for side_i, (ax0, ax1) in enumerate(((x0 - aw, x0 - 1), (x1 + 1, x1 + aw))):
        if frame == "cast" and side_i == 1:
            # arm raised out to the side
            f.rect(x1 + 1, T0 + 1, x1 + 6, T0 + 2 + (1 if aw == 3 else 0), sleeve)
            f.rect(x1 + 6, T0, x1 + 7, T0 + 3, s["skin"])
            continue
        short = 1 if (frame == "walk1" and side_i == 0) or (frame == "walk2" and side_i == 1) else 0
        f.rect(ax0, T0 + 1, ax1, T0 + 6 - short, sleeve)
        if s.get("wraps"):
            f.rect(ax0, T0 + 4 - short, ax1, T0 + 6 - short, s["wraps"])
        f.rect(ax0, T0 + 7 - short, ax1, T0 + 8 - short, s["skin"])


def draw_arm_side(f, s, frame):
    H0, T0, L0 = dims(s)
    aw = 3 if s["build"] == "burly" else 2
    sleeve = s["skin"] if s.get("bare_arms") else s["top"]
    if frame == "cast":
        f.rect(4, T0 + 2, 11, T0 + 2 + aw - 1, sleeve)
        if s.get("wraps"):
            f.rect(4, T0 + 2, 6, T0 + 2 + aw - 1, s["wraps"])
        f.rect(2, T0 + 1, 4, T0 + 3 + (aw - 2), s["skin"])
        return
    ax = {"idle": 11, "walk1": 13, "walk2": 9}[frame]
    f.rect(ax, T0 + 1, ax + aw - 1, T0 + 6, sleeve)
    if s.get("wraps"):
        f.rect(ax, T0 + 4, ax + aw - 1, T0 + 6, s["wraps"])
    f.rect(ax, T0 + 7, ax + aw - 1, T0 + 8, s["skin"])


def draw_head_front(f, s, back=False):
    H0, T0, L0 = dims(s)
    H1 = H0 + 10
    sk = s["skin"]
    f.rect(6, H0, 17, H1, sk)
    for (x, y) in ((6, H0), (17, H0), (6, H1), (17, H1)):
        f.erase(x, y)
    f.rect(10, H1, 13, H1 + 1, shade(sk, 0.85))  # neck
    st = s["hair_style"]
    hc = s.get("hair")
    if st == "bald":
        f.put(8, H0 + 1, shade(sk, 1.15))
        f.put(9, H0 + 1, shade(sk, 1.15))
        if back:
            f.put(5, H0 + 5, sk); f.put(18, H0 + 5, sk)  # ears
        else:
            f.put(5, H0 + 5, sk); f.put(18, H0 + 5, sk)
    elif st == "messy":
        f.rect(6, H0, 17, H0 + 3, hc)
        f.rect(6, H0 + 4, 6, H0 + 7, hc); f.rect(17, H0 + 4, 17, H0 + 7, hc)
        for (x, y) in ((8, H0 - 1), (11, H0 - 1), (12, H0 - 2), (15, H0 - 1), (5, H0 + 2), (18, H0 + 3)):
            f.put(x, y, hc)
        if back:
            f.rect(6, H0, 17, H1 - 1, hc)
            f.put(7, H1, hc); f.put(16, H1, hc)
        else:
            for x in (7, 8, 10, 11, 13, 15, 16):
                f.put(x, H0 + 4, hc)
    elif st == "spiky":
        hi = s["hair_hi"]
        f.rect(5, H0, 18, H0 + 3, hc)
        f.rect(5, H0 + 4, 6, H0 + 9, hc); f.rect(17, H0 + 4, 18, H0 + 9, hc)
        spikes = [(5, H0 - 1), (7, H0 - 2), (7, H0 - 1), (10, H0 - 3), (10, H0 - 2), (10, H0 - 1), (13, H0 - 2),
                  (13, H0 - 1), (16, H0 - 2), (16, H0 - 1), (18, H0 - 1), (4, H0 + 3), (4, H0 + 7), (19, H0 + 3),
                  (19, H0 + 7), (3, H0 + 4), (20, H0 + 4), (5, H0 + 10), (18, H0 + 10)]
        for (x, y) in spikes:
            f.put(x, y, hc)
        for (x, y) in ((7, H0 - 2), (10, H0 - 3), (13, H0 - 2), (16, H0 - 2), (3, H0 + 4), (20, H0 + 4), (5, H0 - 1), (18, H0 - 1)):
            f.put(x, y, hi)
        if back:
            f.rect(5, H0, 18, H1, hc)
            f.put(8, H1 + 1, hc); f.put(12, H1 + 1, hc); f.put(15, H1 + 1, hc)
        else:
            for x in (6, 7, 9, 11, 12, 14, 16, 17):
                f.put(x, H0 + 4, hc)
            f.put(8, H0 + 3, hi); f.put(13, H0 + 3, hi)
    elif st == "long":
        f.rect(6, H0, 17, H0 + 2, hc)
        f.rect(5, H0 + 2, 6, H0 + 10, hc); f.rect(17, H0 + 2, 18, H0 + 10, hc)
        f.put(7, H0 - 1, hc); f.rect(8, H0 - 1, 15, H0 - 1, hc); f.put(16, H0 - 1, hc)
        if back:
            f.rect(5, H0, 18, H1, hc)
        else:
            for x in (6, 7, 8, 15, 16, 17):
                f.put(x, H0 + 3, hc)
            f.put(12, H0 + 1, s.get("hair_dark"))  # center part
    elif st == "ponytail":
        hi = s["hair_hi"]
        f.rect(6, H0, 17, H0 + 3, hc)
        f.rect(5, H0 + 2, 6, H0 + 9, hc); f.rect(17, H0 + 2, 18, H0 + 9, hc)
        f.put(4, H0 + 6, hc); f.put(19, H0 + 6, hc); f.put(5, H0 + 10, hc); f.put(18, H0 + 10, hc)
        # high ponytail flaring up and out
        f.rect(11, H0 - 2, 14, H0 - 1, hc); f.rect(13, H0 - 4, 16, H0 - 2, hc)
        f.rect(16, H0 - 5, 18, H0 - 3, hc); f.put(19, H0 - 5, hc); f.put(17, H0 - 6, hc); f.put(14, H0 - 5, hc)
        f.put(15, H0 - 4, hi); f.put(17, H0 - 5, hi); f.put(9, H0 + 1, hi); f.put(12, H0 + 1, hi)
        if back:
            f.rect(5, H0, 18, H1, hc)
            f.rect(10, H1 + 1, 13, H1 + 1, hc)
        else:
            for x in (6, 7, 8, 10, 11, 13, 15, 16, 17):
                f.put(x, H0 + 4, hc)
            f.put(9, H0 + 5, hc); f.put(14, H0 + 5, hc)
    elif st == "cap":
        cap, band = s["cap"], s["cap_band"]
        f.rect(6, H0 + 3, 17, H0 + 6, hc)                      # hair under the cap
        f.rect(5, H0 + 4, 6, H0 + 7, hc); f.rect(17, H0 + 4, 18, H0 + 7, hc)
        f.rect(6, H0 - 2, 17, H0 + 1, cap); f.rect(5, H0 - 1, 18, H0 + 1, cap)
        f.rect(5, H0 + 2, 18, H0 + 2, band); f.rect(5, H0 + 3, 18, H0 + 3, band)
        f.put(8, H0 - 1, shade(cap, 0.85)); f.put(15, H0 - 1, shade(cap, 0.85))
        if back:
            f.rect(6, H0 + 4, 17, H1 - 1, hc)
            f.rect(10, H0 + 4, 13, H0 + 8, band)               # bandana knot / tails
            f.put(11, H0 + 9, band); f.put(12, H0 + 9, band)
        else:
            f.rect(6, H0 + 4, 17, H0 + 4, hc)
            for x in (7, 8, 11, 15, 16):
                f.put(x, H0 + 5, hc)
    elif st == "hood":
        f.rect(5, H0 - 1, 18, H0 + 3, hc)
        f.rect(5, H0 + 4, 6, H1 + 1, hc); f.rect(17, H0 + 4, 18, H1 + 1, hc)
        f.put(12, H0 - 2, hc)
        if back:
            f.rect(5, H0 - 1, 18, H1 + 2, hc)
            f.rect(9, H1 + 2, 14, H1 + 4, hc)  # hood tip
    if not back:
        draw_face_front(f, s)


def draw_long_hair_back_layer(f, s, side=False):
    """Long hair that hangs behind the body (drawn before torso in front/side views)."""
    if s["hair_style"] != "long":
        return
    H0, T0, L0 = dims(s)
    hd = s.get("hair_dark", s["hair"])
    if side:
        f.rect(12, H0 + 2, 17, H0 + 18, hd)
        f.rect(16, H0 + 14, 18, H0 + 19, hd)
    else:
        f.rect(5, H0 + 4, 18, H0 + 17, hd)


def draw_face_front(f, s):
    H0, T0, L0 = dims(s)
    ey = H0 + 5
    e = s["eyes"]
    br = s.get("brows", EYE_DARK)
    if e == "small":
        f.rect(8, ey - 2, 10, ey - 2, br); f.rect(13, ey - 2, 15, ey - 2, br)
        f.rect(9, ey - 1, 9, ey, EYE_DARK); f.rect(14, ey - 1, 14, ey, EYE_DARK)
        f.rect(11, ey + 3, 12, ey + 3, shade(s["skin"], 0.7))
    elif e == "big":
        f.rect(8, ey - 1, 9, ey + 1, WHITE); f.rect(14, ey - 1, 15, ey + 1, WHITE)
        f.rect(9, ey, 9, ey + 1, EYE_DARK); f.rect(14, ey, 14, ey + 1, EYE_DARK)
        f.rect(8, ey - 2, 9, ey - 2, br); f.rect(14, ey - 2, 15, ey - 2, br)
        f.rect(11, ey + 3, 12, ey + 3, shade(s["skin"], 0.6))
    elif e == "crazy":
        f.rect(7, ey - 1, 9, ey + 1, WHITE); f.rect(14, ey - 1, 16, ey + 1, WHITE)
        f.put(8, ey, (200, 20, 20, 255)); f.put(15, ey, (200, 20, 20, 255))
        f.put(7, ey - 2, br); f.put(8, ey - 3, br); f.put(9, ey - 3, br)
        f.put(16, ey - 2, br); f.put(15, ey - 3, br); f.put(14, ey - 3, br)
        f.rect(9, ey + 3, 14, ey + 3, EYE_DARK)
        f.rect(10, ey + 3, 13, ey + 3, WHITE)
        f.rect(10, ey + 4, 13, ey + 4, EYE_DARK)
    elif e == "calm":
        f.rect(8, ey, 10, ey, shade(s["skin"], 0.8)); f.rect(13, ey, 15, ey, shade(s["skin"], 0.8))
        f.rect(8, ey + 1, 10, ey + 1, EYE_DARK); f.rect(13, ey + 1, 15, ey + 1, EYE_DARK)
        f.put(7, ey + 1, EYE_DARK); f.put(16, ey + 1, EYE_DARK)
        f.rect(11, ey + 3, 12, ey + 3, (205, 130, 130, 255))


def draw_head_side(f, s):
    """Facing LEFT."""
    H0, T0, L0 = dims(s)
    H1 = H0 + 10
    sk = s["skin"]
    f.rect(7, H0, 16, H1, sk)
    for (x, y) in ((7, H0), (16, H0), (7, H1), (16, H1)):
        f.erase(x, y)
    f.put(6, H0 + 6, sk)  # nose
    f.rect(11, H1, 13, H1 + 1, shade(sk, 0.85))
    st = s["hair_style"]
    hc = s.get("hair")
    if st == "bald":
        f.put(9, H0 + 1, shade(sk, 1.15)); f.put(10, H0 + 1, shade(sk, 1.15))
        f.put(13, H0 + 5, shade(sk, 0.8)); f.put(13, H0 + 6, shade(sk, 0.8))  # ear
    elif st == "messy":
        f.rect(7, H0, 16, H0 + 3, hc)
        f.rect(12, H0 + 4, 16, H0 + 7, hc)
        f.put(7, H0 + 4, hc); f.put(8, H0 + 4, hc)
        f.put(9, H0 - 1, hc); f.put(13, H0 - 1, hc); f.put(17, H0 + 2, hc); f.put(17, H0 + 5, hc)
    elif st == "spiky":
        hi = s["hair_hi"]
        f.rect(6, H0, 17, H0 + 3, hc)
        f.rect(12, H0 + 4, 17, H0 + 9, hc)
        f.rect(6, H0 + 3, 7, H0 + 4, hc)
        for (x, y) in ((8, H0 - 1), (10, H0 - 2), (10, H0 - 1), (13, H0 - 2), (13, H0 - 1), (15, H0 - 1),
                       (18, H0 + 1), (19, H0 + 2), (18, H0 + 4), (18, H0 + 7), (19, H0 + 8), (13, H0 + 10)):
            f.put(x, y, hc)
        for (x, y) in ((10, H0 - 2), (13, H0 - 2), (19, H0 + 2), (19, H0 + 8)):
            f.put(x, y, hi)
    elif st == "long":
        f.rect(7, H0, 16, H0 + 2, hc)
        f.rect(12, H0 + 3, 17, H0 + 10, hc)
        f.rect(7, H0 + 3, 8, H0 + 3, hc)
        f.rect(8, H0 - 1, 15, H0 - 1, hc)
    elif st == "ponytail":
        hi = s["hair_hi"]
        f.rect(7, H0, 16, H0 + 3, hc)
        f.rect(12, H0 + 3, 17, H0 + 9, hc)
        f.rect(6, H0 + 3, 8, H0 + 4, hc)
        f.rect(14, H0 - 2, 17, H0, hc); f.rect(16, H0 - 4, 19, H0 - 1, hc); f.rect(19, H0 - 3, 20, H0 - 2, hc)
        f.put(18, H0 + 10, hc); f.put(17, H0 - 3, hi); f.put(10, H0 + 1, hi)
    elif st == "cap":
        cap, band = s["cap"], s["cap_band"]
        f.rect(11, H0 + 3, 16, H0 + 7, hc)
        f.rect(7, H0 + 4, 8, H0 + 4, hc)
        f.rect(6, H0 - 2, 17, H0 + 1, cap)
        f.rect(6, H0 + 2, 17, H0 + 3, band)
        f.rect(17, H0 + 3, 19, H0 + 5, band)                  # bandana tail
    elif st == "hood":
        f.rect(6, H0 - 1, 17, H0 + 3, hc)
        f.rect(11, H0 + 4, 17, H1 + 2, hc)
        f.rect(16, H1 + 2, 18, H1 + 4, hc)
    # face
    ey = H0 + 5
    e = s["eyes"]
    br = s.get("brows", EYE_DARK)
    if e == "small":
        f.rect(7, ey - 2, 9, ey - 2, br); f.rect(8, ey - 1, 8, ey, EYE_DARK)
        f.put(8, ey + 3, shade(sk, 0.7))
    elif e == "big":
        f.rect(8, ey - 1, 9, ey + 1, WHITE); f.rect(8, ey, 8, ey + 1, EYE_DARK)
        f.rect(8, ey - 2, 9, ey - 2, br); f.put(8, ey + 3, shade(sk, 0.6))
    elif e == "crazy":
        f.rect(7, ey - 1, 9, ey + 1, WHITE); f.put(7, ey, (200, 20, 20, 255))
        f.put(8, ey - 3, br); f.put(9, ey - 3, br); f.put(7, ey - 2, br)
        f.rect(7, ey + 3, 9, ey + 3, WHITE); f.put(10, ey + 3, EYE_DARK); f.rect(7, ey + 4, 9, ey + 4, EYE_DARK)
    elif e == "calm":
        f.rect(8, ey, 9, ey, shade(sk, 0.8)); f.rect(7, ey + 1, 9, ey + 1, EYE_DARK)
        f.put(8, ey + 3, (205, 130, 130, 255))


def draw_accessories(f, s, direction, frame):
    H0, T0, L0 = dims(s)
    x0, x1 = torso_x(s, side=direction in ("left", "right"))
    wave = {"idle": 0, "walk1": 1, "walk2": -1, "cast": 1}[frame]
    if s.get("bag"):
        b = s["bag"]
        if direction == "down":
            for i in range(8):
                f.put(x1 - i, T0 + i, shade(b, 0.8))          # strap across the chest
            f.rect(x0 - 3, 19, x0, 22, b); f.rect(x0 - 3, 19, x0, 19, shade(b, 0.8))
        elif direction == "up":
            for i in range(8):
                f.put(x0 + i, T0 + i, shade(b, 0.8))
            f.rect(x1, 19, x1 + 3, 22, b)
        else:
            f.rect(x1 - 1, 18, x1 + 2, 21, b)                 # bag rests on the back hip
    if s.get("ribbons"):
        r = s["ribbons"]
        rd = shade(r, 0.8)
        # flowing ribbon loops (soft, no outline) - a sine-like curve on each side
        import math
        ph = {"idle": 0.0, "walk1": 0.8, "walk2": -0.8, "cast": 1.6}[frame]
        def curve(x_at, y0, length, amp, dirx):
            for k in range(length):
                y = y0 + k
                x = x_at + dirx * round(amp * math.sin(k * 0.7 + ph))
                f.soft(x, y, r)
                f.soft(x + dirx, y, rd)
        if direction in ("down", "up"):
            curve(2, T0 + 1, 11, 1.6, -1)
            curve(21, T0 + 1, 11, 1.6, 1)
        else:
            for k in range(8):
                x = x1 + 2 + k
                y = T0 + 4 + round(1.6 * math.sin(k * 0.8 + ph))
                f.soft(x, y, r); f.soft(x, y + 1, rd)


# ------------------------------------------------------------------ assemble

def build_frame(s, direction, frame):
    f = Frame()
    if direction == "down":
        draw_long_hair_back_layer(f, s)
        draw_legs_front(f, s, frame)
        draw_torso(f, s)
        draw_arms_front(f, s, frame)
        draw_head_front(f, s)
        draw_accessories(f, s, direction, frame)
        return f.image()
    if direction == "up":
        draw_legs_front(f, s, frame)
        draw_arms_front(f, s, frame)
        draw_torso(f, s, back=True)
        draw_head_front(f, s, back=True)
        if s["hair_style"] == "long":
            H0, T0, L0 = dims(s)
            f.rect(7, H0 + 10, 16, H0 + 16, s["hair"])
            f.rect(8, H0 + 17, 15, H0 + 17, s["hair"])
        draw_accessories(f, s, direction, frame)
        return f.image()
    # side (left), right = mirror
    draw_long_hair_back_layer(f, s, side=True)
    draw_legs_side(f, s, frame)
    draw_torso(f, s, side=True)
    draw_head_side(f, s)
    draw_arm_side(f, s, frame)
    draw_accessories(f, s, "left", frame)
    return f.image(mirror=(direction == "right"))


def build_sheet(cid):
    s = CHARACTERS[cid]
    sheet = Image.new("RGBA", (FW * len(FRAMES), FH * len(DIRS)), (0, 0, 0, 0))
    for r, d in enumerate(DIRS):
        for c, fr in enumerate(FRAMES):
            sheet.paste(build_frame(s, d, fr), (c * FW, r * FH))
    return sheet


def main():
    root = Path(__file__).resolve().parent.parent
    out = root / "assets" / "sprites"
    out.mkdir(parents=True, exist_ok=True)
    for cid in GENERATED:
        to_game_layout(build_sheet(cid)).save(out / f"{cid}.png")
        print("wrote", out / f"{cid}.png")


GENERATED = []  # heroes: tools/import_character_sheet.py; ally: assets/sprites/penguin_engineer.png
# (add "rook" back here to regenerate the old placeholder archer)


def to_game_layout(sheet):
    """32x40 4-col (idle, walkA, walkB, cast) -> 64x80 6-col (idle, walk1-4, cast), 2x nearest."""
    out = Image.new("RGBA", (64 * 6, 80 * 4), (0, 0, 0, 0))
    src_cols = [0, 1, 0, 2, 0, 3]
    for r in range(4):
        for c, sc in enumerate(src_cols):
            fr = sheet.crop((sc * FW, r * FH, sc * FW + FW, r * FH + FH)).resize((64, 80), Image.NEAREST)
            out.alpha_composite(fr.crop((0, 0, 64, 76)), (c * 64, r * 80 + 4))  # feet 72 -> 76
    return out


if __name__ == "__main__":
    main()
