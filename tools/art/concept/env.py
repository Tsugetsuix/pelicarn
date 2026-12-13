"""Environment pieces for concept renders: sea, islands, puffy clouds, trees, houses."""
import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector

import kit


# --- noise ------------------------------------------------------------------------

def _value_noise(shape, cells, rng):
    g = rng.random((cells + 3, cells + 3))
    h, w = shape
    ys = np.linspace(0, cells, h)
    xs = np.linspace(0, cells, w)
    yi = ys.astype(int)
    xi = xs.astype(int)
    fy = ys - yi
    fx = xs - xi
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    a = g[yi][:, xi]
    b = g[yi][:, xi + 1]
    c = g[yi + 1][:, xi]
    d = g[yi + 1][:, xi + 1]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def fbm(shape, base=4, octaves=6, seed=0, gain=0.5):
    rng = np.random.default_rng(seed)
    out = np.zeros(shape)
    amp = 1.0
    tot = 0.0
    cells = base
    for _ in range(octaves):
        out += amp * _value_noise(shape, cells, rng)
        tot += amp
        amp *= gain
        cells *= 2
    return out / tot


# --- materials ----------------------------------------------------------------------

def terrain_mat(name, grass=(0.22, 0.42, 0.10), grass2=(0.42, 0.52, 0.16), rock=(0.42, 0.36, 0.30),
                rock2=(0.60, 0.53, 0.44), sand=(0.86, 0.76, 0.55), sand_z=0.9, snow_z=None):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    pos = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], pos.inputs[0])
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 0.08
    nz.inputs["Detail"].default_value = 8
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    nz2 = nt.nodes.new("ShaderNodeTexNoise")
    nz2.inputs["Scale"].default_value = 0.15
    nz2.inputs["Detail"].default_value = 4
    nt.links.new(tc.outputs["Object"], nz2.inputs["Vector"])

    def ramp(c1, c2, src, p0=0.35, p1=0.65):
        r = nt.nodes.new("ShaderNodeValToRGB")
        r.color_ramp.elements[0].position = p0
        r.color_ramp.elements[1].position = p1
        r.color_ramp.elements[0].color = (*c1, 1)
        r.color_ramp.elements[1].color = (*c2, 1)
        nt.links.new(src, r.inputs[0])
        return r.outputs[0]

    grass_c = ramp(grass, grass2, nz.outputs["Fac"])
    rock_c = ramp(rock, rock2, nz2.outputs["Fac"], 0.3, 0.7)
    # slope factor: 1 = flat
    slope = nt.nodes.new("ShaderNodeMapRange")
    slope.inputs["From Min"].default_value = 0.62
    slope.inputs["From Max"].default_value = 0.78
    nt.links.new(sep.outputs["Z"], slope.inputs["Value"])
    # break up edge with noise
    add = nt.nodes.new("ShaderNodeMath")
    add.operation = "ADD"
    nt.links.new(slope.outputs[0], add.inputs[0])
    sub = nt.nodes.new("ShaderNodeMath")
    sub.operation = "MULTIPLY_ADD"
    nt.links.new(nz2.outputs["Fac"], sub.inputs[0])
    sub.inputs[1].default_value = 0.6
    sub.inputs[2].default_value = -0.3
    nt.links.new(sub.outputs[0], add.inputs[1])
    cl = nt.nodes.new("ShaderNodeClamp")
    nt.links.new(add.outputs[0], cl.inputs[0])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(cl.outputs[0], mix.inputs[0])
    nt.links.new(rock_c, mix.inputs[6])
    nt.links.new(grass_c, mix.inputs[7])
    last = mix.outputs[2]
    # sand near the waterline
    sandf = nt.nodes.new("ShaderNodeMapRange")
    sandf.inputs["From Min"].default_value = sand_z + 0.6
    sandf.inputs["From Max"].default_value = sand_z - 0.2
    nt.links.new(pos.outputs["Z"], sandf.inputs["Value"])
    mix2 = nt.nodes.new("ShaderNodeMix")
    mix2.data_type = "RGBA"
    nt.links.new(sandf.outputs[0], mix2.inputs[0])
    nt.links.new(last, mix2.inputs[6])
    mix2.inputs[7].default_value = (*sand, 1)
    last = mix2.outputs[2]
    if snow_z is not None:
        snowf = nt.nodes.new("ShaderNodeMapRange")
        snowf.inputs["From Min"].default_value = snow_z
        snowf.inputs["From Max"].default_value = snow_z + 6
        nt.links.new(pos.outputs["Z"], snowf.inputs["Value"])
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        nt.links.new(snowf.outputs[0], mul.inputs[0])
        nt.links.new(sep.outputs["Z"], mul.inputs[1])
        mix3 = nt.nodes.new("ShaderNodeMix")
        mix3.data_type = "RGBA"
        nt.links.new(mul.outputs[0], mix3.inputs[0])
        nt.links.new(last, mix3.inputs[6])
        mix3.inputs[7].default_value = (0.92, 0.94, 0.98, 1)
        last = mix3.outputs[2]
    nt.links.new(last, b.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    nt.links.new(nz2.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = 0.92
    return m


def sea_mat(name="sea", deep=(0.02, 0.12, 0.18), shallow=(0.05, 0.30, 0.34)):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*deep, 1)
    b.inputs["Roughness"].default_value = 0.28
    b.inputs["Specular IOR Level"].default_value = 0.5
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 0.6
    nz.inputs["Detail"].default_value = 12
    nz.inputs["Roughness"].default_value = 0.6
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.45
    nt.links.new(nz.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def cloud_mat(name="cloud", color=(1.0, 0.96, 0.92), sss_color=(1.0, 0.75, 0.6), emit=0.08):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = 1.0
    b.inputs["Subsurface Weight"].default_value = 0.6
    b.inputs["Subsurface Radius"].default_value = (1.0, 0.8, 0.6)
    b.inputs["Subsurface Scale"].default_value = 4.0
    b.inputs["Emission Color"].default_value = (*sss_color, 1)
    b.inputs["Emission Strength"].default_value = emit
    b.inputs["Specular IOR Level"].default_value = 0.0
    m.pass_index = 1
    try:
        b.inputs["Sheen Weight"].default_value = 0.6
    except Exception:
        pass
    return m


# --- objects ------------------------------------------------------------------------------

def sea(size=12000, z=0.0, m=None):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    o = bpy.context.active_object
    o.name = "Sea"
    kit.assign(o, m or sea_mat())
    return o


def island(name, loc, radius=60.0, height=30.0, seed=1, res=180, cliff=0.6, peaks=1, mat=None,
           underside=0.0, flat_top=0.0):
    """Heightmap island. underside > 0 makes a floating island with a rocky cone below."""
    rng = np.random.default_rng(seed)
    n = res
    xs = np.linspace(-1.25, 1.25, n)
    X, Y = np.meshgrid(xs, xs)
    R = np.sqrt(X * X + Y * Y)
    ang = np.arctan2(Y, X)
    edge = 1.0 + 0.22 * fbm((n, n), 3, 4, seed + 11)[..., ] - 0.11
    coast = 0.80 + 0.08 * np.sin(ang * 3 + rng.random() * 6) + 0.5 * (fbm((n, n), 3, 4, seed + 5) - 0.5)
    rr = R / coast
    detail = fbm((n, n), 4, 6, seed)
    # cliff wall near the coast, a plateau, then rolling hills / peaks inside
    band = 0.30 * (1.15 - cliff)
    coastal = 1.0 - np.clip((rr - (1.0 - band)) / band, 0, 1)
    coastal = coastal * coastal * (3 - 2 * coastal)
    hills = np.zeros_like(R)
    for k in range(peaks):
        cx, cy = rng.uniform(-0.4, 0.4, 2)
        d = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2)
        hills = np.maximum(hills, np.exp(-(d / rng.uniform(0.22, 0.42)) ** 2) * rng.uniform(0.7, 1.0))
    inner = np.clip(1.0 - rr, 0, 1) ** 0.7
    vary = 0.55 + 0.9 * fbm((n, n), 3, 3, seed + 9)
    h = coastal * (0.42 * cliff + 0.08) * vary + hills * inner * 0.9 + 0.16 * (detail - 0.5) * coastal
    if flat_top:
        h = np.minimum(h, flat_top + 0.05 * detail)
    h = h * height
    h[rr > 1.0] = -4.0 - 6 * (rr[rr > 1.0] - 1)
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    verts = []
    for j in range(n):
        row = []
        for i in range(n):
            row.append(bm.verts.new((X[j, i] * radius, Y[j, i] * radius, h[j, i])))
        verts.append(row)
    for j in range(n - 1):
        for i in range(n - 1):
            if rr[j, i] > 1.12 and rr[j + 1, i + 1] > 1.12 and underside:
                continue
            bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    kit.link(o)
    o.location = loc
    kit.assign(o, mat or terrain_mat("terrain"))
    kit.smooth(o, 180)
    # store heights for scattering
    o["_h"] = 0
    island_data = {"obj": o, "X": X * radius, "Y": Y * radius, "H": h, "rr": rr, "n": n}
    if underside:
        # rocky cone under a floating island
        cs = []
        for k in range(10):
            t = k / 9
            z = -t * underside
            cs.append((0, 0, z))
        bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=radius * 0.05, radius2=radius * 0.95, depth=underside,
                                        location=(loc[0], loc[1], loc[2] - underside / 2 - 2))
        cone = bpy.context.active_object
        mod = cone.modifiers.new("d", "DISPLACE")
        tex = bpy.data.textures.new(name + "_t", "CLOUDS")
        tex.noise_scale = radius * 0.2
        mod.texture = tex
        mod.strength = radius * 0.25
        sub = cone.modifiers.new("s", "SUBSURF")
        sub.levels = 2
        cone.modifiers.move(1, 0)
        kit.assign(cone, kit.noise_mat("float_rock", (0.30, 0.25, 0.22), (0.52, 0.44, 0.36), scale=0.06, bump=0.5))
        island_data["cone"] = cone
    return island_data


