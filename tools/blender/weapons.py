# Weapons: python3 tools/blender/weapons.py  (barrel along +Z; "wpaint_*" surfaces take weapon skins)
from geo import *
PI = math.pi
GM, POLY, STEEL, DARK = "gunmetal", "polymer", "steel", "frame_dark"

def grip(b, mat, pos, angle=.26, w=.13, h=.44, d=.22):
    with b.at(pos, (angle, 0, 0)):
        b.box(mat, (w, h, d), bevel=.05, seg=3)
        for i in range(6):
            for s in (-1, 1):
                b.box(DARK, (.008, .02, d * .62), (s * (w / 2 + .001), -h * .3 + i * .045, 0), bevel=.003)
        b.box(STEEL, (w + .012, .045, d + .02), (0, -h / 2 - .01, 0), bevel=.014)
        for s in (-1, 1):
            b.cyl(STEEL, .016, .008, (s * (w / 2 + .004), h * .08, 0), (0, 0, PI / 2), seg=12)

def guard(b, y, z0, z1, drop=.12):
    b.tube(GM, [(0, y, z0), (0, y - drop, z0 + .02), (0, y - drop, z1 - .04), (0, y - drop * .5, z1), (0, y, z1 + .01)], .014, seg=10, samples=28)
    b.tube(STEEL, [(0, y, z0 + .09), (0, y - .05, z0 + .075), (0, y - .09, z0 + .095)], [.018, .015, .01], seg=10, flat=.6)

def muzzle(b, y, z, r, mat=GM):
    b.torus(mat, r * .78, r * .24, (0, y, z), (PI / 2, 0, 0), seg=32)
    b.cyl("rubber", r * .6, .02, (0, y, z - .006), (PI / 2, 0, 0), seg=24)

def screws(b, x, pts):
    for y, z in pts:
        for s in (-1, 1):
            b.cyl(STEEL, .018, .01, (s * x, y, z), (0, 0, PI / 2), seg=12)
            b.box(DARK, (.004, .004, .024), (s * (x + .006), y, z), r=(.7, 0, 0), bevel=.001)

def pistol(b):
    b.box("wpaint_46555e", (.15, .15, .86), (0, .155, .22), bevel=.035, seg=3)
    b.box("wpaint_46555e", (.09, .035, .8), (0, .238, .22), bevel=.014)
    for s in (-1, 1):
        for i in range(7):
            b.box(DARK, (.006, .11, .014), (s * .076, .155, -.14 + i * .028), r=(.25, 0, 0), bevel=.002)
    b.box(DARK, (.012, .075, .2), (.072, .175, .2), bevel=.004)
    b.box(STEEL, (.016, .05, .16), (.07, .165, .2), bevel=.012)
    b.box(POLY, (.14, .09, .72), (0, .04, .19), bevel=.025, seg=2)
    for i in range(4):
        b.box(DARK, (.145, .018, .022), (0, .005, .34 + i * .055), bevel=.004)
    b.cyl(STEEL, .048, .1, (0, .155, .68), (PI / 2, 0, 0), seg=24)
    muzzle(b, .155, .735, .05, STEEL)
    b.cyl(GM, .024, .09, (0, .085, .66), (PI / 2, 0, 0), seg=12)
    grip(b, POLY, (0, -.19, -.08))
    guard(b, .0, .02, .3)
    b.box(GM, (.03, .045, .045), (0, .268, .6), bevel=.008)
    b.sphere("emit_76ff6a", .009, (0, .275, .575), seg=8)
    for x in (-.038, .038):
        b.box(GM, (.032, .05, .05), (x, .27, -.14), bevel=.008)
    b.tube(GM, [(0, .15, -.21), (0, .2, -.25), (0, .24, -.24)], .022, seg=10, flat=.7)
    screws(b, .072, [(.035, .02), (.035, .36)])

