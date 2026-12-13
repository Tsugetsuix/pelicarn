"""Pelicarn logo: a warm brass wordmark with the ship's silhouette and a ribbon tagline.

python3 logo.py  -> writes logo PNGs (transparent) into CONCEPT_OUT.
Needs ship_side.png (transparent side render from ship_side.py) for the emblem.
"""
import os

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import paint as P

WORK = P.WORK
TAGLINE = "A flying rescue for wild things"


def _mask_text(s, size, weight=800, soft=100, wonk=1, tracking=0):
    f = P.font(size, weight, soft, wonk, opsz=144)
    widths = [f.getlength(ch) for ch in s]
    w = int(sum(widths) + tracking * (len(s) - 1) + size)
    h = int(size * 1.6)
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    x = size * 0.5
    for ch, cw in zip(s, widths):
        d.text((x, size * 0.2), ch, font=f, fill=255)
        x += cw + tracking
    return m.crop(m.getbbox())


def _gradient(size, top, bottom):
    w, h = size
    arr = P.vertical_gradient(h, w, [(0, top), (0.55, tuple((a + b) / 2 for a, b in zip(top, bottom))), (1, bottom)])
    return Image.fromarray((arr * 255).astype(np.uint8))


def _grow(mask, px):
    return mask.filter(ImageFilter.MaxFilter(px * 2 + 1)) if px > 0 else mask


def _round_grow(mask, px):
    # rounder outline than MaxFilter alone: blur then threshold
    b = mask.filter(ImageFilter.GaussianBlur(px * 0.6))
    b = _grow(mask, px).filter(ImageFilter.GaussianBlur(px * 0.35))
    return b.point(lambda v: 255 if v > 90 else int(v * 255 / 90))


def bevel(mask, fill_rgb, strength=0.55, radius=6):
    """Emboss a fill using the mask as a height map (light from the top-left)."""
    a = np.asarray(mask.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32) / 255
    gy, gx = np.gradient(a)
    shade = (-gx * 0.7 - gy * 1.0) * radius * 2.2
    rgb = np.asarray(fill_rgb).astype(np.float32) / 255
    rgb = np.clip(rgb + shade[..., None] * strength, 0, 1)
    return Image.fromarray((rgb * 255).astype(np.uint8))


