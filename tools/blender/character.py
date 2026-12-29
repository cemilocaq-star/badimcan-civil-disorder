# Eggplant hero and NPC outfits: python3 tools/blender/character.py
from geo import *
PI = math.pi

PROFILE = spline([(0, .40), (.34, .43), (.61, .54), (.79, .73), (.85, .93), (.83, 1.13), (.73, 1.35), (.60, 1.56), (.52, 1.75), (.43, 1.95), (.27, 2.08), (0, 2.13)], 97)
PROFILE[0, 0] = PROFILE[-1, 0] = 0
DEPTH = .93

def R(y):
    return np.interp(y, PROFILE[:, 1], PROFILE[:, 0])

def bend(y):
    return .05 * np.clip((np.asarray(y, float) - .4) / 1.73, 0, 1) ** 2

def zf(x, y):
    """front surface of the body at (x, y)"""
    return DEPTH * math.sqrt(max(R(y) ** 2 - (x - bend(y)) ** 2, 0))

def body(b):
    b.node("Body")
    th = np.linspace(0, 2 * PI, 129)
    r, y = PROFILE[:, 0:1], PROFILE[:, 1]
    P = np.stack([bend(y)[:, None] + r * np.sin(th), np.repeat(y[:, None], len(th), 1), DEPTH * r * np.cos(th)], -1)
    arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(PROFILE, axis=0), axis=1))]
    UV = np.stack(np.meshgrid(th / (2 * PI) * 3, -arc * .65), -1)
    b.grid("skin", P, UV, wrap=True)

def calyx(b):
    b.node("Calyx")
    th = np.linspace(0, 2 * PI, 193)
    t = np.linspace(0, 1, 22)[:, None]
    deg = np.degrees(th)
    lobe = (np.floor(deg / 60) % 6).astype(int)
    delta = deg - (lobe * 60 + 30)
    length = np.array([.13, .37, .47, .43, .35, .13])[lobe]
    s = np.clip(1 - np.abs(delta) / 30, 0, 1) ** 1.35
    y_end = 1.945 - length * s
    Y = 2.137 + (y_end[None, :] - 2.137) * t
    rib = .013 * np.exp(-(delta / 3.5) ** 2)
    off = np.minimum(t * 7, 1) * (.026 + rib * (1 - .5 * t) + .085 * s * t ** 4)
    rad = R(Y) + off
    def shell(r_):
        return np.stack([bend(Y) + r_ * np.sin(th), Y, DEPTH * r_ * np.cos(th)], -1)
    outer = shell(rad); inner = shell(np.maximum(rad - .016, 0))
    b.grid("calyx", outer, wrap=True, flip=True)
    b.grid("calyx_in", inner, wrap=True)
    b.grid("calyx", np.array([outer[-1], inner[-1]]), wrap=True, flip=True)
    rng = np.random.default_rng(5)
    for k in range(26):  # prickles
        a = math.radians(30 + 60 * rng.integers(0, 6) + rng.uniform(-9, 9)); u = rng.uniform(.3, .8)
        col = int(round(a / (2 * PI) * 192)) % 192; row = int(u * 21)
        p = outer[row, col]; n = unit(p - np.array((bend(p[1]), p[1] - .25, 0)))
        b.tube("calyx", [p - n * .005, p + n * .035], [.01, .001], seg=6, cap=False)
    top = float(bend(2.12))
    pts = [(top, 2.08, 0), (top + .005, 2.24, 0), (top + .07, 2.38, .008), (top + .17, 2.465, .02)]
    b.tube("stem", pts, [.155, .1, .08, .078], seg=40, samples=32, ridges=(8, .075), cap=False)
    end = np.array(pts[-1]); d = unit(end - np.array(pts[-2]))
    b.sphere("stem_cut", (.079, .016, .079), end, r=(0, 0, -math.atan2(d[0], d[1])), seg=32)

def cap_on_eye(b, mat, angle, k, E, S):
    a = np.radians(np.linspace(angle, 0, 8))
    with b.at(E, s=S):
        b.lathe(mat, list(zip(np.sin(a) * k, np.cos(a) * k)), r=(PI / 2, 0, 0), seg=48, sharp=80)