def rifle(b):
    b.box("wpaint_52646e", (.17, .2, .78), (0, .09, .08), bevel=.035, seg=2)
    b.box(GM, (.11, .04, 1.3), (0, .212, .3), bevel=.01)
    for i in range(22):
        b.box(GM, (.13, .025, .03), (0, .242, -.3 + i * .058), bevel=.005)
    b.box(DARK, (.012, .07, .24), (.083, .12, .14), bevel=.004)
    b.cyl(STEEL, .03, .06, (.11, .1, .0), (0, 0, PI / 2), seg=14)
    b.box("wpaint_52646e", (.15, .17, .5), (0, .095, .72), bevel=.055, seg=3)
    for s in (-1, 1):
        for i in range(5):
            b.box(DARK, (.008, .045, .06), (s * .075, .105, .54 + i * .09), bevel=.012)
    b.cyl(GM, .042, .5, (0, .11, 1.18), (PI / 2, 0, 0), seg=24)
    b.cyl(GM, .058, .13, (0, .11, 1.46), (PI / 2, 0, 0), seg=24, bevel=.012)
    for i in range(3):
        b.box(DARK, (.125, .022, .02), (0, .11, 1.42 + i * .035), bevel=.003)
    muzzle(b, .11, 1.528, .055)
    b.box(GM, (.03, .15, .05), (0, .23, 1.28), bevel=.01)
    b.torus(GM, .04, .008, (0, .32, 1.28), (PI / 2, 0, 0), seg=20, sides=8)
    for i in range(7):  # curved magazine
        a = i * .075
        b.box(GM, (.11, .1, .2), (0, -.06 - i * .078, .25 + i * i * .0065), r=(-a, 0, 0), bevel=.018)
        for s in (-1, 1):
            b.box(STEEL, (.006, .07, .025), (s * .057, -.06 - i * .078, .25 + i * i * .0065), r=(-a, 0, 0), bevel=.002)
    grip(b, POLY, (0, -.18, -.2), .35, .12, .34, .17)
    guard(b, -.01, -.13, .14)
    b.cyl(GM, .055, .3, (0, .11, -.44), (PI / 2, 0, 0), seg=20)
    for y0, y1, r in (((.13, .13, .045)), ((-.02, -.12, .04))):
        b.tube("wood_7a4a26", [(0, y0, -.42), (0, y1, -.82)], r, seg=16, flat=1.0)
    b.box("wood_7a4a26", (.11, .2, .34), (0, .0, -.72), r=(-.12, 0, 0), bevel=.045, seg=3)
    b.box("rubber", (.13, .34, .07), (0, -.02, -.9), r=(-.05, 0, 0), bevel=.025, seg=2)
    with b.at((0, .34, .02)):
        for z in (-.14, .14):
            b.box(GM, (.08, .09, .05), (0, -.055, z), bevel=.012)
        b.cyl(GM, .062, .44, (0, .03, 0), (PI / 2, 0, 0), seg=28)
        for z in (-.24, .24):
            b.cyl(GM, .082, .1, (0, .03, z), (PI / 2, 0, 0), seg=28, bevel=.012)
        b.cyl("lens", .064, .012, (0, .03, .29), (PI / 2, 0, 0), seg=28)
        b.cyl("lens", .058, .012, (0, .03, -.29), (PI / 2, 0, 0), seg=28)
        b.cyl(GM, .03, .05, (0, .105, 0), seg=16)
        b.cyl(GM, .03, .05, (.075, .03, 0), (0, 0, PI / 2), seg=16)
    screws(b, .086, [(.04, -.22), (.04, .36), (.14, -.22)])

def shotgun(b):
    b.box("wpaint_555a60", (.17, .2, .56), (0, .09, -.06), bevel=.04, seg=3)
    b.cyl(GM, .062, 1.14, (0, .15, .78), (PI / 2, 0, 0), seg=28)
    muzzle(b, .15, 1.355, .068)
    b.box(GM, (.035, .02, 1.05), (0, .218, .74), bevel=.006)
    b.sphere("gold", .018, (0, .242, 1.3), seg=10)
    b.cyl(GM, .052, .94, (0, .022, .68), (PI / 2, 0, 0), seg=24)
    b.cyl(STEEL, .06, .07, (0, .022, 1.17), (PI / 2, 0, 0), seg=24, bevel=.012)
    for z in (1.04,):
        b.box(GM, (.08, .1, .05), (0, .088, z), bevel=.015)
    b.cyl("wood_8a5024", .09, .38, (0, .022, .58), (PI / 2, 0, 0), seg=32, bevel=.03)
    for i in range(7):
        b.torus("wood_5a3014", .091, .009, (0, .022, .46 + i * .04), (PI / 2, 0, 0), seg=32, sides=6)
    b.box(DARK, (.012, .07, .2), (.084, .11, -.02), bevel=.004)
    guard(b, -.005, -.24, .08)
    b.tube("wood_8a5024", [(0, .07, -.32), (0, .0, -.5), (0, -.05, -.72), (0, -.08, -.92)], [.075, .065, .1, .135], seg=28, flat=.55, up=(0, 1, 0))
    b.box("rubber", (.15, .3, .07), (0, -.085, -.95), r=(-.08, 0, 0), bevel=.03, seg=2)
    screws(b, .086, [(.06, -.24), (.06, .12)])

