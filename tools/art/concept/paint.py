"""2D finishing for concept renders (system python3 with numpy, scipy, Pillow, OpenEXR).

Turns a Cycles render into a painted-looking concept frame: depth haze from the
mist pass, painted cirrus in the sky, light bloom, a Kuwahara brush filter,
warm grading, vignette. Plus text helpers for sheets, logo and capsules.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
FONT_SERIF = os.path.join(HERE, "fonts", "Fraunces.ttf")
FONT_SANS = os.path.join(HERE, "..", "..", "..", "game", "assets", "fonts", "Nunito.ttf")
WORK = os.environ.get("CONCEPT_OUT", "/tmp/concept")


def font(size, weight=700, soft=100, wonk=1, opsz=None, serif=True):
    if not serif:
        f = ImageFont.truetype(FONT_SANS, size)
        try:
            f.set_variation_by_axes([weight])
        except Exception:
            pass
        return f
    f = ImageFont.truetype(FONT_SERIF, size)
    try:
        f.set_variation_by_axes([opsz or min(144, max(9, size)), weight, soft, wonk])
    except Exception:
        pass
    return f


def load(name):
    img = np.asarray(Image.open(os.path.join(WORK, name + ".png")).convert("RGBA")).astype(np.float32) / 255.0
    mist = None
    index = None
    exr = os.path.join(WORK, name + ".exr")
    if os.path.exists(exr):
        import OpenEXR
        with OpenEXR.File(exr, separate_channels=True) as f:
            for part in f.parts:
                for k, ch in part.channels.items():
                    if "Mist" in k:
                        mist = np.clip(np.asarray(ch.pixels, dtype=np.float32), 0, 1)
                    if "IndexMA" in k or "Material Index" in k:
                        index = np.asarray(ch.pixels, dtype=np.float32)
    load.index = index
    return img, mist


def save(arr, path, quality=None):
    arr = np.clip(arr, 0, 1)
    im = Image.fromarray((arr * 255 + 0.5).astype(np.uint8))
    if path.endswith(".jpg"):
        im.convert("RGB").save(path, quality=quality or 92)
    else:
        im.save(path)
    return path


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def haze(rgb, mist, color, amount=0.75, power=1.3, start=0.0):
    """Atmospheric perspective: blend toward color by depth."""
    if mist is None:
        return rgb
    f = np.clip((mist - start) / max(1e-3, 1 - start), 0, 1) ** power * amount
    return rgb * (1 - f[..., None]) + np.asarray(color, np.float32)[None, None, :] * f[..., None]


def vertical_gradient(h, w, stops):
    """stops: list of (pos 0..1 top->bottom, (r,g,b))."""
    ys = np.linspace(0, 1, h)
    out = np.zeros((h, 3), np.float32)
    pos = [s[0] for s in stops]
    for c in range(3):
        out[:, c] = np.interp(ys, pos, [s[1][c] for s in stops])
    return np.repeat(out[:, None, :], w, axis=1)


def _fbm2(h, w, scale, octaves=5, seed=0, stretch=(1.0, 1.0)):
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        gh = max(2, int(h / scale * stretch[0] * 2 ** o)) + 2
        gw = max(2, int(w / scale * stretch[1] * 2 ** o)) + 2
        g = rng.random((gh, gw)).astype(np.float32)
        up = np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC))
        out += amp * up
        tot += amp
        amp *= 0.5
    return out / tot


def cirrus(h, w, seed=1, coverage=0.5, stretch=6.0):
    """Wispy horizontal sky streaks, 0..1."""
    n = _fbm2(h, w, 260, 5, seed, stretch=(1.0, 1.0 / stretch))
    n2 = _fbm2(h, w, 90, 4, seed + 7, stretch=(1.0, 1.0 / (stretch * 0.6)))
    v = n * 0.7 + n2 * 0.3
    return smoothstep(1 - coverage, 1 - coverage + 0.25, v)


def paint_sky(rgb, alpha_sky, top, mid, horizon, sun_xy=None, sun_color=(1.0, 0.8, 0.5), streaks=None,
              streak_color=(1.0, 0.85, 0.7), streak_shadow=(0.6, 0.5, 0.6), keep=0.25, seed=1, coverage=0.45):
    """Replace sky pixels (alpha_sky = 1 where sky) with a painted gradient sky."""
    h, w = rgb.shape[:2]
    sky = vertical_gradient(h, w, [(0, top), (0.45, mid), (1.0, horizon)])
    if sun_xy is not None:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        d = np.sqrt((xx - sun_xy[0] * w) ** 2 + ((yy - sun_xy[1] * h) * 1.4) ** 2) / w
        glow = np.exp(-(d / 0.18) ** 2) * 0.55 + np.exp(-(d / 0.04) ** 2) * 0.8
        sky = sky + np.asarray(sun_color)[None, None] * glow[..., None]
    if streaks is not False:
        c = cirrus(h, w, seed, coverage=coverage)
        shade = cirrus(h, w, seed + 3, coverage=coverage * 0.8)
        col = np.asarray(streak_color)[None, None] * (1 - 0.4 * shade[..., None]) + np.asarray(streak_shadow)[None, None] * 0.4 * shade[..., None]
        sky = sky * (1 - c[..., None] * 0.65) + col * c[..., None] * 0.65
    a = alpha_sky[..., None]
    return rgb * (1 - a * (1 - keep)) + sky * a * (1 - keep)


def soften_clouds(rgb, cloud_mask, seed=2, radius=6, lighten=0.08):
    """Feather and fluff cloud edges (cloud_mask 0..1) so they read as painted vapour, not clay."""
    h, w = rgb.shape[:2]
    noise = _fbm2(h, w, 40, 4, seed)
    m = ndimage.gaussian_filter(cloud_mask.astype(np.float32), radius * 0.6)
    m = np.clip(m * (0.75 + 0.5 * noise), 0, 1)
    blurred = np.stack([ndimage.gaussian_filter(rgb[..., c], radius) for c in range(3)], -1)
    soft = rgb * 0.45 + blurred * 0.55
    soft = soft + lighten * (1 - soft)
    return rgb * (1 - m[..., None]) + soft * m[..., None]


def paint_clouds(rgb, cloud_mask, lit=(1.0, 0.92, 0.82), shadow=(0.62, 0.62, 0.74), seed=4, radius=10, mist=None):
    """Repaint cloud pixels: keep the big light/shadow forms from the render, lose the clay
    surface, and give them fluffy noise edges."""
    h, w = rgb.shape[:2]
    m = cloud_mask.astype(np.float32)
    lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    # big-form shading from the render, measured only inside the cloud
    num = ndimage.gaussian_filter(lum * m, radius)
    den = ndimage.gaussian_filter(m, radius) + 1e-4
    shade = num / den
    lo, hi = np.percentile(shade[m > 0.5], [5, 97]) if (m > 0.5).any() else (0.2, 0.9)
    t = np.clip((shade - lo) / max(1e-3, hi - lo), 0, 1)
    detail = _fbm2(h, w, radius * 4, 4, seed)
    t = np.clip(t + (detail - 0.5) * 0.25, 0, 1)
    col = np.asarray(shadow)[None, None] * (1 - t[..., None]) + np.asarray(lit)[None, None] * t[..., None]
    # keep some of the render's own colour (sunset tint), mostly the painted one
    blurred = np.stack([ndimage.gaussian_filter(rgb[..., c] * m, radius * 0.5) / (ndimage.gaussian_filter(m, radius * 0.5) + 1e-4) for c in range(3)], -1)
    col = col * 0.65 + np.clip(blurred, 0, 1) * 0.35
    edge_noise = _fbm2(h, w, radius * 2.5, 4, seed + 1)
    mm = ndimage.gaussian_filter(m, radius * 0.45)
    mm = smoothstep(0.25, 0.7, mm + (edge_noise - 0.5) * 0.45)
    if mist is not None:
        col = col  # haze handled by caller
    return rgb * (1 - mm[..., None]) + col * mm[..., None]


def bloom(rgb, threshold=0.75, radius=18, strength=0.45, tint=(1.0, 0.85, 0.65)):
    h, w = rgb.shape[:2]
    lum = rgb.max(axis=2)
    m = np.clip((lum - threshold) / (1 - threshold), 0, 1)
    src = rgb * m[..., None]
    small = Image.fromarray((np.clip(src, 0, 1) * 255).astype(np.uint8)).resize((w // 4, h // 4), Image.BILINEAR)
    small = small.filter(ImageFilter.GaussianBlur(radius / 4))
    big = np.asarray(small.resize((w, h), Image.BILINEAR)).astype(np.float32) / 255
    return 1 - (1 - rgb) * (1 - big * strength * np.asarray(tint)[None, None])


def kuwahara(rgb, r=3):
    """Classic Kuwahara filter: flattens texture into brush-like patches, keeps edges."""
    pad = r + 2
    src = np.pad(rgb, ((pad, pad), (pad, pad), (0, 0)), mode="reflect")
    return _kuwahara(src, r)[pad:-pad, pad:-pad]


def _kuwahara(rgb, r):
    lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    size = r + 1
    mean_c = [ndimage.uniform_filter(rgb[..., c], size=size, mode="reflect") for c in range(3)]
    mean_c = np.stack(mean_c, -1)
    mean_l = ndimage.uniform_filter(lum, size=size, mode="reflect")
    var_l = ndimage.uniform_filter(lum * lum, size=size, mode="reflect") - mean_l ** 2
    off = r // 2 + 0
    shifts = [(-off, -off), (-off, off), (off, -off), (off, off)]
    best = None
    best_var = None
    for dy, dx in shifts:
        v = np.roll(var_l, (dy, dx), axis=(0, 1))
        m = np.roll(mean_c, (dy, dx), axis=(0, 1))
        if best is None:
            best, best_var = m.copy(), v.copy()
        else:
            sel = v < best_var
            best[sel] = m[sel]
            best_var[sel] = v[sel]
    return best


def grade(rgb, lift=(0.02, 0.015, 0.03), gain=(1.03, 1.0, 0.95), gamma=1.0, sat=1.1, contrast=1.05):
    rgb = rgb * np.asarray(gain)[None, None] + np.asarray(lift)[None, None] * (1 - rgb)
    rgb = np.clip(rgb, 0, 1) ** (1 / gamma)
    lum = (rgb @ np.array([0.299, 0.587, 0.114], np.float32))[..., None]
    rgb = lum + (rgb - lum) * sat
    rgb = 0.5 + (rgb - 0.5) * contrast
    return np.clip(rgb, 0, 1)


def vignette(rgb, strength=0.35, color=(0.08, 0.04, 0.06)):
    h, w = rgb.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xx / w - 0.5) * 1.2) ** 2 + ((yy / h - 0.5)) ** 2)
    f = smoothstep(0.35, 0.85, d) * strength
    return rgb * (1 - f[..., None]) + np.asarray(color)[None, None] * f[..., None]


def grain(rgb, amount=0.018, seed=0):
    rng = np.random.default_rng(seed)
    n = rng.normal(0, amount, rgb.shape[:2]).astype(np.float32)
    return np.clip(rgb + n[..., None], 0, 1)


def light_rays(rgb, sun_xy, mask_sky, strength=0.25, color=(1.0, 0.8, 0.55), samples=40, decay=0.96):
    """Screen-space god rays from sky pixels toward the sun (done at quarter size)."""
    h, w = rgb.shape[:2]
    sw, sh = w // 4, h // 4
    src = np.asarray(Image.fromarray((mask_sky * 255).astype(np.uint8)).resize((sw, sh), Image.BILINEAR)).astype(np.float32) / 255
    yy, xx = np.mgrid[0:sh, 0:sw].astype(np.float32)
    sx, sy = sun_xy[0] * sw, sun_xy[1] * sh
    acc = np.zeros_like(src)
    wgt = 1.0
    for i in range(samples):
        t = i / samples
        px = np.clip(xx + (sx - xx) * t, 0, sw - 1).astype(int)
        py = np.clip(yy + (sy - yy) * t, 0, sh - 1).astype(int)
        acc += src[py, px] * wgt
        wgt *= decay
    acc /= samples * 0.5
    acc = np.asarray(Image.fromarray((np.clip(acc, 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.BILINEAR)).astype(np.float32) / 255
    return 1 - (1 - rgb) * (1 - acc[..., None] * strength * np.asarray(color)[None, None])


def finish(rgb, brush=3, sat=1.08, vig=0.3, grain_amt=0.015, seed=0):
    if brush:
        rgb = kuwahara(rgb, brush)
    rgb = grade(rgb, sat=sat)
    rgb = vignette(rgb, vig)
    rgb = grain(rgb, grain_amt, seed)
    return rgb


# --- text / layout helpers -------------------------------------------------------------

def to_image(arr):
    return Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8))


def text(im, xy, s, size=40, fill=(250, 240, 220), weight=700, serif=True, anchor="la", shadow=True, stroke=0,
         stroke_fill=(40, 20, 10), spacing=0):
    d = ImageDraw.Draw(im)
    f = font(size, weight, serif=serif)
    if shadow:
        sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).text((xy[0], xy[1] + max(2, size // 18)), s, font=f, fill=(0, 0, 0, 150), anchor=anchor,
                                stroke_width=stroke, stroke_fill=(0, 0, 0, 150))
        sh = sh.filter(ImageFilter.GaussianBlur(max(2, size // 14)))
        im.alpha_composite(sh) if im.mode == "RGBA" else im.paste(sh, (0, 0), sh)
        d = ImageDraw.Draw(im)
    d.text(xy, s, font=f, fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=stroke_fill)
    return im


def label_box(im, xy, title, body, width=420, title_size=30, body_size=21, pad=18, bg=(20, 14, 12, 170)):
    """A small caption card: title + wrapped body text."""
    ft = font(title_size, 700)
    fb = font(body_size, 500, serif=False)
    lines = []
    for para in body.split("\n"):
        words = para.split()
        cur = ""
        for wd in words:
            t = (cur + " " + wd).strip()
            if fb.getlength(t) > width - 2 * pad:
                lines.append(cur)
                cur = wd
            else:
                cur = t
        lines.append(cur)
    lh = int(body_size * 1.35)
    hgt = pad * 2 + title_size + 8 + lh * len(lines)
    card = Image.new("RGBA", (width, hgt), bg)
    d = ImageDraw.Draw(card)
    d.text((pad, pad), title, font=ft, fill=(255, 214, 150))
    for i, ln in enumerate(lines):
        d.text((pad, pad + title_size + 10 + i * lh), ln, font=fb, fill=(240, 232, 218))
    mask = Image.new("L", card.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, width - 1, hgt - 1), 14, fill=255)
    a = Image.fromarray((np.asarray(mask).astype(np.float32) / 255 * np.asarray(card.split()[3]).astype(np.float32)).astype(np.uint8))
    textmask = Image.new("RGBA", card.size)
    card.putalpha(a)
    ov = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ov.paste(card, xy)
    if im.mode == "RGBA":
        im.alpha_composite(ov)
    else:
        im.paste(ov, (0, 0), ov)
    return hgt


def sheet_header(im, title, subtitle=None, size=58):
    text(im, (60, 40), title, size=size, weight=800)
    if subtitle:
        text(im, (62, 40 + size + 8), subtitle, size=24, weight=500, serif=False, fill=(235, 225, 205))