def face(b):
    S = (.15, .155, .13)
    for side, name in ((-1, "L"), (1, "R")):
        x = side * .215 + float(bend(1.56))
        E = np.array((x, 1.565, zf(x, 1.565) - .055))
        b.node("Face")
        b.sphere("eye_white", S, E, seg=48, rings=32)
        look = E + np.array((-side * .006, -.004, 0))
        cap_on_eye(b, "iris_rim", 36, 1.005, look, S)
        cap_on_eye(b, "iris", 32, 1.012, look, S)
        cap_on_eye(b, "pupil", 17, 1.02, look, S)
        b.sphere("eye_glint", (.022, .022, .008), E + (-.035, .045, .131), seg=12)
        b.sphere("eye_glint", (.01, .01, .006), E + (.03, -.03, .133), seg=10)
        with b.at(E, s=S):
            b.lathe("lid", [(1.06 * math.cos(a), 1.06 * math.sin(a)) for a in np.radians(np.linspace(-78, -40, 6))], seg=48, sharp=80)
        b.node("Lid" + name, E)
        with b.at(E, r=(-.82, 0, 0), s=S):
            a = np.radians(np.linspace(0, 90, 12))
            b.lathe("lid", list(zip(1.09 * np.cos(a), 1.09 * np.sin(a))), seg=48, sharp=80)
            ring = [(1.09 * math.sin(t), 0, 1.09 * math.cos(t)) for t in np.linspace(-1.7, 1.7, 17)]
            b.tube("lid_edge", ring, .065, seg=8)
        O = np.array((side * .22 + float(bend(1.76)), 1.768, .555))
        b.node("Brow" + name, O)
        xs = np.linspace(-.115, .115, 7)
        b.tube("brow", [O + (v, .022 * (1 - (v / .115) ** 2) - side * v * .06, -1.3 * v * v) for v in xs],
               [.012, .03, .032, .02, .008], seg=10, flat=.6, up=(0, 0, 1))
    b.node("Face")
    bx = float(bend(1.4))
    b.sphere("skin", (.062, .052, .06), (bx, 1.395, zf(bx, 1.395) - .012), seg=24)
    m = float(bend(1.21))
    b.node("Smile")
    xs = np.linspace(-.19, .19, 9)
    line = [(m + v, 1.215 + .08 * (v / .19) ** 2, zf(m + v, 1.215 + .08 * (v / .19) ** 2) + .004) for v in xs]
    b.tube("mouth", line, [.004, .02, .027, .02, .004], seg=10)
    low = [(m + v, 1.183 + .068 * (v / .15) ** 2, zf(m + v, 1.183 + .068 * (v / .15) ** 2) + .002) for v in np.linspace(-.13, .13, 7)]
    b.tube("lip", low, [.003, .015, .018, .015, .003], seg=8)
    C = np.array((m, 1.185, zf(m, 1.185)))
    b.node("MouthOpen", C)
    b.sphere("mouth", (.125, .14, .045), C, seg=32)
    b.sphere("tongue", (.08, .042, .028), C + (0, -.072, .028), seg=20)
    for sx in (-.034, .034):
        b.box("teeth", (.06, .055, .022), C + (sx, .093, .036), bevel=.008, seg=2)
    with b.at(C + (0, 0, .012), s=(.128, .143, .128)):
        b.torus("lip", 1.0, .13, r=(PI / 2, 0, 0), seg=48)

def glove(b, sg, W):
    b.cyl("glove", .086, .1, W, seg=28)
    b.torus("glove", .086, .018, W + (0, .045, 0), seg=28, sides=8)
    b.sphere("glove", (.09, .108, .066), W + (0, -.11, 0), seg=28)
    for k in range(4):
        dx = (k - 1.5) * .043
        a = W + (dx, -.165, 0); c = a + (dx * .25, -.07 - .012 * (k in (1, 2)), .012); d = c + (dx * .15, -.05, .03)
        b.tube("glove", [a, c, d], [.028, .026, .024], seg=12, cap=False)
        b.sphere("glove", .024, d, seg=12)
    a = W + (-sg * .06, -.075, .025); c = W + (-sg * .11, -.13, .055); d = W + (-sg * .115, -.18, .08)
    b.tube("glove", [a, c, d], [.038, .03, .027], seg=12, cap=False)
    b.sphere("glove", .027, d, seg=12)
    for k in (-1, 0, 1):
        b.tube("glove_seam", [W + (k * .03, -.05, .058), W + (k * .037, -.09, .068), W + (k * .042, -.14, .064)], .0045, seg=6)

