"""Key art scene: the Pelicarn at golden hour among cloud banks and islands.

Usage: python keyart.py <shot> [w h samples]
Shots: key (16:9), wide (library hero / header crops), tall (vertical capsules), night.
"""
import math
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, __import__("os").path.dirname(__file__))
import env  # noqa: E402
import kit  # noqa: E402
import ship_concept  # noqa: E402

SHOTS = {
    # camera position, look target, lens
    "key": ((-70, 92, 124), (18, -6, 122), 30),
    "wide": ((-75, 100, 108), (25, -20, 124), 28),
    "tall": ((-58, 78, 98), (2, 2, 128), 24),
    "night": ((-62, 92, 104), (8, -2, 126), 30),
    "side": ((-150, 10, 125), (0, 8, 130), 40),
}


def build(night=False):
    kit.reset()
    rng = random.Random(4)
    ship = ship_concept.build_ship(night=night)
    ship.location = (0, 0, 120)
    ship.rotation_euler = (math.radians(-3), math.radians(4), math.radians(8))

    env.sea(m=env.sea_mat(deep=(0.02, 0.10, 0.16)))
    # islands far behind the ship
    green = env.terrain_mat("t_green", grass=(0.20, 0.38, 0.09), grass2=(0.45, 0.52, 0.15), rock=(0.26, 0.23, 0.21), rock2=(0.50, 0.44, 0.38))
    big = env.island("Home", (120, -820, -2), radius=280, height=150, seed=3, peaks=3, cliff=0.7, mat=green)
    env.scatter_trees(big, 520, rng, min_h=8, max_slope=0.7, kinds=("round", "round", "pine"), colors=((0.16, 0.32, 0.08), (0.26, 0.40, 0.10), (0.40, 0.46, 0.12)), size=(2.0, 3.6))
    # lighthouse on the headland
    lh_x, lh_y = 120 - 120, -820 + 140
    h = env.height_at(big, -120, 140)
    print("lighthouse ground", h)
    lm = kit.noise_mat("lighthouse", (0.86, 0.82, 0.74), (0.95, 0.92, 0.86), scale=1)
    ship_concept.tube("Lighthouse", (lh_x, lh_y, h - 2), (lh_x, lh_y, h + 26), 4.0, lm, 16)
    ship_concept.tube("LighthouseBand", (lh_x, lh_y, h + 12), (lh_x, lh_y, h + 16), 4.05, kit.mat("lh_red", (0.6, 0.12, 0.08)), 16)
    ship_concept.ball("LighthouseLamp", (lh_x, lh_y, h + 29), (3.2, 3.2, 3.4), kit.mat("lh_lamp", (1, .8, .5), emit=(1, .75, .4), emit_strength=20 if night else 4), 16)
    for k in range(7):
        a = rng.uniform(0, 6.28)
        d = rng.uniform(30, 120)
        x, y = math.cos(a) * d + 60, math.sin(a) * d - 40
        hh = env.height_at(big, x, y)
        if hh > 6 and env.slope_at(big, x, y) < 0.5:
            env.house((120 + x, -820 + y, hh - 0.5), (rng.uniform(8, 12), rng.uniform(7, 9), rng.uniform(6, 8)),
                      wall=rng.choice([(0.90, 0.85, 0.74), (0.85, 0.74, 0.60), (0.78, 0.82, 0.80)]),
                      roof=rng.choice([(0.55, 0.20, 0.12), (0.22, 0.32, 0.36), (0.50, 0.30, 0.18)]), rot=rng.uniform(0, 3), lit=night)
    mid = env.island("Bramble", (1150, -60, -2), radius=170, height=70, seed=8, peaks=3, cliff=0.55, mat=green)
    env.scatter_trees(mid, 160, rng, min_h=6, colors=((0.18, 0.33, 0.10), (0.26, 0.40, 0.10)), size=(3.0, 5.0))
    rocky = env.terrain_mat("t_rock", grass=(0.38, 0.45, 0.20), grass2=(0.55, 0.55, 0.28), rock=(0.40, 0.33, 0.30), rock2=(0.66, 0.56, 0.46))
    env.island("Crags", (-120, -1700, -2), radius=300, height=260, seed=21, peaks=3, cliff=0.85, mat=rocky)
    env.island("Far", (1500, -1400, -2), radius=260, height=140, seed=5, peaks=2, cliff=0.6, mat=green)
    # a floating island (Cloudreach) high up in the distance
    fl = env.island("Cloudreach", (760, -1150, 260), radius=110, height=40, seed=12, peaks=1, cliff=0.5, mat=green, underside=150)
    env.scatter_trees(fl, 60, rng, min_h=4, size=(3, 5))

    cm = env.cloud_mat(color=(0.92, 0.86, 0.82), sss_color=(1.0, 0.62, 0.42), emit=0.0)
    env.cloud_sea(z=28, extent=1600, count=70, seed=3, m=cm, avoid=[(-60, 90, 260), (0, 0, 120), (120, -820, 300), (1150, -60, 170)], scale=1.1)
    # big cumulus towers behind
    for k, (x, y) in enumerate(((-300, -2700), (200, -2400), (1300, -2200), (2000, -600), (2300, -1500))):
        env.cloud((x, y, 140), (300, 250, 260), seed=40 + k, m=cm, blobs=18)
    # a low cloud bank across the lower foreground (placed along the key camera's view)
    cam = Vector(SHOTS["key"][0])
    fwd = (Vector(SHOTS["key"][1]) - cam)
    fwd.z = 0
    fwd.normalize()
    right = Vector((fwd.y, -fwd.x, 0)) * -1
    for k in range(9):
        off = (k - 4) * 45 + rng.uniform(-10, 10)
        d = 230 + rng.uniform(-30, 40)
        p = cam + fwd * d + right * off
        env.cloud((p.x, p.y, 26 + rng.uniform(-6, 6)), (90, 70, 40), seed=90 + k, m=cm, blobs=14)
    # a few small puffs around the ship's height, well away from the camera
    for k, p in enumerate(((180, -160, 110), (-160, -260, 125), (260, 40, 100), (60, -380, 135))):
        env.cloud(p, (30, 20, 12), seed=70 + k, m=cm, blobs=7)
    return ship


def light(night=False):
    if night:
        kit.sky_world(sun_elev=-2, sun_rot=210, strength=0.15)
        kit.sun(elev=35, azim=150, energy=0.25, color=(0.55, 0.65, 1.0), name="Moon")
    else:
        kit.sky_world(sun_elev=12, sun_rot=math.radians(-135), strength=0.12, dust=2.5, air=1.4)
        kit.sun(elev=12, azim=-135, energy=6.0, color=(1.0, 0.66, 0.38))
        # cool sky bounce from the other side
        kit.sun(elev=35, azim=60, energy=0.3, color=(0.55, 0.68, 1.0), angle=40, name="Fill")
        bpy.context.scene.view_settings.exposure = 0.0


if __name__ == "__main__":
    shot = sys.argv[1] if len(sys.argv) > 1 else "key"
    w = int(sys.argv[2]) if len(sys.argv) > 2 else 1280
    h = int(sys.argv[3]) if len(sys.argv) > 3 else 720
    samples = int(sys.argv[4]) if len(sys.argv) > 4 else 24
    night = shot == "night"
    build(night)
    light(night)
    pos, tgt, lens = SHOTS[shot]
    kit.camera(pos, tgt, lens)
    kit.render("key_" + shot, w, h, samples=samples, mist=(40, 3500))
