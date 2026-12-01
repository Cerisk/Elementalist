"""
Elementalist - import the hero art from the concept sprite sheet.

Input : docs/art_character_sprite_sheet.png  (transparent PNG, 4 character columns:
        name tab, portrait, 3 front frames, 3 back frames, 2 side-idle frames (facing right),
        4 side-walk frames (facing right))
Output: assets/sprites/<id>.png   game sheet, 6 columns x 4 rows of 64x80 frames
            columns: 0 idle, 1-4 walk cycle, 5 cast      rows: down, left, right, up
            feet at y = 76 (see entity.gd: FRAME / FEET_Y / SPRITE_SCALE)
        assets/portraits/<id>.png  select-screen portraits (200 px tall for the tallest)

Run:  python tools/import_character_sheet.py      (needs Pillow, numpy, scipy)
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "docs" / "art_character_sprite_sheet.png"
IDS = ["earth", "fire", "water", "wind"]  # left-to-right columns in the sheet
FW, FH, FEET = 64, 80, 76
HERO_HEIGHT = 70  # on-screen height (px) of the front idle frame
PORTRAIT_H = 200


def clean(crop: Image.Image) -> Image.Image:
    """Remove faint alpha noise and the gray floor shadow (flood-filled from outside the outline)."""
    a = np.array(crop).astype(int)
    rgb, al = a[:, :, :3], a[:, :, 3]
    al[al < 40] = 0
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    bright = rgb.mean(axis=2)
    h = a.shape[0]
    grayish = (sat < 24) & (bright > 95) & (bright < 215)
    grayish[: int(h * 0.75)] = False  # shadows only live near the feet
    passable = (al == 0) | grayish
    lab, _ = ndimage.label(passable)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    outside = np.isin(lab, list(border))
    al[outside & grayish] = 0
    a[:, :, 3] = al
    out = Image.fromarray(a.astype(np.uint8), "RGBA")
    bb = out.getbbox()
    return out.crop(bb)


def resize(img: Image.Image, f: float) -> Image.Image:
    w, h = max(1, round(img.width * f)), max(1, round(img.height * f))
    r = np.array(img.resize((w, h), Image.LANCZOS)).astype(int)
    r[:, :, 3] = np.where(r[:, :, 3] > 110, 255, 0)  # crisp pixel-art edges
    return Image.fromarray(r.astype(np.uint8), "RGBA")


def segment(sheet: Image.Image):
    al = np.array(sheet)[:, :, 3] > 40
    lab, _ = ndimage.label(ndimage.binary_dilation(al, iterations=2))
    boxes = []
    for sl in ndimage.find_objects(lab):
        if (sl[0].stop - sl[0].start) * (sl[1].stop - sl[1].start) > 600:
            boxes.append((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop))
    return boxes


def main():
    sheet = Image.open(SRC).convert("RGBA")
    col_w = sheet.width / 4
    groups = {cid: [] for cid in IDS}
    for b in segment(sheet):
        cx = (b[0] + b[2]) / 2
        groups[IDS[int(cx // col_w)]].append(b)

    portraits = {}
    for cid, boxes in groups.items():
        boxes.sort(key=lambda b: b[1])
        # rows by vertical position: tab, portrait, front x3, back x3, side x2, walk x4
        rows, cur = [], []
        for b in boxes:
            if cur and b[1] - cur[0][1] > 40:
                rows.append(sorted(cur)); cur = []
            cur.append(b)
        rows.append(sorted(cur))
        assert [len(r) for r in rows] == [1, 1, 3, 3, 2, 4], (cid, [len(r) for r in rows])
        _, portrait, front, back, side, walk = rows
        get = lambda b: clean(sheet.crop(b))
        front, back, side, walk = [get(b) for b in front], [get(b) for b in back], [get(b) for b in side], [get(b) for b in walk]
        portraits[cid] = get(portrait[0])

        f = HERO_HEIGHT / front[1].height
        frames = {  # row -> [idle, walk1..4, cast]
            0: [front[1], front[0], front[1], front[2], front[1], front[1]],
            2: [side[0], walk[0], walk[1], walk[2], walk[3], side[1]],
            3: [back[1], back[0], back[1], back[2], back[1], back[1]],
        }
        frames[1] = [im.transpose(Image.FLIP_LEFT_RIGHT) for im in frames[2]]
        out = Image.new("RGBA", (FW * 6, FH * 4), (0, 0, 0, 0))
        for row, ims in frames.items():
            for col, im in enumerate(ims):
                s = resize(im, f)
                if s.width > FW or s.height > FEET:
                    s = resize(im, f * min(FW / s.width, FEET / s.height))
                out.alpha_composite(s, (col * FW + (FW - s.width) // 2, row * FH + FEET - s.height))
        dst = ROOT / "assets" / "sprites" / f"{cid}.png"
        out.save(dst)
        print("wrote", dst)

    tallest = max(p.height for p in portraits.values())
    for cid, p in portraits.items():
        dst = ROOT / "assets" / "portraits" / f"{cid}.png"
        resize(p, PORTRAIT_H / tallest).save(dst)
        print("wrote", dst)


if __name__ == "__main__":
    main()