SHOE_Z = [-.19, -.15, -.03, .06, .18, .30, .37, .405]
def shoe_w(z): return np.interp(z, SHOE_Z, [.06, .122, .142, .15, .152, .14, .105, .035])
def shoe_h(z): return np.interp(z, SHOE_Z, [.09, .19, .2, .215, .148, .108, .082, .02])

def loft(b, mat, x, zs, k=1.0):
    ph = np.linspace(0, PI, 33)
    c, s = np.cos(ph), np.sin(ph)
    P = [np.stack([x + k * shoe_w(z) * np.sign(c) * np.abs(c) ** .75, .088 + k * shoe_h(z) * np.abs(s) ** .8, np.full(len(ph), z)], -1) for z in zs]
    b.grid(mat, np.array(P))

def sneaker(b, sg, x):
    outline = []
    for a in np.linspace(0, 2 * PI, 48, endpoint=False):
        z = .108 + .312 * math.sin(a)
        w = .168 - .022 * max(0, -math.sin(a)) + .004 * max(0, math.sin(a))
        outline.append((x + w * np.sign(math.cos(a)) * abs(math.cos(a)) ** .7, z))
    b.prism("shoe_out", outline, 0, .032, .01)
    b.prism("shoe_sole", [(x + (px - x) * .97, .108 + (pz - .108) * .985) for px, pz in outline], .03, .096, .02)
    b.tube("shoe_trim", [(x + (px - x) * .985, .064, .108 + (pz - .108) * .99) for px, pz in outline + outline[:1]], .006, seg=6, smooth=False)
    loft(b, "shoe_upper", x, np.linspace(-.19, .405, 40))
    loft(b, "shoe_sole", x, np.linspace(.27, .406, 14), 1.035)
    b.torus("shoe_trim", .1, .028, (x, .268, -.035), seg=32, s=(1, 1, 1.12))
    for k in range(4):
        z = .045 + k * .048
        for d in (1, -1):
            b.tube("lace", [(x - d * .075, .088 + shoe_h(z) * .9, z), (x, .1 + shoe_h(z + .02), z + .022), (x + d * .075, .088 + shoe_h(z + .045) * .9, z + .045)], .0095, seg=8)
    for d in (-1, 1):
        b.torus("lace", .038, .009, (x + d * .04, .325, .02), r=(.5, d * .5, d * .25), seg=20, sides=8, s=(1.25, 1, .8))
        b.tube("lace", [(x, .318, .03), (x + d * .075, .29, .085), (x + d * .11, .235, .11)], .0085, seg=8)
        zs = np.linspace(-.11, .25, 9)
        b.tube("shoe_trim", [(x + d * (shoe_w(z) * .985 + .004), .13 + .06 * math.sin((z + .11) / .36 * PI) - .02 * (z > .1), z) for z in zs], [.005, .017, .014, .004], seg=8, flat=.45, up=(0, 1, 0))

def limbs(b):
    for sg, name in ((-1, "L"), (1, "R")):
        S = np.array((sg * .73, 1.17, 0))
        b.node("Arm" + name, S)
        pts = [S + (-.07 * sg, .03, 0), S + (.13 * sg, -.12, 0), S + (.205 * sg, -.33, .015), S + (.22 * sg, -.52, .058)]
        b.tube("limb", pts, [.105, .093, .072, .064], seg=24, samples=24)
        glove(b, sg, S + (.222 * sg, -.555, .064))
        H = np.array((sg * .3, .57, 0))
        b.node("Leg" + name, H)
        b.tube("limb", [H + (0, .05, 0), H + (sg * .012, -.17, .01), H + (sg * .018, -.36, 0)], [.13, .1, .082], seg=24, samples=20)
        x = sg * .32
        b.cyl("sock", .096, .15, (x, .29, -.01), seg=28)
        for y in (.335, .308):
            b.torus("shoe_trim", .096, .006, (x, y, -.01), seg=28, sides=6)
        sneaker(b, sg, x)

def eggplant():
    b = Builder()
    body(b); calyx(b); face(b); limbs(b)
    b.bake_ao(rays=18, dist=.4, strength=.7, ground=0)
    b.save("eggplant")

