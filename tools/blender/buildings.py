# City buildings: python3 tools/blender/buildings.py
from geo import *
PI = math.pi
D = .2  # window recess

def quad(b, mat, pts, normal):
    V = np.array(pts, float)
    ax = np.abs(normal).argmax()
    uv = V[:, [[2, 1], [0, 2], [0, 1]][ax]] * ((1, -1) if ax != 1 else (1, 1))
    b.add(mat, V, np.tile(normal, (4, 1)), uv, [(0, 1, 2), (0, 2, 3)])

def wall(b, mat, width, v0, v1, holes, reveal=True, depth=D):
    """flat wall in the local XY plane facing +Z, with rectangular holes [(u0, v0, u1, v1)]"""
    us = sorted({-width / 2, width / 2, *[h[0] for h in holes], *[h[2] for h in holes]})
    vs = sorted({v0, v1, *[h[1] for h in holes if v0 < h[1] < v1], *[h[3] for h in holes if v0 < h[3] < v1]})
    for a, c in zip(us, us[1:]):
        for p, q in zip(vs, vs[1:]):
            mu, mv = (a + c) / 2, (p + q) / 2
            if not any(h[0] < mu < h[2] and h[1] < mv < h[3] for h in holes):
                quad(b, mat, [(a, p, 0), (c, p, 0), (c, q, 0), (a, q, 0)], (0, 0, 1))
    if reveal:
        for a, p, c, q in holes:
            if not (v0 <= p and q <= v1):
                continue
            quad(b, mat, [(a, p, 0), (a, p, -depth), (a, q, -depth), (a, q, 0)], (1, 0, 0))
            quad(b, mat, [(c, p, -depth), (c, p, 0), (c, q, 0), (c, q, -depth)], (-1, 0, 0))
            quad(b, mat, [(a, p, 0), (c, p, 0), (c, p, -depth), (a, p, -depth)], (0, 1, 0))
            quad(b, mat, [(a, q, -depth), (c, q, -depth), (c, q, 0), (a, q, 0)], (0, -1, 0))

def side(b, k, w, d):
    """context for facade k (0 front, 1 back, 2 right, 3 left); returns (context, facade width)"""
    return [b.at((0, 0, d / 2)), b.at((0, 0, -d / 2), (0, PI, 0)), b.at((w / 2, 0, 0), (0, PI / 2, 0)), b.at((-w / 2, 0, 0), (0, -PI / 2, 0))][k], (w if k < 2 else d)

def window(b, h, lit, sill="stone", frame="frame", lintel=True, blind=False):
    a, p, c, q = h
    u, v, w, ht = (a + c) / 2, (p + q) / 2, c - a, q - p
    z = -D + .045
    for y in (p + .035, q - .035):
        b.box(frame, (w, .07, .07), (u, y, z), bevel=.012)
    for x in (a + .035, c - .035):
        b.box(frame, (.07, ht - .14, .07), (x, v, z), bevel=.012)
    if w > .8:
        b.box(frame, (.05, ht - .14, .05), (u, v, z - .008), bevel=.01)
    if ht > 1.0:
        b.box(frame, (w - .14, .045, .048), (u, p + ht * .66, z - .01), bevel=.008)
    quad(b, "winlit" if lit else "windark", [(a + .03, p + .03, -D + .02), (c - .03, p + .03, -D + .02), (c - .03, q - .03, -D + .02), (a + .03, q - .03, -D + .02)], (0, 0, 1))
    if blind:
        for i in range(6):
            b.box("matte_d8d0c2", (w - .16, .055, .012), (u, q - .1 - i * .07, -D + .033), r=(.35, 0, 0), bevel=.003)
    if sill:
        b.box(sill, (w + .2, .09, D + .12), (u, p - .045, -D / 2 + .06), bevel=.02)
    if lintel:
        b.box("stone", (w + .26, .17, .09), (u, q + .085, .03), bevel=.02)
        b.box("stone", (.16, .22, .12), (u, q + .09, .04), bevel=.02)

def door(b, u, w, h, mat, handle="gold"):
    z = -D + .03
    b.box(mat, (w, h, .07), (u, h / 2, z), bevel=.01)
    leaves = [u] if w < 1.3 else [u - w / 4, u + w / 4]
    lw = w / len(leaves)
    for x in leaves:
        for y, ph in ((h * .26, h * .34), (h * .68, h * .36)):
            b.box(mat, (lw - .3, ph, .035), (x, y, z + .045), bevel=.016)
            b.box(mat, (lw - .46, ph - .16, .03), (x, y, z + .065), bevel=.012)
        hx = x + lw * .34 if x <= u else x - lw * .34
        b.cyl(handle, .016, .07, (hx, 1.15, z + .08), (PI / 2, 0, 0), seg=14)
        b.sphere(handle, .045, (hx, 1.15, z + .125), seg=16)
    if len(leaves) == 2:
        b.box("frame_dark", (.025, h, .02), (u, h / 2, z + .045), bevel=.004)
    for x in (u - w / 2 - .06, u + w / 2 + .06):
        b.box("stone", (.14, h + .08, .12), (x, h / 2 + .04, .0), bevel=.02)
    b.box("stone", (w + .34, .16, .14), (u, h + .08, .01), bevel=.02)
    b.box("stone", (w + .7, .09, .6), (u, .045, .2), bevel=.02)

