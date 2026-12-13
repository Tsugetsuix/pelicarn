"""Concept sheets composed from the renders. python3 sheets.py [ship|creatures|islands|palette|all]"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import paint as P

WORK = P.WORK
OUT = os.path.join(WORK, "sheets")
BG_TOP = (0.13, 0.16, 0.24)
BG_BOT = (0.27, 0.22, 0.24)


def background(w, h, top=BG_TOP, bot=BG_BOT, seed=1):
    g = P.vertical_gradient(h, w, [(0, top), (1, bot)])
    n = P._fbm2(h, w, 300, 4, seed)
    g = g * (0.92 + 0.16 * n[..., None])
    return P.to_image(P.vignette(g, 0.4)).convert("RGBA")


def painted(im, brush=2, glow=False):
    """Kuwahara + light bloom on a transparent render, keeping its alpha."""
    arr = np.asarray(im.convert("RGBA")).astype(np.float32) / 255
    rgb, a = arr[..., :3], arr[..., 3:]
    if brush:
        rgb = P.kuwahara(rgb, brush)
    if glow:
        rgb = P.bloom(rgb, 0.8, max(8, im.width // 60), 0.8)
    rgb = P.grade(rgb, sat=1.08)
    out = np.concatenate([rgb, a], -1)
    return P.to_image(out)


def fit_into(im, w, h):
    im = im.crop(im.getbbox()) if im.getbbox() else im
    s = min(w / im.width, h / im.height)
    return im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS)


def paste_center(canvas, im, box, shadow=True):
    x0, y0, x1, y1 = box
    im = fit_into(im, x1 - x0, y1 - y0)
    x = x0 + (x1 - x0 - im.width) // 2
    y = y0 + (y1 - y0 - im.height) // 2
    if shadow:
        full = Image.new("L", canvas.size, 0)
        full.paste(im.split()[3], (x + 6, y + 18))
        a = full.filter(ImageFilter.GaussianBlur(18))
        sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        sh.putalpha(a.point(lambda v: int(v * 0.35)))
        canvas.alpha_composite(sh)
    canvas.alpha_composite(im, (x, y))
    return (x, y, x + im.width, y + im.height)


def card(canvas, box, r):
    ov = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(ov).rounded_rectangle(box, r, fill=(255, 248, 235, 20), outline=(255, 240, 210, 60), width=2)
    canvas.alpha_composite(ov)


def swatches(canvas, xy, colors, size=70, label_size=18):
    x, y = xy
    d = ImageDraw.Draw(canvas)
    f = P.font(label_size, 600, serif=False)
    for name, c in colors:
        d.rounded_rectangle((x, y, x + size, y + size), 10, fill=tuple(int(v * 255) for v in c), outline=(250, 240, 220), width=2)
        d.text((x + size / 2, y + size + 8), name, font=f, fill=(235, 225, 205), anchor="ma")
        x += size + 34


def ship_sheet():
    W, H = 3200, 1720
    c = background(W, H)
    P.sheet_header(c, "Pelicarn airship: concept A", "One pelican, one silhouette. A proposal to improve on the current ship; not in the game yet.", 64)
    three = painted(Image.open(os.path.join(WORK, "ship_three.png")))
    paste_center(c, three, (40, 200, 1900, 1240))
    side = painted(Image.open(os.path.join(WORK, "ship_side.png")))
    paste_center(c, side, (1960, 210, 3160, 720))
    P.text(c, (1980, 700), "Side", 30, weight=700)
    front = painted(Image.open(os.path.join(WORK, "ship_front.png")))
    paste_center(c, front, (1960, 760, 2520, 1240))
    P.text(c, (1980, 1220), "Front", 30, weight=700)
    night = painted(Image.open(os.path.join(WORK, "ship_night.png")), glow=True)
    paste_center(c, night, (2560, 760, 3160, 1240))
    P.text(c, (2580, 1220), "Night: the eyes and portholes glow", 26, weight=700)
    notes = [
        ("One silhouette", "Hull = the pelican's body, neck rises to the head room, the beak reaches over the bow. Reads as a pelican even as a tiny shape on the horizon or a store capsule."),
        ("Eyes are windows", "The head room's round brass windows are the eyes: calm and kind by day, warm lamps at night. No cartoon pupils or blush."),
        ("The pouch is the hold", "A stitched leather pouch under the beak is the cargo hold and the boarding ramp (the game's beak ramp)."),
        ("Fan wings", "Canvas on brass ribs, dark tips like a real pelican's flight feathers. Open while flying, folded at the dock: a clear 'we are flying' signal."),
        ("Greenhouse pens", "A glass pavilion amidships holds the creature pens: the rescue centre is visible from outside."),
        ("Cream gasbag", "Warm canvas with leather straps instead of candy stripes; tail-feather fins. Grounded, crafted, still friendly."),
    ]
    x, y = 60, 1290
    for i, (t, b) in enumerate(notes):
        col = i % 3
        row = i // 3
        P.label_box(c, (60 + col * 1040, 1290 + row * 210), t, b, width=1000, title_size=34, body_size=24)
    swatches(c, (2050, 60), [("feather", (0.88, 0.82, 0.70)), ("planks", (0.55, 0.30, 0.13)), ("brass", (0.80, 0.56, 0.26)),
                             ("teal", (0.08, 0.30, 0.32)), ("beak", (0.95, 0.66, 0.30)), ("pouch", (0.86, 0.46, 0.28)), ("wingtip", (0.16, 0.15, 0.15))], size=64)
    os.makedirs(OUT, exist_ok=True)
    c.convert("RGB").save(os.path.join(OUT, "concept_ship.jpg"), quality=92)


FAMILIES = None


def creature_sheet():
    import re
    src = open(os.path.join(P.HERE, "..", "..", "..", "game", "scripts", "data", "creature_families.gd")).read()
    fam = dict(re.findall(r'"(\w+)":\s*"(hopper|burrower|runner|swimmer|climber|shell|night|legendary)"', src))
    names = {}
    cat = os.path.join(P.HERE, "..", "..", "..", "game", "scripts", "data", "species_catalogue.gd")
    if os.path.exists(cat):
        txt = open(cat).read()
        for m in re.finditer(r'"(\w+)":\s*\{[^{}]*?"name":\s*"([^"]+)"', txt):
            names[m.group(1)] = m.group(2)
    db = open(os.path.join(P.HERE, "..", "..", "..", "game", "scripts", "data", "species_db.gd")).read()
    for m in re.finditer(r'"(\w+)":\s*\{[^{}]*?"name":\s*"([^"]+)"', db):
        names.setdefault(m.group(1), m.group(2))
    shots = os.path.join(WORK, "creatures")
    ids = sorted(f[:-4] for f in os.listdir(shots) if f.endswith(".png"))
    order = ["hopper", "runner", "burrower", "climber", "swimmer", "shell", "night", "legendary"]
    titles = {"hopper": "Hoppers & birds", "runner": "Runners", "burrower": "Burrowers", "climber": "Climbers",
              "swimmer": "Swimmers", "shell": "Shells", "night": "Night folk", "legendary": "Legendaries"}
    groups = {k: [] for k in order}
    for i in ids:
        groups.setdefault(fam.get(i, "hopper"), []).append(i)
    cols = 10
    cell = 300
    rows = sum((len(v) + cols - 1) // cols for v in groups.values() if v)
    W = 120 + cols * cell
    H = 240 + rows * (cell + 40) + sum(70 for v in groups.values() if v) + 60
    c = background(W, H, top=(0.16, 0.20, 0.22), bot=(0.24, 0.22, 0.18))
    P.sheet_header(c, "Creature field guide", f"All {len(ids)} rescue species, grouped by how they behave in the wild. Lit like the concept art.", 64)
    y = 220
    d = ImageDraw.Draw(c)
    fn = P.font(22, 600, serif=False)
    for g in order:
        lst = groups.get(g) or []
        if not lst:
            continue
        P.text(c, (60, y), titles[g], 40, weight=750, fill=(255, 214, 150))
        y += 70
        for k, cid in enumerate(lst):
            col = k % cols
            if col == 0 and k:
                y += cell + 40
            x = 60 + col * cell
            card(c, (x + 8, y, x + cell - 8, y + cell - 8), 22)
            im = painted(Image.open(os.path.join(shots, cid + ".png")), brush=1)
            paste_center(c, im, (x + 22, y + 14, x + cell - 22, y + cell - 40), shadow=True)
            d = ImageDraw.Draw(c)
            d.text((x + cell // 2, y + cell - 30), names.get(cid, cid.replace("_", " ").title()), font=fn, fill=(240, 230, 210), anchor="mm")
        y += cell + 40
    c = c.crop((0, 0, W, y + 20))
    os.makedirs(OUT, exist_ok=True)
    c.convert("RGB").save(os.path.join(OUT, "concept_creatures.jpg"), quality=90)


if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "all"
    if which in ("ship", "all"):
        ship_sheet()
    if which in ("creatures", "all"):
        creature_sheet()


ISLANDS = [
    ("puffin", "Puffin Isle (home)", "Hearthwater. Green sea cliffs, a lighthouse headland, a few white cottages and sea stacks. First impression of the game: sunny, breezy, safe."),
    ("saltmere", "Saltmere Harbour", "Hearthwater. A town stacked up the hill to the quay: tall narrow houses, warm windows at dusk, jetties and small boats."),
    ("cloudreach", "Cloudreach Isles", "Skyreach. Floating islets with rocky roots above a sea of cloud, joined by rope bridges. Lilac light, the brightest sky in the game."),
    ("crags", "Eagle Crags", "Frostcrown. Snowy peaks over dark pines, cold clear light, low cloud caught on the slopes. (Rock needs more contrast: a first pass.)"),
]


def islands_sheet():
    W, H = 3200, 2160
    c = background(W, H, top=(0.12, 0.15, 0.22), bot=(0.20, 0.18, 0.20))
    P.sheet_header(c, "Key islands: mood", "Each sea gets its own light and colour. Big skies, haze and clouds carry the mood (Aloft-like), shapes stay simple.", 64)
    cw, ch = 1500, 844
    for i, (iid, title, body) in enumerate(ISLANDS):
        path = os.path.join(WORK, f"island_{iid}_final.png")
        if not os.path.exists(path):
            continue
        im = Image.open(path).convert("RGBA").resize((cw, ch), Image.LANCZOS)
        x = 70 + (i % 2) * (cw + 60)
        y = 200 + (i // 2) * (ch + 120)
        mask = Image.new("L", (cw, ch), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, cw - 1, ch - 1), 24, fill=255)
        c.paste(im, (x, y), mask)
        P.label_box(c, (x + 24, y + ch - 150), title, body, width=900, title_size=34, body_size=22)
    os.makedirs(OUT, exist_ok=True)
    c.convert("RGB").save(os.path.join(OUT, "concept_islands.jpg"), quality=92)


CREW_NOTES = [
    ("maren", "Old Maren", "Fisher on Puffin Isle. Slate blue oilskin, mustard sou'wester, rust scarf."),
    ("bo", "Bo", "Cook. Off-white galley whites, rust bandana, warm brown trousers."),
    ("nell", "Nell", "Engineer. Moss green work coat, leather tool belt, brass and soot."),
    ("archivist", "Wren", "Archivist. Plum long coat, brass trim, glasses: the scholar of the ship."),
    ("ada", "Dr. Ada", "Ship's doctor. Clean linen coat with teal trim; the sick bay's colour."),
    ("juno", "Juno", "Navigator. Olive field coat, map satchel, sea-blue scarf."),
]


def crew_sheet():
    W, H = 3200, 1800
    c = background(W, H, top=(0.14, 0.15, 0.20), bot=(0.26, 0.21, 0.18))
    P.sheet_header(c, "Crew: costume palette pass", "Today's character models, re-dressed in one grounded palette: earthy bases, one warm accent each, shared brass and leather.", 64)
    cw = 500
    d = ImageDraw.Draw(c)
    for i, (pid, name, note) in enumerate(CREW_NOTES):
        p = os.path.join(WORK, "chars", pid + ".png")
        if not os.path.exists(p):
            continue
        x = 70 + i * (cw + 18)
        card(c, (x, 200, x + cw, 1290), 26)
        im = painted(Image.open(p), brush=1)
        paste_center(c, im, (x + 30, 230, x + cw - 30, 1270))
        d = ImageDraw.Draw(c)
        P.label_box(c, (x, 1320), name, note, width=cw, title_size=34, body_size=22)
    notes = ("What to improve next (proposals): chunkier hands and boots, slightly bigger heads and softer faces, "
             "one signature prop per role (ladle, wrench, ledger, stethoscope, chart tube) so each reads from across the deck, "
             "and no fully saturated cyan, magenta or yellow coats.")
    P.label_box(c, (70, 1560), "Direction", notes, width=3060, title_size=34, body_size=24)
    os.makedirs(OUT, exist_ok=True)
    c.convert("RGB").save(os.path.join(OUT, "concept_crew.jpg"), quality=92)


if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] in ("islands", "crew", "all"):
    if sys.argv[1] in ("islands", "all"):
        islands_sheet()
    if sys.argv[1] in ("crew", "all"):
        crew_sheet()