# ---------------- NPC outfits (index = NPC type) ----------------
def visor(b, mat, y, r0, reach, width, tilt):
    a = np.linspace(-width, width, 33)
    rows = []
    for k in np.linspace(0, 1, 6):
        rr = r0 + reach * k * np.cos(a / width * PI / 2) ** .6
        rows.append(np.stack([float(bend(y)) + rr * np.sin(a), y - tilt * k * np.cos(a), DEPTH * rr * np.cos(a)], -1))
    top = np.array(rows); b.grid(mat, top + (0, .012, 0)); b.grid(mat, top - (0, .012, 0), flip=True)
    b.tube(mat, list(top[-1]), .016, seg=8, smooth=False)

def glasses(b, square):
    for s in (-1, 1):
        x = s * .215 + float(bend(1.56)); z = zf(x, 1.565) + .115
        if square:
            for dy in (-.105, .105):
                b.box("frame_dark", (.33, .024, .024), (x, 1.565 + dy, z), bevel=.008)
            for dx in (-.158, .158):
                b.box("frame_dark", (.024, .23, .024), (x + dx, 1.565, z), bevel=.008)
        else:
            b.torus("gold", .158, .012, (x, 1.565, z), r=(PI / 2, 0, 0), seg=48, sides=8)
        b.sphere("glass_clear", (.15, .11 if square else .15, .012), (x, 1.565, z - .005), seg=32)
        b.tube("frame_dark" if square else "gold", [(x + s * .16, 1.6, z), (s * .56, 1.64, z - .14), (s * .62, 1.64, .05), (s * .6, 1.55, -.14)], .012, seg=8)
    m = float(bend(1.6)); z = zf(.215, 1.565) + .115
    b.tube("frame_dark" if square else "gold", [(m - .06, 1.59, z), (m, 1.62, z + .012), (m + .06, 1.59, z)], .012, seg=8)