def niche(b, h, goods, seed=0):
    """shop window with a lit interior behind real glass"""
    a, p, c, q = h
    rng = np.random.default_rng(seed)
    deep = -1.1
    quad(b, "plaster_d9cbb2", [(a, p, deep), (c, p, deep), (c, q, deep), (a, q, deep)], (0, 0, 1))
    quad(b, "plaster_cdbfa6", [(a, p, deep), (a, p, -D), (a, q, -D), (a, q, deep)], (1, 0, 0))
    quad(b, "plaster_cdbfa6", [(c, p, -D), (c, p, deep), (c, q, deep), (c, q, -D)], (-1, 0, 0))
    quad(b, "wood", [(a, p, -D), (c, p, -D), (c, p, deep), (a, p, deep)], (0, 1, 0))
    quad(b, "plaster_cdbfa6", [(a, q, deep), (c, q, deep), (c, q, -D), (a, q, -D)], (0, -1, 0))
    b.sphere("emit_fff0cc", (.14, .05, .14), ((a + c) / 2, q - .06, -.6), seg=14)
    if goods == "shelves":
        for y in (p + .55, p + 1.15):
            b.box("wood", (c - a - .1, .05, .32), ((a + c) / 2, y, deep + .18), bevel=.01)
        for y in (p + .025, p + .575, p + 1.175):
            x = a + .25
            while x < c - .25:
                col = ["glossy_e53935", "glossy_43a047", "glossy_1e88e5", "glossy_fdd835", "glossy_8e24aa", "matte_f5f5f5"][rng.integers(6)]
                zz = deep + .18 if y > p + .1 else -.55
                if rng.random() < .5:
                    ht = rng.uniform(.18, .34); b.cyl(col, .09, ht, (x, y + ht / 2, zz), seg=16); b.cyl("metal_b0bec5", .05, .04, (x, y + ht + .02, zz), seg=12)
                else:
                    ht = rng.uniform(.16, .4); b.box(col, (.22, ht, .18), (x, y + ht / 2, zz), r=(0, rng.uniform(-.3, .3), 0), bevel=.012)
                x += rng.uniform(.3, .45)
    else:  # dining tables
        for x in np.linspace(a + .65, c - .65, max(1, int((c - a) / 1.4))):
            b.cyl("fabric_f5f0e6", .38, .05, (x, p + .42, -.65), seg=28)
            b.lathe("fabric_f5f0e6", [(.42, p + .2), (.37, p + .43)], (x, 0, -.65), seg=28)
            b.cyl("metal_50555a", .04, .4, (x, p + .2, -.65), seg=10)
            b.cyl("glossy_c62828", .045, .18, (x + .08, p + .54, -.65), seg=14)
            b.sphere("emit_ffc870", (.035, .05, .035), (x - .1, p + .52, -.6), seg=10)
    b.box("frame_dark", (c - a, .07, .08), ((a + c) / 2, p + .035, -D + .02), bevel=.012)
    b.box("frame_dark", (c - a, .07, .08), ((a + c) / 2, q - .035, -D + .02), bevel=.012)
    for x in np.linspace(a + .035, c - .035, 3):
        b.box("frame_dark", (.06, q - p, .07), (x, (p + q) / 2, -D + .02), bevel=.012)
    quad(b, "glass", [(a, p, -D + .02), (c, p, -D + .02), (c, q, -D + .02), (a, q, -D + .02)], (0, 0, 1))

def awning(b, u, width, v, c1, c2="fabric_efeae0", reach=1.0, drop=.45):
    n = max(2, int(round(width / .36))); w = width / n
    for i in range(n):
        a = u - width / 2 + i * w; mat = c1 if i % 2 == 0 else c2
        zs = np.linspace(0, 1, 7)
        P = np.array([[(x, v - drop * t - .06 * math.sin(PI * t) * -1, .02 + reach * t) for x in (a, a + w)] for t in zs])
        b.grid(mat, P, flip=True); b.grid(mat, P - (0, .02, 0))
        xs = np.linspace(a, a + w, 9)
        top = [(x, v - drop, reach + .02) for x in xs]
        bot = [(x, v - drop - .13 - .09 * math.sin(PI * (x - a) / w), reach + .02) for x in xs]
        b.grid(mat, np.array([bot, top])); b.grid(mat, np.array([bot, top]) - (0, 0, .012), flip=True)
    for x in (u - width / 2, u + width / 2):
        b.tube("metal_50555a", [(x, v - .7, .02), (x, v - drop - .02, reach)], .02, seg=8)
        b.tube("metal_50555a", [(x, v, .02), (x, v - drop, reach + .02)], .022, seg=8)
    b.tube("metal_50555a", [(u - width / 2, v - drop, reach + .02), (u + width / 2, v - drop, reach + .02)], .025, seg=8)