def banana_(b, pos, r, scale=1.0):
    with b.at(pos, r, (scale,) * 3):
        pts = [(0, 0, -.26), (0, .07, -.13), (0, .1, .02), (0, .075, .16), (0, .02, .27)]
        b.tube("glossy_ffd726", pts, [.025, .068, .076, .062, .02], seg=6, samples=30, smooth=True)
        b.tube("matte_5d4a12", [(0, 0, -.26), (0, -.025, -.3)], .02, seg=8)
        b.sphere("matte_3e2f0c", .024, (0, .018, .275), seg=8)

def banana(b):
    b.cyl("wpaint_8e24aa", .2, .92, (0, .1, .18), (PI / 2, 0, 0), seg=40, bevel=.05)
    b.lathe("glossy_ff9800", [(.2, 0), (.24, .06), (.31, .18), (.33, .2), (.28, .2), (.2, .08)], (0, .1, .58), (PI / 2, 0, 0), seg=40, sharp=30)
    b.cyl("rubber", .2, .02, (0, .1, .66), (PI / 2, 0, 0), seg=32)
    banana_(b, (0, .1, .7), (-.2, 0, 0), .7)
    for z in (-.2, .12, .45):
        b.torus("gold", .203, .018, (0, .1, z), (PI / 2, 0, 0), seg=40)
    b.sphere("wpaint_8e24aa", (.2, .2, .1), (0, .1, -.28), seg=32)
    for x, z, a in ((.11, .08, -.35), (-.11, .0, .35), (0, .2, 0)):
        banana_(b, (x, .33 + (.04 if x == 0 else 0), z), (0, a * .5, a), .95)
    b.cyl("matte_5d4a12", .03, .1, (0, .36, -.2), (.6, 0, 0), seg=10)
    grip(b, "wood_6d4428", (0, -.2, -.05))
    guard(b, -.08, .05, .3)

def chicken(b):
    w = "wpaint_f6f4ee"
    b.sphere(w, (.27, .25, .42), (0, .09, .08), seg=48, rings=32)
    b.sphere(w, (.18, .2, .2), (0, .25, .34), r=(.5, 0, 0), seg=36)
    b.sphere(w, (.16, .16, .16), (0, .45, .48), seg=40, rings=28)
    for s in (-1, 1):
        b.sphere(w, (.07, .15, .27), (s * .25, .11, .06), r=(.15, s * .08, s * -.12), seg=28)
        for i in range(4):
            b.tube(w, [(s * .26, .13 - i * .045, -.08), (s * .28, .1 - i * .05, -.27 - i * .012)], [.035, .006], seg=8, flat=.4)
        b.sphere("eye_white", (.045, .05, .03), (s * .105, .5, .59), r=(0, s * .6, 0), seg=18)
        b.sphere("pupil", (.022, .026, .014), (s * .122, .502, .612), r=(0, s * .6, 0), seg=14)
        b.tube("glossy_ff9800", [(s * .09, -.11, .08), (s * .1, -.3, .06), (s * .1, -.42, .1)], [.028, .022, .02], seg=10)
        for a in (-.5, 0, .5):
            b.tube("glossy_ff9800", [(s * .1, -.42, .1), (s * .1 + math.sin(a) * .1, -.445, .1 + math.cos(a) * .12)], [.018, .006], seg=8)
    for i in range(7):
        a = (i - 3) * .2
        b.tube(w, [(0, .16, -.28), (math.sin(a) * .14, .32 + .05 * math.cos(a * 3), -.5)], [.055, .008], seg=10, flat=.4)
    b.lathe("glossy_ffa000", [(.075, 0), (.055, .06), (0, .17)], (0, .44, .61), (PI / 2, 0, 0), seg=24, s=(1, 1, .75))
    b.lathe("glossy_ef8c00", [(.055, 0), (0, .12)], (0, .395, .6), (PI / 2 + .2, 0, 0), seg=20, s=(1, 1, .5))
    for i, (z, r) in enumerate(((.55, .045), (.49, .062), (.42, .05))):
        b.sphere("glossy_e53935", (.026, r, r * .85), (0, .605 + (.012 if i == 1 else 0), z), seg=16)
    for s in (-1, 1):
        b.sphere("glossy_e53935", (.028, .065, .03), (s * .028, .335, .61), seg=14)
    grip(b, "wood_6d4428", (0, -.24, -.12), .3, .12, .32, .16)