def height_at(data, x, y):
    n = data["n"]
    X, H = data["X"], data["H"]
    r = X[0, -1]
    i = int((x / r + 1.25) / 2.5 * (n - 1))
    j = int((y / r + 1.25) / 2.5 * (n - 1))
    if 0 <= i < n and 0 <= j < n:
        return float(H[j, i])
    return -10.0


def slope_at(data, x, y):
    d = data["X"][0, 1] - data["X"][0, 0]
    return abs(height_at(data, x + d, y) - height_at(data, x - d, y)) / (2 * d) + \
        abs(height_at(data, x, y + d) - height_at(data, x, y - d)) / (2 * d)


_tree_mats = {}
_mesh_cache = {}


def cached_mesh(key, make):
    """make() must leave a new object active; its mesh is kept and the object removed."""
    if key not in _mesh_cache:
        make()
        o = bpy.context.active_object
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        me = o.data
        me.name = "cache_" + str(key)
        bpy.data.objects.remove(o)
        _mesh_cache[key] = me
    return _mesh_cache[key]


def inst(me, loc, scale=(1, 1, 1), rot=(0, 0, 0), m=None, name="inst"):
    o = bpy.data.objects.new(name, me)
    kit.link(o)
    o.location = loc
    o.scale = scale
    o.rotation_euler = rot
    if m is not None:
        if not me.materials:
            me.materials.append(m)
        o.material_slots[0].link = "OBJECT"
        o.material_slots[0].material = m
    return o