def sign(b, text, v, width, board, letters="paint_f7f2e4", height=.55, z=.09, u=0):
    b.box(board, (width, height + .25, .09), (u, v, z - .04), bevel=.025)
    for y in (v - height / 2 - .09, v + height / 2 + .09):
        b.box("gold", (width - .08, .035, .03), (u, y, z + .012), bevel=.01)
    for x in (u - width / 2 + .06, u + width / 2 - .06):
        b.box("gold", (.035, height + .18, .03), (x, v, z + .012), bevel=.01)
    b.text(letters, text, height, (u, v, z + .03), depth=.05, max_width=width - .4)

def balcony(b, u, v, w=2.4, mat="concrete"):
    reach = .85
    b.box(mat, (w, .14, reach), (u, v - .07, reach / 2), bevel=.025)
    for x in (u - w / 2 + .2, u + w / 2 - .2):
        b.box(mat, (.14, .22, reach * .7), (x, v - .24, reach * .35), bevel=.03)
    rail = "frame_dark"
    for x in np.linspace(u - w / 2 + .05, u + w / 2 - .05, int(w / .14)):
        b.cyl(rail, .012, .86, (x, v + .43, reach - .05), seg=6)
    for s in (-1, 1):
        for z in np.linspace(.12, reach - .18, 4):
            b.cyl(rail, .012, .86, (u + s * (w / 2 - .05), v + .43, z), seg=6)
        b.box(rail, (.05, .05, reach - .05), (u + s * (w / 2 - .05), v + .88, (reach - .05) / 2), bevel=.012)
    b.box(rail, (w - .06, .06, .06), (u, v + .88, reach - .05), bevel=.015)

def ac_unit(b, pos, r=(0, 0, 0)):
    with b.at(pos, r):
        b.box("paint_cfd2d4", (1.0, .62, .45), (0, .31, 0), bevel=.05)
        for i in range(8):
            b.box("frame_dark", (.4, .022, .012), (.24, .1 + i * .06, .228), bevel=.003)
        b.torus("metal_50555a", .2, .016, (-.22, .31, .232), r=(PI / 2, 0, 0), seg=28, sides=6)
        for i in range(4):
            b.box("metal_50555a", (.4, .014, .012), (-.22, .31, .232), r=(0, 0, i * PI / 4), bevel=.002)
        for x in (-.4, .4):
            b.box("metal_50555a", (.08, .07, .5), (x, -.03, 0), bevel=.01)

def roof(b, w, d, h, wall_mat, tank=False, seed=0):
    rng = np.random.default_rng(seed)
    quad(b, "concrete_9a9690", [(-w / 2, h, d / 2), (w / 2, h, d / 2), (w / 2, h, -d / 2), (-w / 2, h, -d / 2)], (0, 1, 0))
    for k in range(4):
        ctx, fw = side(b, k, w, d)
        with ctx:
            b.box(wall_mat, (fw, .5, .18), (0, h + .25, -.09), bevel=.015)
            b.box("stone", (fw + .14, .1, .3), (0, h + .54, -.08), bevel=.025)
            b.box("stone", (fw + .2, .1, .16), (0, h - .08, .06), bevel=.025)
            b.box("stone", (fw + .1, .09, .1), (0, h - .19, .03), bevel=.02)
    for i in range(2):
        ac_unit(b, (-w / 4 + i * 1.6 + rng.uniform(-.3, .3), h + .06, -d / 5), (0, rng.uniform(-.2, .2), 0))
    for i in range(3):
        x, z = rng.uniform(.5, w / 2 - 1), rng.uniform(-d / 2 + 1, d / 2 - 1)
        b.cyl("metal_8a9096", .13, .55, (x, h + .27, z), seg=16)
        b.cyl("metal_8a9096", .2, .09, (x, h + .6, z), top=.08, seg=16)
    b.box(wall_mat, (1.5, 1.1, 1.3), (-w / 4, h + .55, d / 5), bevel=.03)
    b.box("concrete", (1.66, .1, 1.46), (-w / 4, h + 1.15, d / 5), bevel=.02)
    b.box("metal_50555a", (.7, .92, .05), (-w / 4, h + .46, d / 5 + .66), bevel=.01)
    b.cyl("metal_50555a", .022, 2.2, (w / 4, h + 1.1, -d / 3), seg=8)
    for y, l in ((1.6, .8), (1.9, .6), (2.15, .4)):
        b.box("metal_50555a", (l, .025, .025), (w / 4, h + y, -d / 3), bevel=.004)
    if tank:
        x, z = w / 4, d / 5
        for dx in (-.6, .6):
            for dz in (-.6, .6):
                b.cyl("metal_50555a", .05, 1.0, (x + dx, h + .5, z + dz), seg=8)
        b.cyl("wood_9a7048", .95, 1.5, (x, h + 1.75, z), seg=32)
        for y in (1.2, 1.75, 2.3):
            b.torus("metal_50555a", .955, .024, (x, h + y, z), seg=40, sides=6)
        b.cyl("metal_8a9096", 1.02, .5, (x, h + 2.75, z), top=.05, seg=32)

