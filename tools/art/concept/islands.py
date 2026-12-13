"""Island mood pieces: python islands.py <id> [w h samples]
ids: puffin (home cliffs + lighthouse), saltmere (harbour town), cloudreach (floating isles), crags (snow peaks)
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


def _lighthouse(x, y, z, night=False):
    lm = kit.noise_mat("lighthouse", (0.86, 0.82, 0.74), (0.95, 0.92, 0.86), scale=1)
    ship_concept.tube("Lighthouse", (x, y, z - 2), (x, y, z + 18), 3.0, lm, 16)
    ship_concept.tube("LHBand", (x, y, z + 8), (x, y, z + 11), 3.05, kit.mat("lh_red", (0.6, 0.12, 0.08)), 16)
    ship_concept.ball("LHLamp", (x, y, z + 20), (2.4, 2.4, 2.6), kit.mat("lh_lamp", (1, .8, .5), emit=(1, .75, .4), emit_strength=6), 16)


def _small_ship(loc, rot_z, scale=0.35):
    s = ship_concept.build_ship(detail=False)
    s.location = loc
    s.rotation_euler = (0, 0, rot_z)
    s.scale = (scale, scale, scale)
    return s


def puffin(rng):
    green = env.terrain_mat("t_puffin", grass=(0.24, 0.42, 0.12), grass2=(0.50, 0.56, 0.20), rock=(0.30, 0.27, 0.25), rock2=(0.56, 0.50, 0.44))
    isl = env.island("Puffin", (0, 0, -2), radius=140, height=75, seed=31, peaks=2, cliff=0.85, mat=green)
    env.scatter_trees(isl, 40, rng, min_h=30, max_slope=0.5, kinds=("round",), colors=((0.22, 0.38, 0.10),), size=(1.2, 2.0), avoid=[(-60, 40, 50)])
    h = env.height_at(isl, -70, 55)
    _lighthouse(-70, 55, h)
    for k in range(6):
        x, y = rng.uniform(10, 60), rng.uniform(-40, 10)
        hh = env.height_at(isl, x, y)
        if hh > 20:
            env.house((x, y, hh - 0.4), (7, 5.5, 4.5), wall=rng.choice([(0.92, 0.88, 0.80), (0.80, 0.84, 0.86)]),
                      roof=rng.choice([(0.22, 0.30, 0.34), (0.55, 0.22, 0.14)]), rot=rng.uniform(0, 3))
    # sea stacks
    for k in range(5):
        a = rng.uniform(1.8, 3.6)
        p = Vector((math.cos(a) * 150, math.sin(a) * 150, 0))
        st = env.island(f"Stack{k}", (p.x, p.y, -2), radius=rng.uniform(10, 18), height=rng.uniform(25, 50), seed=50 + k, res=60, cliff=0.95, peaks=1, mat=green)
    _small_ship((90, 60, 95), math.radians(-130), 0.55)
    cm = env.cloud_mat(color=(0.95, 0.92, 0.90), emit=0.0)
    for k in range(10):
        env.cloud((rng.uniform(-900, 900), rng.uniform(-1500, -400), rng.uniform(120, 260)), (150, 110, 80), seed=k, m=cm, blobs=12)
    kit.sky_world(sun_elev=28, sun_rot=math.radians(-120), strength=0.18)
    kit.sun(elev=28, azim=-120, energy=5.0, color=(1.0, 0.86, 0.66))
    kit.sun(elev=40, azim=60, energy=0.4, color=(0.6, 0.7, 1.0), angle=40, name="Fill")
    kit.camera((235, 205, 55), (-10, 0, 45), 30)
    return dict(sun=(0.12, 0.22), pal="day")


def saltmere(rng):
    green = env.terrain_mat("t_salt", grass=(0.34, 0.44, 0.16), grass2=(0.55, 0.55, 0.24), rock=(0.40, 0.34, 0.30), rock2=(0.62, 0.54, 0.46))
    isl = env.island("Saltmere", (0, 0, -2), radius=150, height=45, seed=44, peaks=2, cliff=0.45, mat=green)
    walls = [(0.92, 0.86, 0.72), (0.86, 0.70, 0.52), (0.74, 0.82, 0.84), (0.90, 0.80, 0.62), (0.82, 0.58, 0.46)]
    roofs = [(0.58, 0.22, 0.12), (0.22, 0.30, 0.36), (0.46, 0.28, 0.16), (0.30, 0.40, 0.30)]
    n = 0
    placed = []
    for k in range(1500):
        x, y = rng.uniform(-110, 110), rng.uniform(20, 140)
        hh = env.height_at(isl, x, y)
        if hh < 3 or hh > 40 or env.slope_at(isl, x, y) > 0.7:
            continue
        rot = math.atan2(y - 30, x) + rng.uniform(-0.2, 0.2)
        if any((x - a) ** 2 + (y - b) ** 2 < 49 for a, b in placed):
            continue
        placed.append((x, y))
        env.house((x, y, hh - 0.6), (rng.uniform(5, 7), rng.uniform(5, 6.5), rng.uniform(7, 12)), wall=rng.choice(walls),
                  roof=rng.choice(roofs), rot=rot, lit=rng.random() < 0.7)
        n += 1
        if n > 140:
            break
    env.scatter_trees(isl, 50, rng, min_h=10, colors=((0.22, 0.38, 0.12),), size=(1.0, 1.8))
    # quay and jetties
    wood = kit.mat("quaywood", (0.35, 0.22, 0.12), rough=0.9)
    for k in range(4):
        x = -60 + k * 38
        ship_concept.box("Jetty", (x, 150, 1.2), (4, 40, 0.8), wood)
        for j in range(6):
            ship_concept.tube("Pile", (x - 1.8, 132 + j * 7, -3), (x - 1.8, 132 + j * 7, 1.2), 0.35, wood, 6)
            ship_concept.tube("Pile", (x + 1.8, 132 + j * 7, -3), (x + 1.8, 132 + j * 7, 1.2), 0.35, wood, 6)
    # small boats
    for k in range(8):
        b = ship_concept.ball("Boat", (rng.uniform(-90, 90), rng.uniform(160, 230), 0.4), (1.8, 5, 0.9), rng.choice([kit.mat("boat1", (0.7, 0.2, 0.1)), kit.mat("boat2", (0.15, 0.3, 0.45)), wood]))
        b.rotation_euler.z = rng.uniform(-0.4, 0.4)
    _small_ship((40, 210, 70), math.radians(200), 0.4)
    cm = env.cloud_mat(color=(0.95, 0.88, 0.86), emit=0.0)
    for k in range(10):
        env.cloud((rng.uniform(-900, 900), rng.uniform(-1200, -300), rng.uniform(120, 220)), (160, 120, 80), seed=k + 20, m=cm, blobs=12)
    kit.sky_world(sun_elev=4, sun_rot=math.radians(-80), strength=0.08)
    kit.sun(elev=5, azim=-80, energy=3.5, color=(1.0, 0.52, 0.28))
    kit.sun(elev=40, azim=120, energy=0.25, color=(0.45, 0.55, 1.0), angle=40, name="Fill")
    kit.camera((110, 330, 38), (-20, 60, 22), 30)
    return dict(sun=(0.05, 0.45), pal="dusk")


def cloudreach(rng):
    green = env.terrain_mat("t_sky", grass=(0.30, 0.50, 0.24), grass2=(0.56, 0.66, 0.34), rock=(0.42, 0.36, 0.40), rock2=(0.66, 0.58, 0.60), sand_z=-50)
    main = env.island("Reach", (0, 0, 150), radius=90, height=30, seed=61, peaks=2, cliff=0.6, mat=green, underside=120)
    env.scatter_trees(main, 70, rng, min_h=6, kinds=("pine", "round"), colors=((0.20, 0.40, 0.22), (0.36, 0.52, 0.26)), size=(1.5, 2.6))
    for k, (p, r) in enumerate((((160, -140, 230), 40), ((-170, -60, 110), 32), ((60, -320, 300), 55), ((-60, 160, 200), 22))):
        isl = env.island(f"Islet{k}", p, radius=r, height=r * 0.3, seed=70 + k, res=90, peaks=1, cliff=0.6, mat=green, underside=r * 1.6)
        env.scatter_trees(isl, int(r / 3), rng, min_h=3, kinds=("pine",), colors=((0.20, 0.40, 0.22),), size=(1.2, 2.0))
    # rope bridges between islands
    rope = kit.mat("bridge", (0.32, 0.22, 0.12), rough=0.9)
    ship_concept.catenary("Bridge", (60, -40, 175), (140, -120, 235), 18, 0.4, rope, 20)
    ship_concept.catenary("Bridge2", (-60, -20, 160), (-150, -55, 118), 10, 0.4, rope, 16)
    # waterfall ribbon off the main island
    cm = env.cloud_mat(color=(0.96, 0.92, 0.98), sss_color=(0.9, 0.7, 1.0), emit=0.0)
    env.cloud_sea(z=30, extent=1500, count=260, seed=9, m=cm, scale=2.2)
    _small_ship((-120, 120, 175), math.radians(-60), 0.4)
    kit.sky_world(sun_elev=20, sun_rot=math.radians(-150), strength=0.2)
    kit.sun(elev=20, azim=-150, energy=4.5, color=(1.0, 0.84, 0.70))
    kit.sun(elev=40, azim=30, energy=0.5, color=(0.65, 0.65, 1.0), angle=40, name="Fill")
    kit.camera((-260, 330, 210), (30, -60, 150), 30)
    return dict(sun=(0.9, 0.25), pal="sky")


def crags(rng):
    rocky = env.terrain_mat("t_crags", grass=(0.38, 0.44, 0.26), grass2=(0.56, 0.56, 0.36), rock=(0.30, 0.30, 0.33), rock2=(0.55, 0.54, 0.56), snow_z=70)
    isl = env.island("Crags", (0, 0, -2), radius=170, height=190, seed=77, peaks=3, cliff=0.75, mat=rocky)
    env.scatter_trees(isl, 220, rng, min_h=6, max_slope=0.9, kinds=("pine",), colors=((0.12, 0.24, 0.16), (0.18, 0.30, 0.18)), size=(1.4, 2.6))
    env.island("Crags2", (-320, -420, -2), radius=180, height=230, seed=78, peaks=2, cliff=0.8, mat=rocky)
    _small_ship((130, 120, 110), math.radians(150), 0.45)
    cm = env.cloud_mat(color=(0.92, 0.94, 0.98), sss_color=(0.7, 0.8, 1.0), emit=0.0)
    for k in range(14):
        env.cloud((rng.uniform(-500, 500), rng.uniform(-700, 100), rng.uniform(60, 140)), (90, 70, 40), seed=k + 40, m=cm, blobs=10)
    kit.sky_world(sun_elev=22, sun_rot=math.radians(120), strength=0.25)
    kit.sun(elev=22, azim=120, energy=4.0, color=(1.0, 0.90, 0.80))
    kit.sun(elev=40, azim=-60, energy=0.6, color=(0.6, 0.7, 1.0), angle=40, name="Fill")
    kit.camera((330, 330, 90), (0, -30, 90), 30)
    return dict(sun=(0.85, 0.2), pal="cold")


if __name__ == "__main__":
    which = sys.argv[1]
    w = int(sys.argv[2]) if len(sys.argv) > 2 else 960
    h = int(sys.argv[3]) if len(sys.argv) > 3 else 540
    samples = int(sys.argv[4]) if len(sys.argv) > 4 else 16
    kit.reset()
    env.sea(m=env.sea_mat())
    info = globals()[which](random.Random(5))
    print("INFO", info)
    kit.render("island_" + which, w, h, samples=samples, mist=(30, 2600))
