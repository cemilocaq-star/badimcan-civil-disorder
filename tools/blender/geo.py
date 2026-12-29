# Small procedural mesh kit -> GLB. All coordinates are Godot's (Y up, +Z front). UVs are in metres.
import numpy as np, json, struct, math, os
from contextlib import contextmanager

MODELS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models")

def rot(x=0.0, y=0.0, z=0.0):
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]); Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Y @ X @ Z

def M(pos=(0, 0, 0), r=(0, 0, 0), s=(1, 1, 1)):
    m = np.eye(4); m[:3, :3] = rot(*r) @ np.diag(s); m[:3, 3] = pos
    return m

def unit(v):
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)

def spline(pts, n):
    """Catmull-Rom through pts (any dimension), n samples."""
    p = np.array(pts, float); p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    segs = len(p) - 3; out = []
    for k in range(n):
        u = k / (n - 1) * segs; i = min(int(u), segs - 1); t = u - i
        a, b, c, d = p[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)

class Builder:
    def __init__(self):
        self.nodes = {}
        self.stack = [np.eye(4)]
        self.node("root")

    def node(self, name, origin=(0, 0, 0)):
        if name not in self.nodes:
            self.nodes[name] = {"origin": np.array(origin, float), "mats": {}}
        self.cur = self.nodes[name]
        return self

    @contextmanager
    def at(self, pos=(0, 0, 0), r=(0, 0, 0), s=(1, 1, 1), m=None):
        self.stack.append(self.stack[-1] @ (M(pos, r, s) if m is None else m))
        try:
            yield self
        finally:
            self.stack.pop()

    def add(self, mat, V, N, UV, F):
        m = self.stack[-1]; A = m[:3, :3]
        V = np.asarray(V, float) @ A.T + m[:3, 3]
        N = unit(np.asarray(N, float) @ np.linalg.inv(A))
        F = np.asarray(F, np.int64)
        if np.linalg.det(A) < 0:
            F = F[:, ::-1]
        # drop degenerate triangles (poles, collapsed rows)
        e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        F = F[np.linalg.norm(e, axis=1) > 1e-10]
        d = self.cur["mats"].setdefault(mat, {"V": [], "N": [], "UV": [], "F": [], "C": None, "n": 0})
        d["V"].append(V); d["N"].append(N); d["UV"].append(np.asarray(UV, float)); d["F"].append(F + d["n"]); d["n"] += len(V)

    @staticmethod
    def _quads(rows, cols):
        i, j = np.mgrid[0:rows - 1, 0:cols - 1]
        a = (i * cols + j).ravel()
        return np.concatenate([np.c_[a, a + 1, a + cols + 1], np.c_[a, a + cols + 1, a + cols]])

    def grid(self, mat, P, UV=None, wrap=False, flip=False):
        """P: (rows, cols, 3). Front side = d/dcol x d/drow (flip to invert). wrap: last column repeats first."""
        P = np.asarray(P, float); rows, cols = P.shape[:2]
        du = np.gradient(P, axis=1); dv = np.gradient(P, axis=0)
        if wrap:
            du[:, 0] = du[:, -1] = (P[:, 1] - P[:, -2]) / 2
        N = np.cross(du, dv)
        bad = np.linalg.norm(N, axis=2) < 1e-9
        if bad.any():
            fill = unit(np.where(bad[..., None], 0, N)).copy()
            for r in range(rows):
                if bad[r].any():
                    near = r + 1 if r + 1 < rows else r - 1
                    fill[r][bad[r]] = unit(fill[near].mean(0))
            N = fill
        N = unit(N)
        if flip:
            N = -N
        if UV is None:
            lu = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[rows // 2], axis=0), axis=1))]
            lv = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, 0], axis=0), axis=1))]
            UV = np.stack(np.meshgrid(lu, -lv), -1)
        F = self._quads(rows, cols)
        if flip:
            F = F[:, ::-1]
        self.add(mat, P.reshape(-1, 3), N.reshape(-1, 3), np.asarray(UV).reshape(-1, 2), F)

    def box(self, mat, size, pos=(0, 0, 0), r=(0, 0, 0), bevel=.025, seg=1):
        h = np.array(size, float) / 2
        b = min(bevel, h.min() * .9)
        with self.at(pos, r):
            def steps(a):
                return np.r_[np.linspace(-h[a], -h[a] + b, seg + 1), np.linspace(h[a] - b, h[a], seg + 1)]
            for axis in range(3):
                for side in (-1.0, 1.0):
                    u, v = (axis + 1) % 3, (axis + 2) % 3
                    su, sv = steps(u), steps(v)
                    P = np.zeros((len(sv), len(su), 3))
                    P[..., axis] = h[axis] * side; P[..., u] = su[None, :]; P[..., v] = sv[:, None]
                    inner = np.clip(P, -h + b, h - b)
                    n = unit(P - inner); pos_ = inner + n * b
                    x, y, z = pos_[..., 0], pos_[..., 1], pos_[..., 2]
                    uv = np.stack([[-side * z, -y], [x, side * z], [side * x, -y]][axis], -1)
                    F = self._quads(len(sv), len(su))
                    if side < 0:
                        F = F[:, ::-1]
                    self.add(mat, pos_.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), F)

    def lathe(self, mat, profile, pos=(0, 0, 0), r=(0, 0, 0), s=(1, 1, 1), seg=32, sharp=38, arc=(0, 2 * math.pi), ripple=None):
        """profile: [(radius, y)] listed bottom -> top, outward normals."""
        p = np.array(profile, float)
        d = np.diff(p, axis=0); n2 = unit(np.c_[d[:, 1], -d[:, 0]])
        rings, norms = [], []
        for i in range(len(p)):
            if i == 0: rings.append(p[0]); norms.append(n2[0])
            elif i == len(p) - 1: rings.append(p[i]); norms.append(n2[-1])
            elif np.dot(n2[i - 1], n2[i]) > math.cos(math.radians(sharp)):
                rings.append(p[i]); norms.append(unit(n2[i - 1] + n2[i]))
            else:
                rings += [p[i], p[i]]; norms += [n2[i - 1], n2[i]]
        rings, norms = np.array(rings), np.array(norms)
        th = np.linspace(arc[0], arc[1], seg + 1)
        sin, cos = np.sin(th), np.cos(th)
        rad = rings[:, 0][:, None] * np.ones_like(th)[None, :]
        if ripple:
            rad = rad * (1 + ripple[1] * np.cos(th * ripple[0])[None, :])
        P = np.stack([rad * sin, np.repeat(rings[:, 1:2], seg + 1, 1), rad * cos], -1)
        N = np.stack([norms[:, 0:1] * sin, np.repeat(norms[:, 1:2], seg + 1, 1), norms[:, 0:1] * cos], -1)
        length = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rings, axis=0), axis=1))]
        UV = np.stack(np.meshgrid(th * max(p[:, 0].max(), .01), -length), -1)
        with self.at(pos, r, s):
            self.add(mat, P.reshape(-1, 3), N.reshape(-1, 3), UV.reshape(-1, 2), self._quads(len(rings), seg + 1))

    def cyl(self, mat, radius, height, pos=(0, 0, 0), r=(0, 0, 0), seg=24, top=None, bevel=None):
        t = radius if top is None else top
        b = min(radius * .25, height * .25, .02) if bevel is None else bevel
        h = height / 2
        prof = [(0, -h), (radius - b, -h), (radius, -h + b), (t, h - b), (max(t - b, 0), h), (0, h)]
        self.lathe(mat, prof, pos, r, seg=seg)

    def sphere(self, mat, radii, pos=(0, 0, 0), r=(0, 0, 0), seg=24, rings=None, lat=(-90, 90)):
        rr = np.array(radii, float) * np.ones(3)
        a = np.radians(np.linspace(lat[0], lat[1], rings or max(6, seg // 2) + 1))
        with self.at(pos, r, rr):
            self.lathe(mat, list(zip(np.cos(a), np.sin(a))), seg=seg, sharp=80)

    def torus(self, mat, R, tube, pos=(0, 0, 0), r=(0, 0, 0), seg=40, sides=12, s=(1, 1, 1)):
        a = np.linspace(0, 2 * math.pi, sides + 1)
        prof = [(R + tube * math.cos(x), tube * math.sin(x)) for x in a]
        self.lathe(mat, prof, pos, r, s=s, seg=seg, sharp=80)

    def tube(self, mat, pts, radii, seg=12, samples=None, cap=True, ridges=None, smooth=True, flat=1.0, up=(0, 0, 1)):
        pts = np.array(pts, float)
        path = spline(pts, samples or max(2, (len(pts) - 1) * 8 + 1)) if smooth and len(pts) > 2 else pts
        radii = np.atleast_1d(np.array(radii, float))
        rad = np.interp(np.linspace(0, 1, len(path)), np.linspace(0, 1, len(radii)), radii)
        T = unit(np.gradient(path, axis=0))
        n = np.array(up, float)
        if abs(np.dot(n, T[0])) > .9:
            n = np.array((1.0, 0, 0)) if abs(T[0][0]) < .9 else np.array((0, 1.0, 0))
        th = np.linspace(0, 2 * math.pi, seg + 1)
        P = []
        for i in range(len(path)):
            n = unit(n - T[i] * np.dot(n, T[i])); bn = np.cross(T[i], n)
            rr = rad[i] * (1 + (ridges[1] * np.cos(th * ridges[0]) if ridges else 0))
            P.append(path[i] + (np.cos(th) * rr)[:, None] * n + (np.sin(th) * rr * flat)[:, None] * bn)
        P = np.array(P)
        self.grid(mat, P, wrap=True)
        if cap:
            for end, sign in ((0, -1), (len(path) - 1, 1)):
                ring = P[end][:-1]; c = path[end]
                V = np.vstack([c, ring]); N = np.tile(T[end] * sign, (len(V), 1))
                F = [(0, 1 + j, 1 + (j + 1) % seg) for j in range(seg)]
                if sign < 0:
                    F = [f[::-1] for f in F]
                self.add(mat, V, N, (V - c)[:, [0, 2]], F)

    def poly(self, mat, V, F, smooth=False, uv_scale=1.0):
        """Generic triangles; flat shaded unless smooth. UVs box-projected."""
        V = np.asarray(V, float); F = np.asarray(F)
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        if smooth:
            vn = np.zeros_like(V)
            for k in range(3):
                np.add.at(vn, F[:, k], fn)
            W, N = V, unit(vn)
        else:
            W = V[F].reshape(-1, 3); N = np.repeat(unit(fn), 3, 0); F = np.arange(len(W)).reshape(-1, 3)
        ax = np.abs(N).argmax(1)
        uv = np.where((ax == 0)[:, None], W[:, [2, 1]] * (1, -1), np.where((ax == 1)[:, None], W[:, [0, 2]], W[:, [0, 1]] * (1, -1)))
        self.add(mat, W, N, uv * uv_scale, F)

    def prism(self, mat, outline, y0, y1, bevel=.015):
        """Vertical extrusion of a convex XZ outline (counter-clockwise seen from above)."""
        o = np.array(outline, float); n = len(o)
        area = np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1])
        if area > 0:  # in XZ, negative shoelace area = CCW seen from +Y
            o = o[::-1]
        c = o.mean(0)
        def ring(y, k):
            return np.c_[c[0] + (o[:, 0] - c[0]) * k, np.full(n, y), c[1] + (o[:, 1] - c[1]) * k]
        k = 1 - bevel / max(np.linalg.norm(o - c, axis=1).mean(), 1e-3)
        layers = [ring(y0, k), ring(y0 + bevel, 1), ring(y1 - bevel, 1), ring(y1, k)]
        for a, b in zip(layers, layers[1:]):
            P = np.array([np.vstack([a, a[:1]]), np.vstack([b, b[:1]])])
            self.grid(mat, P, wrap=True)
        for y, L, s in ((y0, layers[0], -1), (y1, layers[-1], 1)):
            V = np.vstack([(c[0], y, c[1]), L])
            F = [(0, 1 + j, 1 + (j + 1) % n) for j in range(n)]
            if s < 0:
                F = [f[::-1] for f in F]
            self.add(mat, V, np.tile((0, s, 0), (len(V), 1)), V[:, [0, 2]], F)

    def text(self, mat, string, height, pos, r=(0, 0, 0), depth=.06, max_width=None):
        import bpy
        cu = bpy.data.curves.new("t", "FONT")
        cu.body = string; cu.size = height; cu.extrude = depth / 2; cu.align_x = "CENTER"; cu.align_y = "CENTER"
        cu.resolution_u = 5
        ob = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(ob)
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        me.calc_loop_triangles()
        V = np.array([v.co for v in me.vertices], float)
        F = np.array([t.vertices for t in me.loop_triangles])
        bpy.data.objects.remove(ob)
        k = min(1.0, max_width / np.ptp(V[:, 0])) if max_width else 1.0
        V[:, :2] *= k
        with self.at(pos, r):
            self.poly(mat, V, F)

    # ---- ambient occlusion baked into vertex colours ----
    def bake_ao(self, rays=20, dist=.45, strength=.75, ground=None):
        import bpy  # noqa: F401  (provides mathutils)
        from mathutils.bvhtree import BVHTree
        from mathutils import Vector
        verts, faces = [], []; base = 0
        for nd in self.nodes.values():
            for d in nd["mats"].values():
                for V, F, off in self._chunks(d):
                    verts += V.tolist(); faces += (F + base).tolist(); base += len(V)
        if ground is not None:
            g = 6.0
            verts += [(-g, ground, -g), (-g, ground, g), (g, ground, g), (g, ground, -g)]
            faces += [(base, base + 1, base + 2), (base, base + 2, base + 3)]
        tree = BVHTree.FromPolygons(verts, faces)
        rng = np.random.default_rng(3)
        u1, u2 = (np.arange(rays) + .5) / rays, rng.permutation(rays) / rays
        hemi = np.c_[np.sqrt(u1) * np.cos(2 * np.pi * u2), np.sqrt(u1) * np.sin(2 * np.pi * u2), np.sqrt(1 - u1)]
        for nd in self.nodes.values():
            for d in nd["mats"].values():
                V = np.vstack(d["V"]); N = np.vstack(d["N"])
                ao = np.ones(len(V))
                for i in range(len(V)):
                    n = N[i]; a = np.array((0, 1.0, 0)) if abs(n[1]) < .9 else np.array((1.0, 0, 0))
                    t = unit(np.cross(a, n)); b = np.cross(n, t)
                    o = Vector(V[i] + n * .004)
                    occ = 0.0
                    for h in hemi:
                        hit = tree.ray_cast(o, Vector(t * h[0] + b * h[1] + n * h[2]), dist)
                        if hit[0] is not None:
                            occ += 1 - .5 * hit[3] / dist
                    ao[i] = 1 - strength * occ / rays
                d["C"] = np.clip(ao, .25, 1)

    @staticmethod
    def _chunks(d):
        off = 0
        for V, F in zip(d["V"], d["F"]):
            yield V, F - off, off
            off += len(V)

    def save(self, name):
        out = bytearray(); views, accs, meshes, nodes, mats, midx = [], [], [], [], [], {}
        def put(arr, ct, typ, target, minmax=False):
            raw = arr.tobytes()
            views.append({"buffer": 0, "byteOffset": len(out), "byteLength": len(raw), "target": target})
            out.extend(raw); out.extend(b"\0" * (-len(out) % 4))
            a = {"bufferView": len(views) - 1, "componentType": ct, "type": typ, "count": len(arr)}
            if minmax:
                a["min"] = arr.min(0).tolist(); a["max"] = arr.max(0).tolist()
            accs.append(a); return len(accs) - 1
        tris = 0
        for nname, nd in self.nodes.items():
            prims = []
            for mname, d in nd["mats"].items():
                V = (np.vstack(d["V"]) - nd["origin"]).astype("<f4")
                F = np.vstack(d["F"]).astype("<u4")
                if not len(F):
                    continue
                if mname not in midx:
                    midx[mname] = len(mats)
                    mats.append({"name": mname, "pbrMetallicRoughness": {"baseColorFactor": [.8, .8, .8, 1], "metallicFactor": 0}})
                at = {"POSITION": put(V, 5126, "VEC3", 34962, True),
                      "NORMAL": put(np.vstack(d["N"]).astype("<f4"), 5126, "VEC3", 34962),
                      "TEXCOORD_0": put(np.vstack(d["UV"]).astype("<f4"), 5126, "VEC2", 34962)}
                if d["C"] is not None:
                    at["COLOR_0"] = put(np.repeat(d["C"][:, None], 3, 1).astype("<f4"), 5126, "VEC3", 34962)
                idx = put(F.ravel().astype("<u2"), 5123, "SCALAR", 34963) if len(V) < 65535 else put(F.ravel(), 5125, "SCALAR", 34963)
                prims.append({"attributes": at, "indices": idx, "material": midx[mname]})
                tris += len(F)
            if prims:
                meshes.append({"name": nname, "primitives": prims})
                nodes.append({"name": nname, "mesh": len(meshes) - 1, "translation": nd["origin"].tolist()})
        j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes,
             "meshes": meshes, "materials": mats, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(out)}]}
        t = json.dumps(j).encode(); t += b" " * (-len(t) % 4)
        with open(os.path.join(MODELS, name + ".glb"), "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(out)) + struct.pack("<II", len(t), 0x4E4F534A) + t
                    + struct.pack("<II", len(out), 0x004E4942) + bytes(out))
        print("%-14s %7d tris %6d KB" % (name, tris, (28 + len(t) + len(out)) // 1024))