def pipes(b, w, d, h):
    for x, z in ((-w / 2 + .25, d / 2 + .09), (w / 2 - .25, -d / 2 - .09)):
        b.cyl("metal_8a9096", .065, h - .3, (x, (h - .3) / 2 + .1, z), seg=12)
        b.box("metal_8a9096", (.3, .25, .2), (x, h - .15, z), bevel=.04)
        for y in np.arange(.6, h - .5, 1.6):
            b.torus("frame_dark", .072, .014, (x, y, z), seg=16, sides=6)

def block(name, h, wall_mat, style, seed, w=10.0, d=10.0):
    """generic multi-storey block, ground floor chosen by `style`"""
    b = Builder(); rng = np.random.default_rng(seed)
    g = 3.3
    nf = max(1, int(round((h - g) / 2.7))); fh = (h - g) / nf
    wh = min(1.55, fh - .75); ww = 1.3
    for k in range(4):
        ctx, fw = side(b, k, w, d)
        with ctx:
            upper = [(u - ww / 2, g + f * fh + .55, u + ww / 2, g + f * fh + .55 + wh) for f in range(nf) for u in (-3.0, 0, 3.0)]
            front = k == 0
            if front and style in ("shop", "restaurant", "cafe"):
                shop = [(-4.5, .45, -1.35, 2.55), (1.35, .45, 4.5, 2.55)]
                ground = shop + [(-.75, 0, .75, 2.5)]
            elif front:
                ground = [(-4.1, .9, -2.5, 2.5), (2.5, .9, 4.1, 2.5), (-.9, 0, .9, 2.6)]
            else:
                ground = [(u - .65, 1.0, u + .65, 2.45) for u in (-3.0, 0, 3.0)]
            ground_mat = "wood" if style == "cafe" else wall_mat
            wall(b, ground_mat, fw, 0, g, ground)
            wall(b, wall_mat, fw, g, h, upper)
            for i, hole in enumerate(upper):
                floor, col = i // 3, i % 3
                has_balcony = front and style == "restaurant" and col == 1 and floor > 0
                if has_balcony:
                    window(b, hole, rng.random() < .45, sill=None)
                    balcony(b, 0, g + floor * fh + .45)
                else:
                    window(b, hole, rng.random() < .32, blind=rng.random() < .3)
            if front and style in ("shop", "restaurant", "cafe"):
                niche(b, shop[0], "shelves" if style == "shop" else "tables", seed + 1)
                niche(b, shop[1], "shelves" if style == "shop" else "tables", seed + 2)
                door(b, 0, 1.4, 2.45, {"shop": "paint_1f5d45", "restaurant": "paint_6d1b1b", "cafe": "wood_6d4428"}[style])
            elif front:
                for hole in ground[:2]:
                    window(b, hole, True)
                    for x in np.linspace(hole[0] + .12, hole[2] - .12, 9):
                        b.cyl("frame_dark", .018, hole[3] - hole[1], (x, (hole[1] + hole[3]) / 2, .02), seg=8)
                    for y in (hole[1] + .25, hole[3] - .25):
                        b.box("frame_dark", (hole[2] - hole[0], .04, .04), ((hole[0] + hole[2]) / 2, y, .02), bevel=.008)
                door(b, 0, 1.7, 2.55, "paint_14245c", "metal_c8ccd0")
            else:
                for hole in ground:
                    window(b, hole, rng.random() < .3)
            b.box("stone", (fw + .1, .2, .12), (0, g + .02, .03), bevel=.03)
            if not (front and style in ("shop", "restaurant", "cafe")):
                for x0, x1 in ((-fw / 2, -1.25), (1.25, fw / 2)) if front else ((-fw / 2, fw / 2),):
                    b.box("stone_b8b0a4", (x1 - x0 + .06, .42, .1), ((x0 + x1) / 2, .21, .02), bevel=.03)
            else:
                for x0, x1 in ((-fw / 2, -1.25), (1.25, fw / 2)):
                    b.box("stone_b8b0a4", (x1 - x0 + .06, .42, .1), ((x0 + x1) / 2, .21, .02), bevel=.03)
            if front:
                if style == "shop":
                    awning(b, -2.95, 3.4, 3.0, "fabric_c62828"); awning(b, 2.95, 3.4, 3.0, "fabric_c62828")
                    sign(b, "MAĞAZA", 3.72, 4.6, "paint_1f5d45")
                elif style == "restaurant":
                    awning(b, 0, 9.4, 3.05, "fabric_8e1b1b", "fabric_f0e2c4", 1.15)
                    sign(b, "RESTORAN", 3.62, 5.2, "paint_3a1410", "paint_ffe3a0", .52, z=.14)
                elif style == "cafe":
                    awning(b, 0, 9.4, 3.0, "fabric_2e7d5b", reach=1.3)
                    sign(b, "KAFE", 3.62, 3.6, "paint_2b1c12", "paint_ffe3a0", .58, z=.14)
                elif style == "police":
                    sign(b, "POLİS", 3.05, 4.0, "paint_14245c", height=.45)
                    for x in (-1.45, 1.45):
                        b.box("frame_dark", (.14, .24, .2), (x, 2.3, .09), bevel=.03)
                        b.sphere("emit_2f6bff", (.14, .2, .14), (x, 2.55, .2), seg=20)
                        b.cyl("frame_dark", .1, .08, (x, 2.77, .2), top=.03, seg=16)
    roof(b, w, d, h, wall_mat, tank=h > 12, seed=seed)
    pipes(b, w, d, h)
    if style == "police":
        b.cyl("metal_c8ccd0", .045, 3.2, (3.4, h + 2.1, 3.6), seg=10)
        b.sphere("gold", .09, (3.4, h + 3.75, 3.6), seg=14)
        cols = ["fabric_00b5e2", "fabric_ef3340", "fabric_509e2f"]
        for i, c in enumerate(cols):
            xs = np.linspace(3.45, 5.0, 16); y1 = h + 3.6 - i * .26
            P = np.array([[(x, y1 - .26, 3.6 + .08 * math.sin((x - 3.4) * 5)) for x in xs], [(x, y1, 3.6 + .08 * math.sin((x - 3.4) * 5)) for x in xs]])
            b.grid(c, P); b.grid(c, P - (0, 0, .012), flip=True)
    b.save(name)

