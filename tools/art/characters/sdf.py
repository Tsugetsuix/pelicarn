"""Tiny signed-distance modelling kit for the grounded (round 4) characters.

Shapes are functions f(P) -> distance (P: float32 array (..., 3), metres,
z up, +Y forward). Negative = inside. `mesh(...)` samples a shape on a grid,
extracts the surface with naive surface nets (numpy, vectorised) and turns it
into a Blender mesh, decimated to a triangle budget.

Why SDFs: smooth unions give organic, sculpted-looking forms (cheekbones,
knuckles, cloth folds, seams as grooves) from a few primitives, all from code.
"""
import math

import numpy as np

# ---------------------------------------------------------------------------
# Rotations
# ---------------------------------------------------------------------------


def rot(deg):
    """XYZ Euler degrees -> 3x3 (world from local)."""
    x, y, z = [math.radians(a) for a in deg]
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return (Rz @ Ry @ Rx).astype(np.float32)


def _local(P, c, R=None):
    Q = P - np.asarray(c, np.float32)
    if R is not None:
        Q = Q @ R  # = R^T q for row vectors
    return Q


# ---------------------------------------------------------------------------
# Primitives
# ---------------------------------------------------------------------------


def sphere(c, r):
    c = np.asarray(c, np.float32)
    return lambda P: np.linalg.norm(P - c, axis=-1) - r


def ellip(c, r, deg=None):
    r = np.asarray(r, np.float32)
    R = rot(deg) if deg else None

    def f(P):
        Q = _local(P, c, R)
        k0 = np.linalg.norm(Q / r, axis=-1)
        k1 = np.linalg.norm(Q / (r * r), axis=-1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
    return f


def capsule(a, b, ra, rb=None):
    """Round cone-ish capsule from a (radius ra) to b (radius rb)."""
    rb = ra if rb is None else rb
    a = np.asarray(a, np.float32)
    b = np.asarray(b, np.float32)
    ba = b - a
    L2 = float(ba @ ba)

    def f(P):
        pa = P - a
        h = np.clip((pa @ ba) / L2, 0.0, 1.0)
        return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)
    return f


def chain(pts, k=0.0):
    """Capsules through [(x, y, z, r), ...] (smooth-joined when k > 0)."""
    parts = [capsule(p[:3], q[:3], p[3], q[3]) for p, q in zip(pts, pts[1:])]
    return union(*parts, k=k)


def rbox(c, half, r=0.0, deg=None):
    half = np.asarray(half, np.float32)
    R = rot(deg) if deg else None

    def f(P):
        q = np.abs(_local(P, c, R)) - (half - r)
        return np.linalg.norm(np.maximum(q, 0.0), axis=-1) + np.minimum(np.max(q, axis=-1), 0.0) - r
    return f


def torus(c, R_major, r_minor, deg=None, sy=1.0):
    """Torus around local z. sy squashes the ring in local y (ellipse ring)."""
    R = rot(deg) if deg else None

    def f(P):
        Q = _local(P, c, R)
        qx = np.sqrt(Q[..., 0] ** 2 + (Q[..., 1] / sy) ** 2) - R_major
        return np.sqrt(qx ** 2 + Q[..., 2] ** 2) - r_minor
    return f


def cyl(c, r, h, deg=None, round_=0.0):
    """Capped cylinder along local z, half height h."""
    R = rot(deg) if deg else None

    def f(P):
        Q = _local(P, c, R)
        d0 = np.sqrt(Q[..., 0] ** 2 + Q[..., 1] ** 2) - (r - round_)
        d1 = np.abs(Q[..., 2]) - (h - round_)
        return (np.minimum(np.maximum(d0, d1), 0.0)
                + np.sqrt(np.maximum(d0, 0) ** 2 + np.maximum(d1, 0) ** 2) - round_)
    return f


def plane(c, n):
    n = np.asarray(n, np.float32)
    n = n / np.linalg.norm(n)
    c = np.asarray(c, np.float32)
    return lambda P: (P - c) @ n


def lathe(rings, center=(0.0, 0.0)):
    """Solid of revolution with elliptical rings [(z, rx, ry, dy), ...] (approx SDF)."""
    zs = np.array([r[0] for r in rings], np.float32)
    rxs = np.array([r[1] for r in rings], np.float32)
    rys = np.array([r[2] for r in rings], np.float32)
    dys = np.array([r[3] if len(r) > 3 else 0.0 for r in rings], np.float32)
    cx, cy = center

    def f(P):
        z = P[..., 2]
        rx = np.interp(z, zs, rxs)
        ry = np.interp(z, zs, rys)
        dy = np.interp(z, zs, dys)
        x = (P[..., 0] - cx) / rx
        y = (P[..., 1] - cy - dy) / ry
        rr = np.sqrt(x * x + y * y)
        side = (rr - 1.0) * np.minimum(rx, ry)
        cap = np.maximum(zs[0] - z, z - zs[-1])
        return np.maximum(side, cap)
    return f


# ---------------------------------------------------------------------------
# Operators
# ---------------------------------------------------------------------------


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def union(*fs, k=0.0):
    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            d = smin(d, g(P), k)
        return d
    return f