def _leaf_mat(c):
    key = tuple(round(v, 2) for v in c)
    if key not in _tree_mats:
        _tree_mats[key] = kit.noise_mat(f"leaf_{key}", tuple(v * 0.7 for v in c), c, scale=3, rough=0.8, bump=0.6)
    return _tree_mats[key]


def tree(loc, size=1.0, kind="round", color=(0.24, 0.42, 0.12), rng=random):
    trunk_m = kit.mat("trunk", (0.25, 0.16, 0.09), rough=0.9)
    leaf = _leaf_mat(color)
    objs = []
    x, y, z = loc
    if kind == "pine":
        trunk = cached_mesh("pine_trunk", lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.3, depth=2))
        cone = cached_mesh("pine_cone", lambda: bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=1.0, depth=3.0))
        objs.append(inst(trunk, (x, y, z + size), (size, size, size), m=trunk_m))
        for k in range(3):
            r = (2.4 - k * 0.6) * size
            objs.append(inst(cone, (x, y, z + (2.3 + k * 1.5) * size), (r, r, size), m=leaf))
    else:
        trunk = cached_mesh("round_trunk", lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.28, depth=3))

        def mk():
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0)
            o = bpy.context.active_object
            mod = o.modifiers.new("d", "DISPLACE")
            t = bpy.data.textures.get("leaftex") or bpy.data.textures.new("leaftex", "CLOUDS")
            t.noise_scale = 0.5
            mod.texture = t
            mod.strength = 0.25
            kit.smooth(o, 180)
        ball = cached_mesh("canopy", mk)
        objs.append(inst(trunk, (x, y, z + 1.5 * size), (size, size, size), m=trunk_m))
        for k in range(3):
            off = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0, 1))) * size
            r = (2.0 - k * 0.3) * size
            objs.append(inst(ball, Vector((x, y, z + 3.8 * size)) + off, (r, r, r * 0.85), (0, 0, rng.uniform(0, 6)), m=leaf))
    return objs