def bank(h=7.0, w=10.0, d=10.0):
    b = Builder(); rng = np.random.default_rng(3)
    for k in range(4):
        ctx, fw = side(b, k, w, d)
        with ctx:
            if k == 0:
                holes = [(-3.0, 1.0, -1.85, 4.3), (1.85, 1.0, 3.0, 4.3), (-.95, .0, .95, 3.2)]
            else:
                holes = [(u - .6, 1.1, u + .6, 4.3) for u in (-3.0, 0, 3.0)]
            wall(b, "stone", fw, 0, h, holes)
            for hole in (holes[:2] if k == 0 else holes):
                window(b, hole, rng.random() < .3)
            for y in np.arange(.55, 4.9, .55):  # rusticated joints
                for a, c in ((-fw / 2, -4.35), (4.35, fw / 2)):
                    b.box("stone_cfc6b6", (c - a + .04, .48, .07), ((a + c) / 2, y - .02, .01), bevel=.03)
            if k == 0:
                door(b, 0, 1.9, 3.15, "wood_5a3820")
    for u in (-4.0, -1.45, 1.45, 4.0):
        with b.at((u, 0, d / 2 + .5)):
            b.box("stone", (.82, .2, .82), (0, .52, 0), bevel=.03)
            b.torus("stone", .31, .07, (0, .68, 0), seg=40)
            b.lathe("stone", [(.33, .7), (.34, 1.9), (.31, 3.6), (.27, 4.55)], seg=80, ripple=(20, .045))
            b.torus("stone", .29, .06, (0, 4.6, 0), seg=40)
            b.lathe("stone", [(.27, 4.62), (.42, 4.82)], seg=40)
            b.box("stone", (.88, .16, .88), (0, 4.9, 0), bevel=.03)
    z = d / 2 + .5
    b.box("stone", (w - .2, .65, 1.25), (0, 5.3, z - .12), bevel=.04)
    b.box("stone", (w + .15, .16, 1.45), (0, 5.71, z - .08), bevel=.04)
    b.text("paint_6b4a12", "BANK", .5, (0, 5.3, z + .52), depth=.07)
    tri = [(-w / 2, 5.78), (w / 2, 5.78), (0, 7.4)]
    for zz, n in ((z + .35, 1), (z - .7, -1)):
        V = [(x, y, zz) for x, y in tri]
        b.poly("stone", V, [(0, 1, 2)] if n > 0 else [(0, 2, 1)])
    for a, c in ((tri[0], tri[2]), (tri[2], tri[1])):
        ang = math.atan2(c[1] - a[1], c[0] - a[0])
        b.box("stone", (math.dist(a, c) + .25, .2, 1.3), ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2 + .08, z - .18), r=(0, 0, ang), bevel=.04)
    b.cyl("gold", .42, .08, (0, 6.45, z + .39), (PI / 2, 0, 0), seg=48)
    b.text("frame_dark", "₼", .55, (0, 6.45, z + .46), depth=.04)
    for i in range(3):
        b.box("stone_b8b0a4", (w - .2 + i * .1, .14, 1.15 + i * .34), (0, .35 - i * .14, d / 2 + .55 + i * .03), bevel=.025)
    roof(b, w, d, h, "stone", seed=5)
    pipes(b, w, d, h)
    b.save("bank")