def sub(f, g, k=0.0):
    return lambda P: smax(f(P), -g(P), k)


def inter(f, g, k=0.0):
    return lambda P: smax(f(P), g(P), k)


def shell(f, t):
    """Hollow skin of thickness t around f's surface (outside)."""
    return lambda P: np.abs(f(P) - t * 0.5) - t * 0.5


def offset(f, d):
    return lambda P: f(P) - d


def displace(f, fn):
    """Add a displacement field fn(P) (positive = push surface in)."""
    return lambda P: f(P) + fn(P)


def blend(f, g, k):
    return lambda P: smin(f(P), g(P), k)


# ---------------------------------------------------------------------------
# Noise (cheap, deterministic) for folds and clumps
# ---------------------------------------------------------------------------


def vnoise(P, freq, seed=0):
    """Smooth 3D value noise in [-1, 1]."""
    Q = P * freq + seed * 17.13
    i = np.floor(Q)
    fr = Q - i
    u = fr * fr * (3 - 2 * fr)
    i = i.astype(np.int64)

    def h(ix, iy, iz):
        n = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
        n = (n ^ (n >> 13)) * 1274126177
        return ((n & 0xFFFF) / 32767.5 - 1.0).astype(np.float32)
    x, y, z = i[..., 0], i[..., 1], i[..., 2]
    ux, uy, uz = u[..., 0], u[..., 1], u[..., 2]
    def lerp(a, b, t):
        return a + (b - a) * t
    c00 = lerp(h(x, y, z), h(x + 1, y, z), ux)
    c10 = lerp(h(x, y + 1, z), h(x + 1, y + 1, z), ux)
    c01 = lerp(h(x, y, z + 1), h(x + 1, y, z + 1), ux)
    c11 = lerp(h(x, y + 1, z + 1), h(x + 1, y + 1, z + 1), ux)
    return lerp(lerp(c00, c10, uy), lerp(c01, c11, uy), uz)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------------------
# Meshing
# ---------------------------------------------------------------------------


def sample(f, lo, hi, h):
    lo = np.asarray(lo, np.float32)
    hi = np.asarray(hi, np.float32)
    n = np.ceil((hi - lo) / h).astype(int) + 1
    xs = lo[0] + np.arange(n[0], dtype=np.float32) * h
    ys = lo[1] + np.arange(n[1], dtype=np.float32) * h
    zs = lo[2] + np.arange(n[2], dtype=np.float32) * h
    F = np.empty(tuple(n), np.float32)
    # Evaluate in z slabs to bound memory.
    step = max(1, int(1_500_000 // (n[0] * n[1])))
    for k0 in range(0, n[2], step):
        zz = zs[k0:k0 + step]
        P = np.stack(np.meshgrid(xs, ys, zz, indexing="ij"), axis=-1)
        F[:, :, k0:k0 + step] = f(P)
    # Close the box so the surface is watertight.
    F[0, :, :] = np.maximum(F[0, :, :], h)
    F[-1, :, :] = np.maximum(F[-1, :, :], h)
    F[:, 0, :] = np.maximum(F[:, 0, :], h)
    F[:, -1, :] = np.maximum(F[:, -1, :], h)
    F[:, :, 0] = np.maximum(F[:, :, 0], h)
    F[:, :, -1] = np.maximum(F[:, :, -1], h)
    return F, lo


def surface_nets(F, lo, h):
    """Quads (as index lists) + vertices from a sampled field."""
    nx, ny, nz = F.shape
    inside = F < 0
    cs = np.zeros((nx - 1, ny - 1, nz - 1, 3), np.float64)
    cn = np.zeros((nx - 1, ny - 1, nz - 1), np.int32)
    quads = []
    for ax in range(3):
        sl0 = [slice(None)] * 3
        sl1 = [slice(None)] * 3
        sl0[ax] = slice(0, -1)
        sl1[ax] = slice(1, None)
        f0 = F[tuple(sl0)]
        f1 = F[tuple(sl1)]
        cross = inside[tuple(sl0)] != inside[tuple(sl1)]
        idx = np.nonzero(cross)
        if len(idx[0]) == 0:
            continue
        a = f0[idx]
        b = f1[idx]
        t = a / (a - b)
        pt = np.stack(idx, axis=-1).astype(np.float64)
        pt[:, ax] += t
        o1, o2 = [a_ for a_ in range(3) if a_ != ax]
        cells = []
        for d1, d2 in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = [idx[0].copy(), idx[1].copy(), idx[2].copy()]
            c[o1] = c[o1] - d1
            c[o2] = c[o2] - d2
            cells.append(c)
        valid = np.ones(len(t), bool)
        for c in cells:
            for a_ in range(3):
                lim = F.shape[a_] - 1
                valid &= (c[a_] >= 0) & (c[a_] < lim)
        for c in cells:
            cc = tuple(x[valid] for x in c)
            np.add.at(cs, cc, pt[valid])
            np.add.at(cn, cc, 1)
        flip = inside[tuple(sl0)][idx][valid]
        quads.append((ax, [tuple(x[valid] for x in c) for c in cells], flip))
    active = cn > 0
    vid = -np.ones(cn.shape, np.int64)
    vid[active] = np.arange(int(active.sum()))
    verts = cs[active] / cn[active][:, None]
    verts = verts * h + lo
    faces = []
    for ax, cells, flip in quads:
        q = np.stack([vid[c] for c in cells], axis=-1)
        # Orientation: (o1, o2) order follows the right hand around +ax.
        q[flip] = q[flip][:, ::-1]
        faces.append(q)
    faces = np.concatenate(faces) if faces else np.zeros((0, 4), np.int64)
    return verts.astype(np.float32), faces


def relax(verts, faces, n=2, k=0.5):
    """Laplacian smoothing on the quad mesh (keeps features soft but clean)."""
    V = verts.astype(np.float64)
    nv = len(V)
    e = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 3]], faces[:, [3, 0]]])
    for _ in range(n):
        acc = np.zeros_like(V)
        cnt = np.zeros(nv)
        np.add.at(acc, e[:, 0], V[e[:, 1]])
        np.add.at(cnt, e[:, 0], 1)
        np.add.at(acc, e[:, 1], V[e[:, 0]])
        np.add.at(cnt, e[:, 1], 1)
        m = cnt > 0
        V[m] = V[m] + k * (acc[m] / cnt[m, None] - V[m])
    return V.astype(np.float32)