def slipper(b):
    out = []
    for a in np.linspace(0, 2 * PI, 72, endpoint=False):
        z = .55 + .74 * math.sin(a)
        wd = .34 + .06 * math.sin(a) - .03 * math.cos(2 * a)
        out.append((wd * np.sign(math.cos(a)) * abs(math.cos(a)) ** .75, z))
    b.prism("rubber", out, .05, .1, .015)
    b.prism("wpaint_ff4081", [(x * .99, .55 + (z - .55) * .995) for x, z in out], .098, .2, .03)
    b.prism("glossy_ff80ab", [(x * .9, .55 + (z - .55) * .94) for x, z in out], .196, .222, .008)
    for i in range(-9, 10):
        for j in range(-3, 4):
            z = .55 + i * .068; x = j * .075
            if abs(x) < .24 and not (.55 < z < 1.15):
                b.sphere("wpaint_ff4081", (.014, .008, .014), (x, .224, z), seg=8)
    for s in (-1, 1):
        b.tube("glossy_1e88e5", [(0, .2, 1.0), (s * .1, .36, .85), (s * .25, .36, .62), (s * .34, .18, .5)], [.035, .048, .048, .035], seg=14, flat=.55, up=(0, 1, 0))
        b.sphere("glossy_0d5fb0", (.05, .025, .06), (s * .33, .215, .5), seg=14)
    b.cyl("glossy_0d5fb0", .05, .07, (0, .24, 1.0), seg=20)
    b.sphere("gold", .045, (0, .36, .855), seg=16)
    b.cyl("wpaint_ff4081", .065, .5, (0, .12, -.36), (PI / 2, 0, 0), seg=24)
    for i in range(6):
        b.torus("rubber", .067, .012, (0, .12, -.52 + i * .06), (PI / 2, 0, 0), seg=24, sides=8)
    b.sphere("glossy_ff80ab", .08, (0, .12, -.62), seg=20)

def plunger(b):
    b.lathe("wood_b98a52", [(0, -.72), (.06, -.7), (.085, -.66), (.07, -.6), (.048, -.56), (.055, .3), (.065, .55), (.06, .62), (0, .63)], (0, .1, .25), (PI / 2, 0, 0), seg=28, sharp=50)
    for i in range(5):
        b.torus("rubber", .056, .012, (0, .1, -.18 + i * .055), (PI / 2, 0, 0), seg=24, sides=8)
    b.cyl("gold", .08, .12, (0, .1, .87), (PI / 2, 0, 0), seg=32)
    b.lathe("wpaint_d32f2f", [(.07, 0), (.12, .02), (.14, .1), (.17, .11), (.27, .18), (.34, .3), (.345, .37), (.31, .37), (.29, .3), (.2, .2), (0, .17)], (0, .1, .9), (PI / 2, 0, 0), seg=56, sharp=40)
    b.torus("glossy_a01818", .33, .03, (0, .1, 1.27), (PI / 2, 0, 0), seg=56)
    for z in (1.02, 1.07):
        b.torus("glossy_a01818", .15 + (z - 1.02) * 1.2, .012, (0, .1, z), (PI / 2, 0, 0), seg=48, sides=8)

def fish(b):
    b.cyl("wpaint_00897b", .28, 1.05, (0, .12, .18), (PI / 2, 0, 0), seg=48, bevel=.06)
    for z in (-.3, .05, .42, .7):
        b.torus("gold", .287, .028, (0, .12, z), (PI / 2, 0, 0), seg=48)
        for k in range(12):
            a = k * PI / 6
            b.sphere("steel", .016, (.318 * math.cos(a), .12 + .318 * math.sin(a), z), seg=8)
    b.sphere("glossy_4fc3f7", (.33, .42, .3), (0, .12, .86), seg=48)
    for ring in range(3):
        for k in range(14):
            a = k * 2 * PI / 14 + ring * .22
            z = .76 + ring * .09; q = math.sqrt(max(0, 1 - ((z - .86) / .3) ** 2))
            b.torus("glossy_2a9fd0", .05, .007, (.33 * q * math.cos(a), .12 + .42 * q * math.sin(a), z), (0, 0, a - PI / 2), seg=10, sides=5, s=(1, 1, .8))
    b.torus("glossy_ff7043", .16, .06, (0, .1, 1.12), (PI / 2, 0, 0), seg=40, s=(1, .8, 1.15))
    b.cyl("rubber", .13, .04, (0, .1, 1.1), (PI / 2, 0, 0), seg=32)
    for s in (-1, 1):
        b.sphere("eye_white", .09, (s * .22, .31, .98), seg=24)
        b.sphere("pupil", .045, (s * .255, .33, 1.045), seg=16)
        b.sphere("eye_glint", .012, (s * .27, .355, 1.08), seg=8)
        b.tube("glossy_ffb300", [(s * .28, .05, .86), (s * .46, .0, .68)], [.11, .01], seg=12, flat=.2, up=(0, 1, 0))
    for y in (.44, -.02, -.22):
        b.tube("glossy_ffb300", [(0, .12 + y * .5, -.34), (0, .12 + y * .95, -.62)], [.09, .02], seg=12, flat=.18, up=(1, 0, 0))
    b.tube("glossy_ffb300", [(0, .52, .82), (0, .66, .66), (0, .62, .52)], [.02, .07, .01], seg=12, flat=.18, up=(1, 0, 0))
    b.cyl(GM, .05, .36, (0, .46, .1), (PI / 2, 0, 0), seg=16)
    b.box(GM, (.06, .1, .06), (0, .4, .1), bevel=.015)
    grip(b, POLY, (0, -.27, -.02))
    guard(b, -.16, .08, .34)