def office(h=11.0, w=10.0, d=10.0):
    b = Builder(); rng = np.random.default_rng(12)
    g = 3.4; nf = 3; fh = (h - g) / nf; n = 6
    for k in range(4):
        ctx, fw = side(b, k, w, d)
        with ctx:
            pw = (fw - .7) / n
            for f in range(nf):
                y = g + f * fh
                for i in range(n):
                    a = -fw / 2 + .35 + i * pw
                    m = "winlit" if rng.random() < .25 else "windark"
                    quad(b, m, [(a, y + .5, -.08), (a + pw, y + .5, -.08), (a + pw, y + fh, -.08), (a, y + fh, -.08)], (0, 0, 1))
                    b.box("metal_2f4550", (pw - .06, .44, .04), (a + pw / 2, y + .26, -.07), bevel=.008)
                    b.box("metal_b4bcc2", (.035, fh - .55, .05), (a + pw / 2 + 0, y + .5 + (fh - .5) / 2, -.075), bevel=.006) if i % 2 else None
                b.box("metal_b4bcc2", (fw - .7, .09, .14), (0, y + .5, -.04), bevel=.015)
                b.box("metal_b4bcc2", (fw - .7, .09, .14), (0, y + .02, -.04), bevel=.015)
            for i in range(n + 1):
                b.box("metal_b4bcc2", (.09, h - g, .2), (-fw / 2 + .35 + i * pw, g + (h - g) / 2, -.01), bevel=.018)
            for s in (-1, 1):
                b.box("concrete_c9cdd0", (.36, h, .2), (s * (fw / 2 - .18), h / 2, -.1), bevel=.04)
            b.box("concrete_c9cdd0", (fw - .6, .3, .24), (0, g - .1, -.06), bevel=.03)
            a0 = -fw / 2 + .35
            for i in range(n):
                a = a0 + i * pw
                door_bay = k == 0 and i in (2, 3)
                quad(b, "winlit" if door_bay else "windark", [(a, .1, -.14), (a + pw, .1, -.14), (a + pw, g - .25, -.14), (a, g - .25, -.14)], (0, 0, 1))
            for i in range(n + 1):
                b.box("frame_dark", (.07, g - .25, .1), (a0 + i * pw, (g - .25) / 2, -.1), bevel=.012)
            b.box("frame_dark", (fw - .7, .1, .1), (0, .08, -.1), bevel=.012)
            b.box("frame_dark", (fw - .7, .07, .1), (0, 2.45, -.1), bevel=.012)
            if k == 0:
                for x in (-.14, .14):
                    b.tube("metal_c8ccd0", [(x, .8, -.03), (x, 1.7, -.03)], .025, seg=10)
                b.box("metal_b4bcc2", (4.0, .14, 1.3), (0, 2.75, .6), bevel=.03)
                b.box("emit_e8f4ff", (3.6, .03, .1), (0, 2.66, .9), bevel=.008)
                for x in (-1.8, 1.8):
                    b.tube("metal_c8ccd0", [(x, 3.45, 0), (x, 2.82, 1.15)], .025, seg=8)
                b.text("emit_dff1ff", "OFİS", .5, (0, 3.08, 1.2), depth=.08)
    roof(b, w, d, h, "concrete_c9cdd0", seed=9)
    b.save("office")