def house(loc, size=(5, 4, 3.5), wall=(0.88, 0.82, 0.70), roof=(0.62, 0.22, 0.12), rot=0.0, lit=False):
    x, y, z = loc
    w, d, h = size
    wm = kit.noise_mat(f"wall_{wall}", tuple(v * 0.9 for v in wall), wall, scale=2, bump=0.1)
    rm = kit.noise_mat(f"roof_{roof}", tuple(v * 0.8 for v in roof), roof, scale=4, bump=0.3)
    objs = []
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + h / 2))
    o = bpy.context.active_object
    o.scale = (w, d, h)
    o.rotation_euler.z = rot
    objs.append(kit.assign(o, wm))
    # pitched roof (a prism)
    me = bpy.data.meshes.new("roof")
    bm = bmesh.new()
    ov = 0.4
    pts = [(-w / 2 - ov, -d / 2 - ov, 0), (w / 2 + ov, -d / 2 - ov, 0), (w / 2 + ov, d / 2 + ov, 0), (-w / 2 - ov, d / 2 + ov, 0),
           (-w / 2 - ov, 0, h * 0.6), (w / 2 + ov, 0, h * 0.6)]
    v = [bm.verts.new(p) for p in pts]
    for f in ((v[0], v[1], v[5], v[4]), (v[2], v[3], v[4], v[5]), (v[0], v[4], v[3]), (v[1], v[2], v[5])):
        bm.faces.new(f)
    bm.to_mesh(me)
    bm.free()
    r = bpy.data.objects.new("Roof", me)
    kit.link(r)
    r.location = (x, y, z + h)
    r.rotation_euler.z = rot
    objs.append(kit.assign(r, rm))
    if lit:
        wmat = kit.mat("house_window", (1, 0.7, 0.4), emit=(1.0, 0.65, 0.3), emit_strength=8)
        for sx in (-0.25, 0.25):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + h * 0.55))
            o = bpy.context.active_object
            o.scale = (w * 0.12, d + 0.05, h * 0.22)
            o.location = (x + math.cos(rot) * sx * w, y + math.sin(rot) * sx * w, z + h * 0.55)
            o.rotation_euler.z = rot
            objs.append(kit.assign(o, wmat))
    return objs