def project(f, verts, iters=2, eps=1e-4):
    """Pull vertices back onto the zero set (after relaxing)."""
    V = verts.astype(np.float32)
    for _ in range(iters):
        d = f(V)
        g = np.stack([(f(V + np.array(o, np.float32)) - d) / eps
                      for o in ((eps, 0, 0), (0, eps, 0), (0, 0, eps))], axis=-1)
        gl = np.linalg.norm(g, axis=-1, keepdims=True)
        V = V - (d[:, None] * g / np.maximum(gl * gl, 1e-8))
    return V


def mesh(name, material, f, lo, hi, h=0.004, tris=2000, smooth_iter=2):
    """Mesh shape f inside box lo..hi at voxel size h, decimated to ~tris triangles."""
    import bpy
    F, lo_ = sample(f, lo, hi, h)
    verts, faces = surface_nets(F, lo_, h)
    if len(faces) == 0:
        raise RuntimeError("empty SDF mesh: " + name)
    verts = relax(verts, faces, n=smooth_iter)
    pv = project(f, verts, iters=1)
    # Guard: a bad gradient (noise, sharp cuts) can fling a vertex far away -> spikes.
    moved = np.linalg.norm(pv - verts, axis=-1)
    verts = np.where((moved < 1.5 * h)[:, None] & np.isfinite(pv), pv, verts).astype(np.float32)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts.tolist(), [], faces.tolist())
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if material:
        me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    cur = len(faces) * 2
    if tris and cur > tris:
        mod = ob.modifiers.new("dec", "DECIMATE")
        mod.ratio = tris / cur
        mod.use_collapse_triangulate = True
    finish(ob)
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris and n > tris * 1.3:
        # Collapse stalls on surface-nets slivers: weld near-duplicates, then retry.
        import bmesh
        import bpy
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=h * 0.35)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=h * 0.2)
        bm.to_mesh(ob.data)
        bm.free()
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        if n > tris:
            mod = ob.modifiers.new("dec2", "DECIMATE")
            mod.ratio = tris / n
            mod.use_collapse_triangulate = True
            finish(ob)
    sdf_normals(ob, f, h)
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris and n > tris * 1.3:
        print("  over budget:", name, n, "want", tris)
    return ob


def finish(ob):
    """Apply modifiers, triangulate nothing, make normals point outward."""
    import bpy
    import bmesh
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    for p in ob.data.polygons:
        p.use_smooth = True


def sdf_normals(ob, f, h):
    """Custom normals from the SDF gradient: smooth shading that survives
    decimation (the mesh keeps few triangles, the light reads the real shape)."""
    me = ob.data
    V = np.array([v.co[:] for v in me.vertices], np.float32)
    if len(V) == 0:
        return
    e = max(h * 0.75, 0.0006)
    g = np.stack([f(V + np.array(o, np.float32)) - f(V - np.array(o, np.float32))
                  for o in ((e, 0, 0), (0, e, 0), (0, 0, e))], axis=-1)
    gl = np.linalg.norm(g, axis=-1, keepdims=True)
    ok = np.isfinite(gl[:, 0]) & (gl[:, 0] > 1e-9)
    N = np.where(ok[:, None], g / np.maximum(gl, 1e-9), 0.0)
    # Fall back to the mesh normal where the gradient is unreliable or flipped.
    mn = np.array([v.normal[:] for v in me.vertices], np.float32)
    bad = (~ok) | (np.sum(N * mn, axis=-1) < 0.2)
    N[bad] = mn[bad]
    try:
        me.normals_split_custom_set_from_vertices([tuple(map(float, n)) for n in N])
    except Exception as ex:  # older Blender: needs auto smooth
        print("custom normals failed", ob.name, ex)