def house(name, color):
    b = Builder(); rng = np.random.default_rng(len(name) + int(color, 16) % 97)
    w = d = 8.0; h = 5.0; mat = "plaster_" + color
    for k in range(4):
        ctx, fw = side(b, k, w, d)
        with ctx:
            upper = [(u - .55, 3.0, u + .55, 4.35) for u in (-2.2, 2.2)]
            lower = [(u - .65, 1.0, u + .65, 2.4) for u in (-2.4, 2.4)]
            holes = upper + lower + ([(-.6, 0, .6, 2.35)] if k < 2 else [(-.5, 3.0, .5, 4.35)])
            wall(b, mat, fw, 0, h, holes)
            for hole in upper + lower + ([] if k < 2 else [holes[-1]]):
                window(b, hole, rng.random() < .35, lintel=False, sill="stone")
                a, p, c, q = hole
                b.box("frame", (c - a + .16, .09, .05), ((a + c) / 2, q + .045, .02), bevel=.012)
                if k < 2 or hole[2] - hole[0] > 1.05:
                    sw = (c - a) / 2 - .02
                    for s, x in ((-1, a - sw / 2 - .03), (1, c + sw / 2 + .03)):
                        b.box("paint_2f5d50", (sw, q - p, .045), (x, (p + q) / 2, .03), bevel=.01)
                        for y in np.arange(p + .12, q - .08, .11):
                            b.box("paint_3c7263", (sw - .12, .065, .022), (x, y, .058), r=(.45, 0, 0), bevel=.005)
                if k == 0 and p < 2:
                    b.box("wood_8a5a34", (c - a + .1, .2, .24), ((a + c) / 2, p - .2, .13), bevel=.03)
                    for x in np.linspace(a + .1, c - .1, 9):
                        b.sphere("calyx", (.09, .07, .09), (x, p - .07, .15), seg=8)
                        b.sphere(["petal_ff5c8d", "petal_ffd54f", "petal_f5f5f5"][int(rng.integers(3))], .04, (x + .02, p - .0, .17), seg=8)
            if k < 2:
                door(b, 0, 1.15, 2.3, "wood_6d4428")
                b.box("tile_8c3324", (2.0, .09, 1.0), (0, 2.68, .46), r=(.28, 0, 0), bevel=.02)
                for x in (-.85, .85):
                    b.tube("wood_6d4428", [(x, 2.2, .0), (x, 2.58, .72)], .045, seg=8)
                b.box("frame_dark", (.16, .3, .12), (.95, 1.9, .06), bevel=.02)
                b.box("lampglass", (.11, .2, .08), (.95, 1.9, .12), bevel=.02)
            b.box("stone_a89f92", (fw + .1, .35, .1), (-0, .17, -.0), bevel=.03) if k >= 2 else [b.box("stone_a89f92", (fw / 2 - .95, .35, .1), (s * (fw / 4 + .5), .17, 0), bevel=.03) for s in (-1, 1)]
            for s in (-1, 1):
                b.box("frame", (.14, h, .06), (s * (fw / 2 - .07), h / 2, .02), bevel=.015)
    rh, half, zlen = 3.0, 4.5, 9.0
    for z, s in ((d / 2, 1), (-d / 2, -1)):
        top = h + rh * (1 - 0 / half)
        V = [(-half, h, z), (half, h, z), (0, top, z)]
        b.poly(mat, V, [(0, 1, 2)] if s > 0 else [(0, 2, 1)])
        b.torus("frame", .42, .06, (0, h + 1.15, z + s * .02), r=(PI / 2, 0, 0), seg=40)
        b.cyl("windark", .4, .02, (0, h + 1.15, z + s * .012), (PI / 2, 0, 0), seg=40)
        b.box("frame", (.04, .8, .03), (0, h + 1.15, z + s * .035), bevel=.005)
        b.box("frame", (.8, .04, .03), (0, h + 1.15, z + s * .035), bevel=.005)
    slope = math.hypot(half, rh); ang = math.atan2(rh, half)
    rows, per = 15, 32
    for s in (-1, 1):
        # local frame: x runs down the slope from the ridge, y is the slope normal
        with b.at((0, h + rh, 0), (0, 0, 0) if s > 0 else (0, PI, 0)):
            with b.at((0, 0, 0), (0, 0, -ang)):
                b.box("wood_5a3b26", (slope, .08, zlen), (slope / 2, -.07, 0), bevel=.01)
                for i in range(rows):
                    x = (i + .5) * slope / rows
                    for j in range(per):
                        z = -zlen / 2 + (j + .5) * zlen / per
                        col = ["tile_a9432f", "tile_983726", "tile_b85038"][int(rng.integers(3))]
                        th = np.linspace(-1.35, 1.35, 6)
                        P = np.array([[(x + t * slope / rows * .62, .02 + .03 * (t + .5) + .075 * math.cos(a), z + .135 * math.sin(a)) for a in th] for t in (-.5, .5)])
                        b.grid(col, P, flip=True)
                        lip = P[1]; b.grid(col, np.array([lip - (0, .035, 0), lip]), flip=True)
                for z in (-zlen / 2, zlen / 2):
                    b.box("frame", (slope + .1, .16, .08), (slope / 2, -.02, z), bevel=.015)
        b.tube("metal_8a9096", [(s * (half + .03), h - .02, -zlen / 2), (s * (half + .03), h - .02, zlen / 2)], .08, seg=10)
        b.cyl("metal_8a9096", .045, h - .2, (s * (w / 2 + .07), (h - .2) / 2, -d / 2 + .25), seg=10)
    b.tube("tile_8c3324", [(0, h + rh + .1, -zlen / 2), (0, h + rh + .1, zlen / 2)], .14, seg=14)
    b.box("brick", (.75, 2.0, .75), (2.1, h + 1.9, -2.0), bevel=.02)
    b.box("stone", (.95, .12, .95), (2.1, h + 2.95, -2.0), bevel=.03)
    for x in (1.93, 2.27):
        b.cyl("tile_b85038", .12, .35, (x, h + 3.15, -2.0), top=.09, seg=16)
    b.save(name)

def garage():
    b = Builder()
    for k in range(4):
        ctx, fw = side(b, k, 4.0, 4.0)
        with ctx:
            holes = [(-1.45, 0, 1.45, 2.4)] if k == 0 else []
            wall(b, "plaster_b9c3c9", fw, -.5, 3.0, holes, depth=.16) if holes == [] else wall(b, "plaster_b9c3c9", fw, 0, 3.0, holes, depth=.16)
            if k == 0:
                for i in range(12):
                    b.box("paint_dfe3e6", (2.88, .19, .05), (0, .1 + i * .2, -.11), bevel=.018)
                b.box("frame_dark", (.4, .05, .06), (0, .55, -.06), bevel=.01)
                b.box("stone", (3.2, .16, .12), (0, 2.5, .02), bevel=.02)
            b.box("metal_50555a", (fw + .2, .16, .14), (0, 3.0, .03), bevel=.02)
    quad(b, "concrete_8d8a85", [(-2, 3.02, 2), (2, 3.02, 2), (2, 3.02, -2), (-2, 3.02, -2)], (0, 1, 0))
    b.save("garage")

def corrugated(b, mat, width, v0, v1):
    u = np.linspace(-width / 2, width / 2, int(width / .4) * 8 + 1)
    z = .05 * np.sin(u * 2 * PI / .4) - .05
    P = np.array([[(x, v, zz) for x, zz in zip(u, z)] for v in (v0, v1)])
    b.grid(mat, P)

