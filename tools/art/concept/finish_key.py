"""Paint pass for the key art renders. python3 finish_key.py <render name> <out.png> [sun_x sun_y]"""
import sys

import numpy as np

import paint as P

GOLDEN = dict(top=(0.20, 0.33, 0.55), mid=(0.58, 0.64, 0.76), horizon=(1.0, 0.78, 0.55),
              sun_color=(1.0, 0.72, 0.42), haze=(0.93, 0.78, 0.66))
DUSK = dict(top=(0.14, 0.16, 0.36), mid=(0.60, 0.44, 0.54), horizon=(1.0, 0.60, 0.36),
            sun_color=(1.0, 0.55, 0.30), haze=(0.86, 0.60, 0.52))
COLD = dict(top=(0.22, 0.38, 0.62), mid=(0.62, 0.72, 0.84), horizon=(0.95, 0.92, 0.88),
            sun_color=(1.0, 0.92, 0.80), haze=(0.66, 0.74, 0.86))
SKY = dict(top=(0.24, 0.30, 0.58), mid=(0.66, 0.64, 0.82), horizon=(1.0, 0.86, 0.78),
           sun_color=(1.0, 0.82, 0.66), haze=(0.88, 0.82, 0.90))
NIGHT = dict(top=(0.02, 0.03, 0.09), mid=(0.06, 0.08, 0.20), horizon=(0.22, 0.20, 0.36),
             sun_color=(0.6, 0.7, 1.0), haze=(0.12, 0.13, 0.24))


def finish_key(name, out, sun=(0.86, 0.30), pal=GOLDEN, brush=None, coverage=0.42, haze_amt=0.8, rays=0.22, night=False):
    img, mist = P.load(name)
    idx = P.load.index
    rgb = img[..., :3].copy()
    h, w = rgb.shape[:2]
    brush = brush or max(2, w // 480)
    if mist is None:
        mist = np.zeros((h, w), np.float32)
    clouds = (idx > 0.5).astype(np.float32) if idx is not None else np.zeros((h, w), np.float32)
    sky = ((mist >= 0.999) & (clouds < 0.5)).astype(np.float32)
    # haze first (so far islands melt into the warm horizon), then the painted sky
    rgb = P.haze(rgb, mist, pal["haze"], amount=haze_amt, power=1.6)
    rgb = P.paint_clouds(rgb, clouds, radius=max(4, w // 160))
    rgb = P.haze(rgb, mist * clouds, pal["haze"], amount=0.35, power=1.0)
    rgb = P.paint_sky(rgb, sky, pal["top"], pal["mid"], pal["horizon"], sun_xy=sun, sun_color=pal["sun_color"],
                      streak_color=(1.0, 0.86, 0.72) if not night else (0.35, 0.38, 0.6),
                      streak_shadow=(0.62, 0.50, 0.62) if not night else (0.1, 0.1, 0.2), keep=0.0, coverage=coverage)
    if night:
        rng = np.random.default_rng(3)
        stars = (rng.random((h, w)) > 0.9993).astype(np.float32) * rng.random((h, w)).astype(np.float32)
        rgb = rgb + (stars * sky * (1 - P.smoothstep(0.3, 0.7, np.linspace(0, 1, h)[:, None])))[..., None] * 0.9
    if rays:
        rgb = P.light_rays(rgb, sun, np.clip(sky + clouds * 0.3, 0, 1) * P.smoothstep(0.2, 1.0, rgb.mean(axis=2)), strength=rays, color=pal["sun_color"])
    rgb = P.bloom(rgb, threshold=0.72, radius=max(8, w // 80), strength=0.5, tint=pal["sun_color"])
    rgb = P.finish(rgb, brush=brush, sat=1.12, vig=0.32, grain_amt=0.008)
    return P.save(rgb, out)


if __name__ == "__main__":
    name, out = sys.argv[1], sys.argv[2]
    sun = (float(sys.argv[3]), float(sys.argv[4])) if len(sys.argv) > 4 else (0.86, 0.30)
    finish_key(name, out, sun, NIGHT if "night" in name else GOLDEN, night="night" in name)
