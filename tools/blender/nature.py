# Trees, palm, bush, grass, flowers, rocks: python3 tools/blender/nature.py
from geo import *
PI = math.pi

def card(b, mat, c, size, normal, up_hint, soft):
    """leaf card: quad facing `normal`, lit with the `soft` crown normal"""
    n = unit(np.array(normal, float)); a = unit(np.cross(up_hint, n)); u = np.cross(n, a)
    s = size / 2
    V = [c - a * s - u * s, c + a * s - u * s, c + a * s + u * s, c - a * s + u * s]
    b.add(mat, V, np.tile(unit(soft), (4, 1)), [(0, 1), (1, 1), (1, 0), (0, 0)], [(0, 1, 2), (0, 2, 3)])

def rnd_unit(rng):
    return unit(rng.standard_normal(3))

def tree(name, cards, size, seg):
    rng = np.random.default_rng(11)
    b = Builder()
    b.tube("bark", [(0, -.25, 0), (0, .15, 0), (.02, 1.3, 0), (.1, 2.5, .05), (.03, 3.6, -.03)], [.52, .34, .27, .2, .13], seg=seg, samples=16, ridges=(9, .07))
    for k in range(5):  # root flare
        a = k * 2 * PI / 5 + .4
        b.tube("bark", [(.12 * math.cos(a), .5, .12 * math.sin(a)), (.38 * math.cos(a), .07, .38 * math.sin(a)), (.72 * math.cos(a), -.12, .72 * math.sin(a))], [.13, .09, .02], seg=max(6, seg // 3), samples=8)
    crown = np.array((0, 4.55, 0)); ell = np.array((2.45, 1.95, 2.45))
    tips = []
    for k in range(7):
        a = k * 2.4 + rng.uniform(-.3, .3); y = 1.95 + k * .22
        p0 = np.array((.04, y, 0)); d = np.array((math.cos(a), 0, math.sin(a)))
        p1 = p0 + d * .85 + (0, .65 + rng.uniform(-.2, .2), 0); p2 = p0 + d * rng.uniform(1.6, 2.1) + (0, rng.uniform(1.2, 2.0), 0)
        b.tube("bark", [p0, p1, p2], [.12, .075, .035], seg=max(5, seg // 2), samples=10)
        tips.append(p2)
        for j in (-1, 1):
            q = p1 + np.array((math.cos(a + j * 1.0), rng.uniform(.5, 1.2), math.sin(a + j * 1.0))) * .9
            b.tube("bark", [p1, (p1 + q) / 2 + (0, .12, 0), q], [.055, .035, .015], seg=5, samples=6, cap=False)
            tips.append(q)
    tips.append(np.array((0, 6.0, 0)))
    for i in range(cards):
        if i % 2:
            c = tips[(i // 2) % len(tips)] + rnd_unit(rng) * rng.uniform(0, .75)
        else:
            c = crown + rnd_unit(rng) * ell * rng.uniform(.55, 1.0)
        soft = (c - crown) / ell ** 2 + (0, .12, 0)
        normal = unit(soft) * .6 + rnd_unit(rng)
        card(b, "leaves", c, size * rng.uniform(.75, 1.2), normal, rnd_unit(rng), soft)
    b.save(name)

def bush():
    rng = np.random.default_rng(4); b = Builder()
    for i in range(170):
        d = rnd_unit(rng); d[1] = abs(d[1])
        c = d * (.55, .6, .55) * rng.uniform(.45, 1.0) + (0, .12, 0)
        card(b, "leaves", c, rng.uniform(.26, .4), d * .7 + rnd_unit(rng), rnd_unit(rng), d + (0, .4, 0))
    b.save("bush")

def palm():
    rng = np.random.default_rng(8); b = Builder()
    pts = [(0, -.2, 0), (.1, 1.6, 0), (.45, 3.4, 0), (1.0, 5.2, 0)]
    b.tube("palmbark", pts, [.34, .24, .2, .17], seg=24, samples=40)
    path = spline(pts, 40)
    for i in range(1, 38):
        p = path[i]; T = unit(path[i + 1] - path[i - 1]); r = np.interp(i / 39, [0, .33, .66, 1], [.34, .24, .2, .17])
        b.torus("palmbark", r, .035, p, r=(0, 0, -math.atan2(T[0], T[1])), seg=24, sides=6)
    top = np.array(pts[-1])
    b.sphere("palmbark", (.3, .4, .3), top, seg=20)
    for k in range(4):
        a = k * 1.7
        b.sphere("coconut", (.17, .2, .17), top + (.27 * math.cos(a), -.22, .27 * math.sin(a)), seg=20)
    for f in range(11):
        a = f * 2 * PI / 11 + rng.uniform(-.15, .15); d = np.array((math.cos(a), 0, math.sin(a)))
        lift = rng.uniform(.3, 1.5) if f % 2 else rng.uniform(-.1, .6)
        length = rng.uniform(2.6, 3.3)
        spine = spline([top, top + d * length * .35 + (0, lift * .75, 0), top + d * length * .72 + (0, lift * .65, 0), top + d * length + (0, lift - 1.3, 0)], 28)
        b.tube("palmstem", list(spine), [.045, .008], seg=6, smooth=False, cap=False)
        for i in range(2, 27):
            p = spine[i]; T = unit(spine[i + 1] - spine[i - 1]); side = unit(np.cross(T, (0, 1, 0)))
            ln = .72 * math.sin(PI * (i / 28) ** .8) + .12
            for s in (-1, 1):
                m = p + side * s * ln * .55 + T * ln * .3 - (0, ln * .12, 0)
                e = p + side * s * ln + T * ln * .62 - (0, ln * .42, 0)
                w = T * .045
                V = [p - w * .4, p + w * .4, m + w, m - w, e]
                F = [(0, 1, 2), (0, 2, 3), (3, 2, 4)]
                nrm = unit(np.cross(T, side * s)); nrm = nrm if nrm[1] > 0 else -nrm
                b.add("palmleaf", V, np.tile(nrm, (5, 1)), [(0, 0), (.1, 0), (.1, .5), (0, .5), (.05, 1)], F)
    b.save("palm")

def grass():
    rng = np.random.default_rng(2); b = Builder()
    for k in range(22):
        a = rng.uniform(0, 2 * PI); r = rng.uniform(0, .24) ** 1.0
        base = np.array((r * math.cos(a), 0, r * math.sin(a)))
        lean = np.array((math.cos(a), 0, math.sin(a))) * rng.uniform(.03, .2)
        h = rng.uniform(.16, .36); w = rng.uniform(.011, .019)
        side = unit(np.array((math.cos(a + 1.7), 0, math.sin(a + 1.7)))) * w
        V, UV = [], []
        for i, t in enumerate((0, .4, .75, 1.0)):
            c = base + lean * t * t + (0, h * (t - .15 * t * t), 0)
            k_ = 1 - t * t * .92
            V += [c - side * k_, c + side * k_]; UV += [(0, t), (1, t)]
        F = [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4), (4, 5, 7), (4, 7, 6)]
        nrm = unit(np.array((lean[0], 1.2, lean[2])))
        b.add("grassblade", V, np.tile(nrm, (8, 1)), UV, F)
    b.save("grass")

def flowers():
    rng = np.random.default_rng(6); b = Builder()
    for k in range(6):
        p = np.array((rng.uniform(-.25, .25), 0, rng.uniform(-.25, .25))); h = rng.uniform(.18, .34)
        top = p + (rng.uniform(-.03, .03), h, rng.uniform(-.03, .03))
        b.tube("palmstem", [p, (p + top) / 2 + (.015, 0, 0), top], [.008, .006], seg=5, samples=5, cap=False)
        col = ["petal_ffd54f", "petal_ff5c8d", "petal_f5f5f5", "petal_b388ff"][k % 4]
        for j in range(7):
            a = j * 2 * PI / 7
            b.sphere(col, (.04, .008, .022), top + (.042 * math.cos(a), .004, .042 * math.sin(a)), r=(0, -a, 0), seg=8)
        b.sphere("petal_ff8f00", (.022, .016, .022), top + (0, .012, 0), seg=10)
    b.save("flowers")

def rock():
    rng = np.random.default_rng(9); b = Builder()
    lat = np.linspace(-PI / 2, PI / 2, 15); lon = np.linspace(0, 2 * PI, 23)
    D = np.stack([np.cos(lat)[:, None] * np.sin(lon), np.repeat(np.sin(lat)[:, None], len(lon), 1), np.cos(lat)[:, None] * np.cos(lon)], -1)
    bumps = [(rnd_unit(rng), rng.uniform(-.22, .28), rng.uniform(2, 7)) for _ in range(34)]
    k = np.ones(D.shape[:2])
    for d, amp, sharp in bumps:
        k += amp * np.clip(D @ d, 0, 1) ** sharp
    P = D * k[..., None] * (1.0, .68, .85)
    V = P.reshape(-1, 3); F = Builder._quads(len(lat), len(lon))
    e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    b.poly("rock", V, F[np.linalg.norm(e, axis=1) > 1e-9])
    b.save("rock")

tree("tree_hi", 950, .92, 20)
tree("tree", 190, 1.75, 9)
bush(); palm(); grass(); flowers(); rock()