def hats():
    cx = float(bend(2.05))
    # 0 vendor: flat cap
    b = Builder()
    b.lathe("hat", [(0, 1.985), (.45, 1.99), (.53, 2.05), (.575, 2.17), (.52, 2.33), (.34, 2.47), (.12, 2.53), (0, 2.535)], (cx, 0, -.01), seg=64, sharp=60, ripple=(8, .006))
    b.torus("hat_dark", .47, .026, (cx, 2.015, -.01), seg=64, s=(1, 1, DEPTH))
    visor(b, "hat_dark", 2.015, .47, .3, 1.0, .09)
    b.sphere("hat_dark", (.06, .035, .06), (cx, 2.54, -.01), seg=20)
    b.save("hat_0")
    # 1 athlete: sweatband
    b = Builder()
    x = float(bend(1.9))
    for y, mat, tube in ((1.9, "hat", .052), (1.955, "lace", .012), (1.845, "lace", .012)):
        rad = float(R(y)) + .045
        b.torus(mat, rad, tube, (x, y, 0), seg=80, s=(1, 1.25 if mat == "hat" else 1, DEPTH))
    b.save("hat_1")
    # 2 granny: headscarf and round glasses
    b = Builder()
    th = np.linspace(0, 2 * PI, 145)
    deg = np.degrees(th); deg = np.where(deg > 180, 360 - deg, deg)
    end = np.interp(deg, [0, 35, 62, 92, 130, 180], [1.88, 1.86, 1.55, 1.2, 1.24, 1.12])
    t = np.linspace(0, 1, 32)[:, None]
    Y = 2.565 + (end[None, :] - 2.565) * t
    rad = np.interp(Y, [1.1, 1.2, 1.35, 1.55, 1.75, 1.95, 2.15, 2.35, 2.48, 2.565], [.87, .89, .8, .69, .61, .57, .54, .43, .27, 0])
    rad = rad + .016 * np.sin(th * 11) * t ** 2 + .008 * np.sin(Y * 23) * t
    P = np.stack([bend(Y) + rad * np.sin(th), Y, DEPTH * rad * np.cos(th)], -1)
    b.grid("hat", P, wrap=True, flip=True)
    b.grid("hat_dark", P * (.985, 1, .985), wrap=True)
    b.tube("gold", list(P[-1]), .018, seg=8, smooth=False, cap=False)
    b.tube("gold", list(P[-4]), .008, seg=6, smooth=False, cap=False)
    glasses(b, False)
    b.save("hat_2")
    # 3 police: peaked cap
    b = Builder()
    b.lathe("hat", [(0, 2.0), (.44, 2.0), (.455, 2.14), (.5, 2.2), (.62, 2.38), (.6, 2.43), (.35, 2.49), (0, 2.51)], (cx, 0, 0), seg=64, sharp=35, s=(1, 1, DEPTH))
    b.torus("gloss_black", .458, .022, (cx, 2.085, 0), seg=64, s=(1, 1.9, DEPTH))
    visor(b, "gloss_black", 2.02, .45, .27, 1.05, .1)
    b.tube("gold", [(cx + .49 * math.sin(a), 2.06, DEPTH * .49 * math.cos(a)) for a in np.linspace(-.95, .95, 17)], .016, seg=8, smooth=False)
    for s in (-.95, .95):
        b.sphere("gold", .028, (cx + .49 * math.sin(s), 2.06, DEPTH * .49 * math.cos(s)), seg=12)
    b.sphere("gold", (.085, .105, .025), (cx, 2.23, .485), r=(.5, 0, 0), seg=28)
    b.sphere("hat_dark", (.042, .055, .016), (cx, 2.228, .508), r=(.5, 0, 0), seg=20)
    b.save("hat_3")
    # 4 office: glasses, collar, tie
    b = Builder()
    glasses(b, True)
    ys = np.linspace(1.06, .6, 24)
    w = np.interp(ys, [.6, .67, 1.0, 1.06], [.004, .098, .042, .05])
    rows = [np.array([(float(bend(y)) + k * ww, y, zf(float(bend(y)) + k * ww, y) + .03 - .012 * abs(k)) for k in np.linspace(-1, 1, 9)]) for y, ww in zip(ys, w)]
    b.grid("hat", np.array(rows), flip=True)
    m = float(bend(1.08))
    b.sphere("hat", (.06, .046, .04), (m, 1.065, zf(m, 1.065) + .022), seg=20)
    for s in (-1, 1):
        V = [(m + s * .02, 1.11, zf(m, 1.11) + .024), (m + s * .2, 1.1, zf(m + s * .2, 1.1) + .02), (m + s * .09, .99, zf(m + s * .09, .99) + .034)]
        b.poly("shirt", V, [(0, 1, 2), (0, 2, 1)])
    b.tube("shirt", [(float(bend(1.11)) + (R(1.11) + .006) * math.sin(a), 1.112, DEPTH * (R(1.11) + .006) * math.cos(a)) for a in np.linspace(0, 2 * PI, 65)], .024, seg=8, smooth=False, cap=False)
    b.save("hat_4")
    # 5 dancer: headphones
    b = Builder()
    band = [(.7 * math.sin(a), 1.55 + 1.08 * math.cos(a), -.02) for a in np.linspace(-PI / 2, PI / 2, 25)]
    b.tube("gloss_black", band, .042, seg=14, flat=1.8, smooth=False)
    b.tube("hat", [(p[0] * 1.02, p[1] + .045, p[2]) for p in band[5:20]], .022, seg=10, flat=2.2, smooth=False)
    for s in (-1, 1):
        r = (0, 0, PI / 2)
        b.cyl("hat", .21, .13, (s * .75, 1.52, -.02), r, seg=48, bevel=.04)
        b.torus("cushion", .15, .065, (s * .665, 1.52, -.02), r, seg=48)
        b.torus("neon", .12, .012, (s * .822, 1.52, -.02), r, seg=40, sides=8)
        b.cyl("metal", .075, .03, (s * .822, 1.52, -.02), r, seg=32)
    b.save("hat_5")
    # 6 farmer: straw hat
    b = Builder()
    b.lathe("straw", [(0, 1.99), (.43, 2.0), (.7, 1.975), (.96, 1.985), (1.02, 2.02), (.98, 2.05), (.72, 2.035), (.5, 2.06), (.475, 2.11), (.43, 2.36), (.36, 2.5), (.18, 2.56), (0, 2.565)], (cx, 0, 0), seg=96, sharp=60, ripple=(24, .004))
    for k in range(9):
        rad = .53 + k * .056
        b.torus("straw_dark", rad, .006, (cx, 2.053 - .02 * math.sin((rad - .5) / .5 * PI) , 0), seg=96, sides=6)
    b.lathe("hat_dark", [(.487, 2.09), (.462, 2.2)], (cx, 0, 0), seg=64)
    b.save("hat_6")

eggplant()
hats()