def scatter_trees(data, count, rng, min_h=3.0, max_slope=0.9, kinds=("round",), colors=((0.24, 0.42, 0.12),), size=(0.8, 1.5), avoid=None):
    o = data["obj"]
    L = o.location
    r = data["X"][0, -1]
    placed = 0
    tries = 0
    while placed < count and tries < count * 30:
        tries += 1
        x, y = rng.uniform(-r, r), rng.uniform(-r, r)
        if avoid and any((x - ax) ** 2 + (y - ay) ** 2 < ar * ar for ax, ay, ar in avoid):
            continue
        h = height_at(data, x, y)
        if h < min_h or slope_at(data, x, y) > max_slope:
            continue
        tree((L.x + x, L.y + y, L.z + h - 0.3), rng.uniform(*size), rng.choice(kinds), rng.choice(colors), rng)
        placed += 1


def _blob_mesh(variant):
    def mk():
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=1.0)
        o = bpy.context.active_object
        mod = o.modifiers.new("d", "DISPLACE")
        t = bpy.data.textures.new(f"cloudtex{variant}", "CLOUDS")
        t.noise_scale = 0.45 + 0.1 * variant
        mod.texture = t
        mod.strength = 0.22
        mod.mid_level = 0.5
        o.location = (variant * 3.1, variant * 1.7, 0)  # shifts the noise per variant
        bpy.ops.object.modifier_apply(modifier="d")
        o.location = (0, 0, 0)
        kit.smooth(o, 180)
    return cached_mesh(("blob", variant), mk)


def cloud(center, size=(30, 20, 12), seed=0, m=None, blobs=14, flat_bottom=True):
    """Cumulus heap: a wide flat base layer and smaller blobs piled on top."""
    rng = random.Random(seed)
    m = m or cloud_mat()
    cx, cy, cz = center
    sx, sy, sz = size
    objs = []
    layers = 3
    for L in range(layers):
        f = 1.0 - L / layers  # footprint shrinks going up
        cnt = max(3, int(blobs * f * 0.7))
        for k in range(cnt):
            a = rng.uniform(0, 6.283)
            d = math.sqrt(rng.random())
            px = cx + math.cos(a) * d * sx * 0.55 * f
            py = cy + math.sin(a) * d * sy * 0.55 * f
            rad = max(2.0, rng.uniform(0.22, 0.38) * min(sx, sy) * (0.6 + 0.4 * f) * (1.0 - 0.35 * d))
            zr = rad * (0.55 if L == 0 else 0.85)
            pz = cz + L * sz * 0.33 + (zr * 0.35 if L else 0)
            objs.append(inst(_blob_mesh(rng.randint(0, 5)), (px, py, pz), (rad, rad, zr), (0, 0, rng.uniform(0, 6)), m=m, name="Cloud"))
    return objs


def cloud_sea(z=-20, extent=900, count=40, seed=3, m=None, avoid=None, scale=1.0):
    rng = random.Random(seed)
    objs = []
    for k in range(count):
        x, y = rng.uniform(-extent, extent), rng.uniform(-extent, extent)
        if avoid and any((x - ax) ** 2 + (y - ay) ** 2 < ar * ar for ax, ay, ar in avoid):
            continue
        s = rng.uniform(30, 80) * scale
        objs += cloud((x, y, z + rng.uniform(-5, 5)), (s, s * rng.uniform(0.6, 1.0), s * 0.35), seed=k + seed * 100, m=m,
                      blobs=rng.randint(6, 12))
    return objs