def emblem_mask(height):
    path = os.path.join(WORK, "ship_emblem.png")
    im = Image.open(path).convert("RGBA")
    a = im.split()[3]
    a = a.crop(a.getbbox())
    w = int(a.width * height / a.height)
    a = a.resize((w, height), Image.LANCZOS)
    from scipy import ndimage
    import numpy as np
    m = np.asarray(a) > 110
    r = max(2, height // 45)
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    disk = xx * xx + yy * yy <= r * r
    m = ndimage.binary_closing(m, disk, iterations=1)
    r2 = max(1, height // 110)
    yy, xx = np.mgrid[-r2:r2 + 1, -r2:r2 + 1]
    m = ndimage.binary_opening(m, xx * xx + yy * yy <= r2 * r2)
    img = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(max(1, height // 200)))
    return img.point(lambda v: 255 if v > 127 else 0)


def make_logo(width=1600, tagline=True, emblem=True):
    size = int(width * 0.2)
    word = _mask_text("Pelicarn", size, tracking=int(size * 0.01))
    scale = width * 0.86 / word.width
    word = word.resize((int(word.width * scale), int(word.height * scale)), Image.LANCZOS)
    W = width
    em_h = int(word.height * 0.95) if emblem else 0
    rib_h = int(word.height * 0.42) if tagline else 0
    H = int(em_h * 0.85 + word.height + rib_h + word.height * 0.5)
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wx = (W - word.width) // 2
    wy = int(em_h * 0.85 + word.height * 0.05)

    # emblem: ship silhouette over the word, flying left
    full = Image.new("L", (W, H), 0)
    full.paste(word, (wx, wy))
    if emblem:
        em = emblem_mask(em_h)
        ex = (W - em.width) // 2 + int(W * 0.03)
        ey = 0
        em_layer = Image.new("L", (W, H), 0)
        em_layer.paste(em, (ex, ey))
    # outlines: outer cream ring, then dark brown
    o1 = max(3, size // 26)
    o2 = max(2, size // 60)
    dark = _round_grow(full, o1)
    outer = _round_grow(full, o1 + o2)
    if emblem:
        em_dark = _round_grow(em_layer, max(2, o1 // 2))
        em_outer = _round_grow(em_layer, max(2, o1 // 2) + o2)
        dark = ImageChops.lighter(dark, em_dark)
        outer = ImageChops.lighter(outer, em_outer)
    # soft drop shadow
    sh = outer.filter(ImageFilter.GaussianBlur(size // 14))
    shadow = Image.new("RGBA", (W, H), (30, 12, 4, 0))
    shadow.putalpha(sh.point(lambda v: int(v * 0.6)))
    canvas.alpha_composite(shadow, (0, size // 22))
    canvas.alpha_composite(Image.merge("RGBA", (*Image.new("RGB", (W, H), (255, 236, 200)).split(), outer)))
    canvas.alpha_composite(Image.merge("RGBA", (*Image.new("RGB", (W, H), (58, 28, 12)).split(), dark)))
    # brass fill with bevel
    grad = _gradient((W, H), (1.0, 0.95, 0.78), (0.86, 0.50, 0.18))
    lit = bevel(full, grad, strength=0.3, radius=max(3, size // 24))
    canvas.alpha_composite(Image.merge("RGBA", (*lit.split(), full)))
    # a thin inner highlight line along the top of the letters
    hl = ImageChops.subtract(full, full.transform(full.size, Image.AFFINE, (1, 0, 0, 0, 1, -max(2, size // 70))))
    canvas.alpha_composite(Image.merge("RGBA", (*Image.new("RGB", (W, H), (255, 250, 230)).split(), hl.point(lambda v: int(v * 0.7)))))
    if emblem:
        em_fill = _gradient((W, H), (0.98, 0.90, 0.74), (0.80, 0.62, 0.42))
        em_lit = bevel(em_layer, em_fill, strength=0.2, radius=4)
        canvas.alpha_composite(Image.merge("RGBA", (*em_lit.split(), em_layer)))

    if tagline:
        ry = wy + word.height + int(word.height * 0.12)
        rw = int(W * 0.66)
        rx = (W - rw) // 2
        rib = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(rib)
        notch = rib_h // 2
        # ribbon tails
        for side in (-1, 1):
            x0 = rx if side < 0 else rx + rw
            tail = [(x0 + side * 0, ry + rib_h * 0.18), (x0 + side * rib_h * 1.1, ry + rib_h * 0.18),
                    (x0 + side * rib_h * 0.75, ry + rib_h * 0.68), (x0 + side * rib_h * 1.1, ry + rib_h * 1.18),
                    (x0, ry + rib_h * 1.18)]
            d.polygon(tail, fill=(120, 44, 22, 255), outline=(58, 28, 12, 255), width=max(2, o2 + 1))
        d.rounded_rectangle((rx, ry, rx + rw, ry + rib_h), radius=notch // 2, fill=(168, 62, 30, 255),
                            outline=(58, 28, 12, 255), width=max(2, o2 + 1))
        d.line((rx + 8, ry + 6, rx + rw - 8, ry + 6), fill=(214, 110, 64, 255), width=max(1, o2))
        canvas.alpha_composite(rib)
        f = P.font(int(rib_h * 0.52), 650, serif=True)
        ImageDraw.Draw(canvas).text((W // 2, ry + rib_h // 2 + 1), TAGLINE, font=f, fill=(255, 238, 205), anchor="mm")
    return canvas.crop(canvas.getbbox())


def fit(im, box, pad=0.04):
    W, H = box
    s = min(W * (1 - 2 * pad) / im.width, H * (1 - 2 * pad) / im.height)
    r = im.resize((int(im.width * s), int(im.height * s)), Image.LANCZOS)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(r, ((W - r.width) // 2, (H - r.height) // 2))
    return out


if __name__ == "__main__":
    logo = make_logo(2400)
    logo.save(os.path.join(WORK, "logo_full.png"))
    fit(logo, (1280, 720)).save(os.path.join(WORK, "steam_library_logo_1280x720.png"))
    make_logo(2400, tagline=False).save(os.path.join(WORK, "logo_notag.png"))
    make_logo(2400, tagline=False, emblem=False).save(os.path.join(WORK, "logo_word.png"))
    make_logo(2400, tagline=True, emblem=False).save(os.path.join(WORK, "logo_wordtag.png"))
    print("ok", logo.size)
