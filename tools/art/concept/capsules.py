"""Steam store / library art and the title card from the finished key art + logo.

python3 capsules.py  (needs key_final.png, tall_final.png, logo_full.png, logo_notag.png in CONCEPT_OUT)
Writes everything into CONCEPT_OUT/steam/.
Sizes (Steamworks, 2025 capsule update): header 920x430, small 462x174, main 1232x706,
vertical 748x896, library capsule 600x900, library header 920x430, library hero 3840x1240 (no text),
library logo 1280x720 (transparent), page background 1438x810, community icon 184x184.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

import paint as P

WORK = P.WORK
OUT = os.path.join(WORK, "steam")


def crop(im, size, focus=(0.5, 0.5), zoom=1.0):
    """Cover-crop im to size around a focus point (0..1), zoom > 1 crops tighter."""
    W, H = size
    s = max(W / im.width, H / im.height) * zoom
    r = im.resize((int(im.width * s + 0.5), int(im.height * s + 0.5)), Image.LANCZOS)
    x = int(min(max(focus[0] * r.width - W / 2, 0), r.width - W))
    y = int(min(max(focus[1] * r.height - H / 2, 0), r.height - H))
    return r.crop((x, y, x + W, y + H))


def place_logo(im, logo, box, glow=True):
    """Fit logo into box (x0, y0, x1, y1) with a soft dark glow behind for legibility."""
    x0, y0, x1, y1 = box
    bw, bh = x1 - x0, y1 - y0
    s = min(bw / logo.width, bh / logo.height)
    lg = logo.resize((max(1, int(logo.width * s)), max(1, int(logo.height * s))), Image.LANCZOS)
    px = x0 + (bw - lg.width) // 2
    py = y0 + (bh - lg.height) // 2
    if glow:
        full = Image.new("L", im.size, 0)
        full.paste(lg.split()[3], (px, py))
        a = full.filter(ImageFilter.GaussianBlur(max(4, lg.height // 8)))
        g = Image.new("RGBA", im.size, (24, 12, 20, 0))
        g.putalpha(a.point(lambda v: int(v * 0.5)))
        im.alpha_composite(g)
    im.alpha_composite(lg, (px, py))
    return im


def shade_side(im, side="left", amount=0.45, width=0.55, color=(18, 10, 22)):
    W, H = im.size
    x = np.linspace(0, 1, W)
    if side == "left":
        f = np.clip(1 - x / width, 0, 1) ** 1.5 * amount
    elif side == "right":
        f = np.clip((x - (1 - width)) / width, 0, 1) ** 1.5 * amount
    elif side == "bottom":
        y = np.linspace(0, 1, H)
        f = np.clip((y - (1 - width)) / width, 0, 1) ** 1.5 * amount
        a = (np.repeat(f[:, None], W, axis=1) * 255).astype(np.uint8)
        ov = Image.new("RGBA", im.size, (*color, 0))
        ov.putalpha(Image.fromarray(a))
        im.alpha_composite(ov)
        return im
    else:
        y = np.linspace(0, 1, H)
        f = np.clip(1 - y / width, 0, 1) ** 1.5 * amount
        a = (np.repeat(f[:, None], W, axis=1) * 255).astype(np.uint8)
        ov = Image.new("RGBA", im.size, (*color, 0))
        ov.putalpha(Image.fromarray(a))
        im.alpha_composite(ov)
        return im
    a = (np.repeat(f[None, :], H, axis=0) * 255).astype(np.uint8)
    ov = Image.new("RGBA", im.size, (*color, 0))
    ov.putalpha(Image.fromarray(a))
    im.alpha_composite(ov)
    return im


def main(key_focus=(0.42, 0.42), tall_focus=(0.5, 0.45)):
    os.makedirs(OUT, exist_ok=True)
    key = Image.open(os.path.join(WORK, "key_final.png")).convert("RGBA")
    tall = Image.open(os.path.join(WORK, "tall_final.png")).convert("RGBA")
    logo = Image.open(os.path.join(WORK, "logo_wordtag.png")).convert("RGBA")
    logo_nt = Image.open(os.path.join(WORK, "logo_word.png")).convert("RGBA")
    out = {}

    # Header capsule 920x430: ship on the left, logo on the right
    im = crop(key, (920, 430), (0.58, 0.36), zoom=1.0)
    shade_side(im, "bottom", 0.4, 0.5)
    place_logo(im, logo, (500, 215, 910, 420))
    out["steam_header_capsule_920x430.png"] = im
    out["steam_library_header_920x430.png"] = im.copy()

    # Small capsule 462x174: logo dominant
    im = crop(key, (462, 174), (0.62, 0.40), zoom=1.25)
    shade_side(im, "right", 0.45, 0.8)
    place_logo(im, logo_nt, (175, 30, 455, 150))
    out["steam_small_capsule_462x174.png"] = im

    # Main capsule 1232x706
    im = crop(key, (1232, 706), key_focus, zoom=1.0)
    shade_side(im, "bottom", 0.55, 0.45)
    place_logo(im, logo, (640, 400, 1210, 690))
    out["steam_main_capsule_1232x706.png"] = im

    # Vertical capsule 748x896 and library capsule 600x900: tall art, logo at the bottom
    im = crop(tall, (748, 896), tall_focus)
    shade_side(im, "bottom", 0.6, 0.42)
    place_logo(im, logo, (40, 600, 708, 870))
    out["steam_vertical_capsule_748x896.png"] = im
    im = crop(tall, (600, 900), tall_focus)
    shade_side(im, "bottom", 0.6, 0.42)
    place_logo(im, logo, (30, 610, 570, 880))
    out["steam_library_capsule_600x900.png"] = im

    # Library hero 3840x1240, no text
    out["steam_library_hero_3840x1240.png"] = crop(key, (3840, 1240), (0.5, 0.40))

    # Library logo 1280x720 transparent
    lg = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    place_logo(lg, logo, (40, 40, 1240, 680), glow=False)
    out["steam_library_logo_1280x720.png"] = lg

    # Page background 1438x810: soft, darker, low detail so the store text reads
    im = crop(key, (1438, 810), (0.5, 0.5)).filter(ImageFilter.GaussianBlur(6))
    im = ImageEnhance.Brightness(im).enhance(0.55)
    im = ImageEnhance.Color(im).enhance(0.8)
    out["steam_page_background_1438x810.png"] = im

    # Community icon 184x184: the emblem on a warm disc
    em = P.font  # noqa: F841
    ic = Image.new("RGBA", (184, 184), (0, 0, 0, 0))
    d = ImageDraw.Draw(ic)
    d.ellipse((4, 4, 180, 180), fill=(46, 72, 104, 255), outline=(232, 176, 90, 255), width=7)
    side = Image.open(os.path.join(WORK, "ship_side.png")).convert("RGBA")
    side = side.crop(side.getbbox())
    s = 150 / side.width
    side = side.resize((150, int(side.height * s)), Image.LANCZOS)
    ic.alpha_composite(side, (17, 92 - side.height // 2))
    out["steam_community_icon_184x184.png"] = ic

    # Title card 1920x1080 (and 3840x2160) for trailers / press
    for (W, H) in ((1920, 1080), (3840, 2160)):
        im = crop(key, (W, H), (0.5, 0.5))
        shade_side(im, "bottom", 0.5, 0.4)
        place_logo(im, logo, (int(W * 0.52), int(H * 0.60), int(W * 0.97), int(H * 0.95)))
        out[f"title_card_{W}x{H}.png"] = im

    for name, im in out.items():
        path = os.path.join(OUT, name)
        if name.endswith("_hero_3840x1240.png") or name.startswith("title_card_3840"):
            im.convert("RGB").save(path.replace(".png", ".jpg"), quality=92)
        else:
            (im if "logo" in name or "icon" in name else im.convert("RGB")).save(path)
        print(name, im.size)


if __name__ == "__main__":
    main()