def meme(b):
    b.box("wpaint_d8dde0", (.74, .54, .26), (0, .26, .22), bevel=.07, seg=4)
    b.box("wpaint_d8dde0", (.5, .38, .18), (0, .26, .03), bevel=.09, seg=4)
    b.box(DARK, (.6, .4, .03), (0, .275, .355), bevel=.014)
    b.box("windark", (.55, .35, .012), (0, .275, .37), bevel=.004)
    for s in (-1, 1):
        b.torus("emit_76ff03", .05, .012, (s * .13, .33, .38), (PI / 2, 0, 0), seg=24, sides=8)
        b.sphere("emit_76ff03", (.018, .018, .006), (s * .13, .33, .38), seg=10)
    b.tube("emit_76ff03", [(-.15, .21, .38), (-.07, .165, .38), (.07, .165, .38), (.15, .21, .38)], .012, seg=8)
    b.text("emit_ff4081", "LOL", .08, (.19, .125, .385), depth=.006)
    for i, col in enumerate(("glossy_e53935", "glossy_fdd835", "glossy_1e88e5")):
        b.cyl(col, .028, .05, (-.24 + i * .08, .04, .355), (PI / 2, 0, 0), seg=20)
    for i in range(7):
        b.box(DARK, (.012, .16, .012), (.373, .27, .12 + i * .032), bevel=.003)
    for s in (-1, 1):
        b.tube(STEEL, [(s * .1, .52, .2), (s * .28, .84, .16)], [.012, .007], seg=8)
        b.sphere("glossy_e53935", .03, (s * .28, .845, .16), seg=14)
    b.cyl(DARK, .07, .05, (0, .535, .2), seg=24)
    b.cyl(GM, .045, .16, (0, -.05, .2), seg=16)
    grip(b, POLY, (0, -.22, .17))
    guard(b, -.09, .26, .48)

def confetti(b):
    b.lathe("wpaint_ff4081", [(0, -.46), (.09, -.45), (.14, -.36), (.19, -.1), (.3, .25), (.41, .44), (.44, .47), (.38, .47), (.27, .32), (0, .2)], (0, .12, .45), (PI / 2, 0, 0), seg=56, sharp=35)
    for z, r, col in ((.9, .43, "glossy_ffea00"), (.62, .29, "glossy_00e5ff"), (.3, .185, "glossy_ffea00"), (.06, .13, "glossy_00e5ff")):
        b.torus(col, r, .027, (0, .12, z), (PI / 2, 0, 0), seg=56)
    rng = np.random.default_rng(5)
    for i in range(70):
        a = rng.uniform(0, 2 * PI); r = rng.uniform(0, .34)
        col = ["glossy_ffea00", "glossy_00e5ff", "glossy_76ff03", "glossy_b388ff", "glossy_ff1744"][rng.integers(5)]
        b.box(col, (.05, .008, .08), (r * math.cos(a), .12 + r * math.sin(a), rng.uniform(.82, .99)), r=tuple(rng.uniform(-3, 3, 3)), bevel=.003)
    b.sphere("gold", .1, (0, .12, -.03), seg=24)
    b.tube(STEEL, [(.14, .12, .15), (.27, .12, .15), (.27, .0, .15)], .018, seg=10, smooth=False)
    b.sphere("glossy_ff1744", .045, (.27, -.02, .15), seg=14)
    grip(b, "glossy_6a1b9a", (0, -.21, .08))
    guard(b, -.07, .17, .4)

for f in (pistol, rifle, shotgun, banana, chicken, slipper, plunger, fish, meme, confetti):
    b = Builder()
    f(b)
    b.save("weapon_" + f.__name__)