def factory():
    b = Builder(); rng = np.random.default_rng(21)
    w, d, h = 20.0, 14.0, 12.0
    for k in range(4):
        ctx, fw = side(b, k, w, d)
        with ctx:
            wall(b, "brick_c8b4a8", fw, 0, 2.6, [], reveal=False)
            corrugated(b, "metal_8c979c" if k < 2 else "metal_7d898f", fw, 2.6, h - .2)
            b.box("metal_50555a", (fw + .1, .2, .14), (0, 2.65, .0), bevel=.02)
            b.box("metal_50555a", (fw + .2, .35, .2), (0, h - .1, -.02), bevel=.03)
            for s in (-1, 1):
                b.box("metal_50555a", (.3, h, .24), (s * (fw / 2 - .15), h / 2, -.02), bevel=.03)
            for u in np.arange(-fw / 2 + 2.0, fw / 2 - 1.5, 2.6):
                b.box("frame_dark", (1.9, 1.5, .1), (u, 8.6, .02), bevel=.02)
                quad(b, "winlit" if rng.random() < .3 else "windark", [(u - .88, 7.92, .08), (u + .88, 7.92, .08), (u + .88, 9.28, .08), (u - .88, 9.28, .08)], (0, 0, 1))
                for x in (-.3, .3):
                    b.box("frame_dark", (.05, 1.36, .03), (u + x, 8.6, .095), bevel=.006)
                b.box("frame_dark", (1.76, .05, .03), (u, 8.6, .095), bevel=.006)
                b.box("stone", (2.1, .1, .24), (u, 7.8, .08), bevel=.02)
            if k == 0:
                for i in range(22):
                    b.box("paint_e0a72c", (5.0, .2, .08), (-3.5, .1 + i * .21, .09), bevel=.025)
                b.box("metal_50555a", (5.5, .45, .3), (-3.5, 4.85, .1), bevel=.05)
                for s in (-1, 1):
                    b.box("metal_50555a", (.2, 4.7, .2), (-3.5 + s * 2.6, 2.35, .12), bevel=.02)
                    for i in range(12):
                        b.box("paint_ffcc00" if i % 2 else "frame_dark", (.22, .39, .03), (-3.5 + s * 2.6, .2 + i * .39, .23), bevel=.004)
                door(b, 6.0, 1.2, 2.4, "paint_37474f", "metal_c8ccd0")
                sign(b, "SEX № 1", 5.9, 5.0, "paint_263238", "paint_ffcc00", .75, .2, 3.6)
    for i in range(4):
        x0 = -w / 2 + i * w / 4; x1 = x0 + w / 4
        a, c = (x0, h), (x1, h + 2.0)
        V = [(x0, h, -d / 2), (x0, h, d / 2), (x1, h + 2, d / 2), (x1, h + 2, -d / 2)]
        quad(b, "metal_6f7a80", [V[0], V[1], V[2], V[3]], unit(np.array((-2.0, w / 4, 0))))
        quad(b, "windark", [(x1, h, -d / 2), (x1, h + 2, -d / 2), (x1, h + 2, d / 2), (x1, h, d / 2)], (1, 0, 0))
        for z in np.linspace(-d / 2, d / 2, 8):
            b.box("metal_50555a", (.1, 2.0, .08), (x1 + .02, h + 1, z), bevel=.015)
        for z, s in ((d / 2, 1), (-d / 2, -1)):
            b.poly("metal_8c979c", [(x0, h, z), (x1, h, z), (x1, h + 2, z)], [(0, 1, 2)] if s > 0 else [(0, 2, 1)])
    cx, cz = 7.0, -3.5
    for i in range(10):
        b.lathe("paint_c0392b" if i % 2 else "paint_ece7dc", [(1.0 - i * .03, h + i * 1.1), (1.0 - (i + 1) * .03, h + (i + 1) * 1.1)], (cx, 0, cz), seg=40)
    b.torus("metal_50555a", .72, .09, (cx, h + 11.0, cz), seg=40)
    for y in (1.2, 1.9):
        b.tube("metal_b4bcc2", [(-9.5, y + 3.0, d / 2 + .3), (-7.4, y + 3.0, d / 2 + .3), (-7.4, y + 7.5, d / 2 + .3), (-9.5, y + 7.9, d / 2 + .3)], .16, seg=14, smooth=False)
    for x in (8.6, 9.3):
        b.cyl("metal_b4bcc2", .2, h - 1, (x, (h - 1) / 2, d / 2 + .28), seg=18)
        for y in np.arange(1.2, h - 1.5, 2.2):
            b.torus("metal_50555a", .21, .03, (x, y, d / 2 + .28), seg=20, sides=6)
    b.save("factory")

block("shop", 9.0, "brick", "shop", 31)
block("restaurant", 14.0, "plaster_e6b87d", "restaurant", 32)
bank()
block("police", 6.0, "brick_b9c2dc", "police", 33)
office()
block("cafe", 5.0, "plaster_c9a27c", "cafe", 34)
house("house", "d8977a")
garage()
factory()
