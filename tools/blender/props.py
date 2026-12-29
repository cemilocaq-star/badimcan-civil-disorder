# Street, playground and zone props + bus: python3 tools/blender/props.py
# Each prop keeps the size and origin of the collision shape it dresses.
from geo import *
PI = math.pi

def crate():
    b = Builder(); h = .5
    b.box("wood_c49a62", (.88, .88, .88), bevel=.01)
    for axis in range(3):
        for s in (-1, 1):
            r = [(0, 0, -s * PI / 2), (0 if s > 0 else PI, 0, 0), (s * PI / 2, 0, 0)][axis]
            with b.at((0, 0, 0), r):  # face now looks +Y
                for x in (-.425, .425):
                    b.box("wood_a87b45", (.15, .075, 1.0), (x, h - .038, 0), bevel=.018)
                    b.box("wood_a87b45", (.7, .075, .15), (0, h - .038, x), bevel=.018)
                b.box("wood_b8894f", (1.0, .05, .12), (0, h - .05, 0), r=(0, PI / 4, 0), bevel=.012)
                for x in (-.425, .425):
                    for z in (-.425, .425):
                        b.cyl("metal_6d6a66", .022, .012, (x, h + .002, z), seg=10)
    b.save("crate")

def chair():
    b = Builder()
    for x in (-.36, .36):
        b.tube("wood_8a5530", [(x, -.7, .36), (x, -.04, .35)], [.042, .055], seg=16)
        b.tube("wood_8a5530", [(x, -.7, -.42), (x, -.03, -.37), (x * .97, .45, -.39), (x * .95, .86, -.46)], [.042, .058, .048, .038], seg=16)
        b.box("wood_74461f", (.035, .06, .72), (x, -.42, -.01), bevel=.012)
    b.box("wood_74461f", (.72, .05, .035), (0, -.42, 0), bevel=.012)
    for z in (-.36, .34):
        b.box("wood_74461f", (.72, .09, .05), (0, -.08, z), bevel=.012)
    b.box("wood_a0673a", (.9, .08, .86), (0, -.01, 0), bevel=.03, seg=3)
    b.box("fabric_a52a2a", (.76, .07, .7), (0, .055, .02), bevel=.034, seg=3)
    b.box("wood_a0673a", (.84, .12, .06), (0, .8, -.455), r=(-.14, 0, 0), bevel=.025, seg=3)
    b.box("wood_a0673a", (.74, .07, .045), (0, .3, -.385), bevel=.015)
    for x in (-.18, 0, .18):
        b.box("wood_8a5530", (.09, .46, .03), (x, .54, -.415), r=(-.13, 0, 0), bevel=.012)
    b.save("chair")

def door():
    b = Builder()
    b.box("wood_7a4a2a", (2.2, 2.8, .12), bevel=.015)
    for z, s in ((.075, 1), (-.075, -1)):
        for x in (-1.02, 1.02):
            b.box("wood_8a5a34", (.16, 2.8, .05), (x, 0, z), bevel=.015)
        for y, ht in ((1.3, .18), (.12, .16), (-1.27, .24)):
            b.box("wood_8a5a34", (1.9, ht, .05), (0, y, z), bevel=.015)
        b.box("wood_8a5a34", (.16, 2.55, .05), (0, 0, z), bevel=.015)
        for x in (-.5, .5):
            for y, ht in ((.72, .88), (-.55, 1.05)):
                b.box("wood_96643a", (.66, ht, .05), (x, y, z - .012 * s), bevel=.022, seg=2)
                b.box("wood_a26e42", (.46, ht - .22, .04), (x, y, z + .016 * s), bevel=.018, seg=2)
        b.box("gold", (.12, .34, .025), (.86, -.1, z + .03 * s), bevel=.01)
        b.cyl("gold", .025, .08, (.86, -.06, z + .07 * s), (PI / 2, 0, 0), seg=14)
        b.sphere("gold", .065, (.86, -.06, z + .12 * s), seg=20)
    for y in (-1.0, 0, 1.0):
        b.cyl("metal_50555a", .035, .22, (-1.11, y, 0), seg=12)
    b.save("door")

def post():
    b = Builder()
    b.box("wood_5a3820", (.26, 3.0, .26), bevel=.025)
    b.box("wood_4a2e18", (.36, .2, .36), (0, -1.4, 0), bevel=.03)
    b.box("wood_4a2e18", (.34, .08, .34), (0, 1.5, 0), bevel=.02)
    b.sphere("wood_6d4428", .15, (0, 1.66, 0), seg=20)
    b.save("post")

def trampoline():
    b = Builder()
    b.box("rubber", (3.9, .07, 3.9), (0, .24, 0), bevel=.03)
    for s in (-1, 1):
        for axis in (0, 1):
            def at(a, c, y):
                return (a, y, c) if axis == 0 else (c, y, a)
            size = (5.0, .16, .5) if axis == 0 else (.5, .16, 5.0 - 1.0)
            b.box("glossy_d81b60", size, at(0, s * 2.25, .27), bevel=.07, seg=3)
            b.tube("metal_c8ccd0", [at(-2.4, s * 2.25, .1), at(2.4, s * 2.25, .1)], .07, seg=12)
            for a in np.linspace(-1.75, 1.75, 11):
                for k in range(5):
                    c = s * (1.95 + k * .065)
                    b.torus("metal_aab0b6", .038, .01, at(a, c, .18), r=(0, 0, PI / 2) if axis else (PI / 2, 0, 0), seg=8, sides=4)
    for x in (-2.25, 2.25):
        for z in (-2.25, 2.25):
            b.tube("metal_c8ccd0", [(x, .12, z), (x * 1.04, -.3, z * 1.04)], .065, seg=12)
            b.cyl("rubber", .12, .05, (x * 1.04, -.29, z * 1.04), seg=16)
    b.save("trampoline")

def chute():
    b = Builder()
    b.box("glossy_0d88c9", (5.6, .1, 22.0), (0, .19, 0), bevel=.03)
    for x in (-1.9, 0, 1.9):
        b.tube("glossy_2aa8e6", [(x, .24, -11), (x, .24, 11)], .028, seg=10)
    for s in (-1, 1):
        b.tube("glossy_ffb300", [(s * 2.9, .55, -11), (s * 2.9, .55, 11)], .2, seg=20)
        b.box("glossy_ffb300", (.16, .45, 22.0), (s * 2.9, .3, 0), bevel=.05)
        b.tube("metal_8a9096", [(s * 2.2, .04, -11), (s * 2.2, .04, 11)], .12, seg=14)
    for z in np.arange(-10, 10.1, 2.5):
        b.box("metal_8a9096", (5.6, .14, .18), (0, .07, z), bevel=.02)
    b.save("chute")

def railing(b, a, c, y, mat="metal_c8ccd0", h=1.1):
    a, c = np.array(a, float), np.array(c, float)
    n = max(2, int(np.linalg.norm(c - a) / 1.0) + 1)
    for t in np.linspace(0, 1, n):
        p = a + (c - a) * t
        b.cyl(mat, .05, h, (p[0], y + h / 2, p[1]), seg=10)
    for yy in (h, h * .55):
        b.tube(mat, [(a[0], y + yy, a[1]), (c[0], y + yy, c[1])], .045, seg=10)

def tower():
    """deck 6x0.5x6 whose centre is 9.6 m above the ground"""
    b = Builder()
    b.box("metal_50555a", (6.0, .3, 6.0), (0, -.1, 0), bevel=.03)
    for i in range(12):
        b.box("wood_9a7048", (5.9, .09, .47), (0, .205, -2.75 + i * .5), bevel=.014)
    for a, c in (((-2.9, -2.9), (2.9, -2.9)), ((-2.9, -2.9), (-2.9, 2.9)), ((2.9, -2.9), (2.9, 2.9))):
        railing(b, a, c, .25, "paint_7c4dff")
    legs = [(x, z) for x in (-2.6, 2.6) for z in (-2.6, 2.6)]
    for x, z in legs:
        b.cyl("metal_8a9096", .17, 9.6, (x, -4.8, z), seg=20)
        b.cyl("concrete", .4, .2, (x, -9.5, z), seg=20)
    for y0, y1 in ((-9.4, -6.2), (-6.2, -3.0), (-3.0, -.2)):
        for x in (-2.6, 2.6):
            b.tube("metal_6d747a", [(x, y0, -2.6), (x, y1, 2.6)], .06, seg=8)
            b.tube("metal_6d747a", [(x, y0, 2.6), (x, y1, -2.6)], .06, seg=8)
            b.tube("metal_6d747a", [(x, y1, -2.6), (x, y1, 2.6)], .07, seg=8)
        b.tube("metal_6d747a", [(-2.6, y1, -2.6), (2.6, y1, -2.6)], .07, seg=8)
        b.tube("metal_6d747a", [(-2.6, y0, -2.6), (2.6, y1, -2.6)], .06, seg=8)
    b.save("tower")

def spinner():
    b = Builder()
    for i in range(14):
        col = "glossy_e53935" if i % 2 else "glossy_f5f5f5"
        b.cyl(col, .36, 1.0, (-6.5 + i, 0, 0), (0, 0, PI / 2), seg=32, bevel=.06)
    for x in (-7.0, 7.0):
        b.sphere("glossy_e53935", (.3, .4, .4), (x, 0, 0), seg=28)
    b.cyl("paint_ffc107", .62, 1.0, (0, 0, 0), seg=40, bevel=.1)
    b.sphere("paint_ffc107", (.45, .3, .45), (0, .5, 0), seg=28)
    b.cyl("metal_50555a", .3, .5, (0, -.65, 0), seg=28)
    b.cyl("metal_50555a", .9, .1, (0, -.86, 0), seg=40)
    for k in range(8):
        a = k * PI / 4
        b.sphere("metal_c8ccd0", .05, (.75 * math.cos(a), -.8, .75 * math.sin(a)), seg=10)
    b.save("spinner")

def hazard_strip(b, length, pos, along="x", h=.14):
    n = int(length / .35)
    for i in range(n):
        t = -length / 2 + (i + .5) * length / n
        p = (pos[0] + t, pos[1], pos[2]) if along == "x" else (pos[0], pos[1], pos[2] + t)
        size = (length / n, h, .03) if along == "x" else (.03, h, length / n)
        b.box("paint_ffcc00" if i % 2 else "rubber", size, p, bevel=.004)

def mover():
    b = Builder()
    b.box("metal_50555a", (5.0, .42, 5.0), (0, -.02, 0), bevel=.04)
    b.box("paint_f2b705", (4.6, .06, 4.6), (0, .21, 0), bevel=.02)
    for i in range(-5, 6):
        for j in range(-5, 6):
            b.box("metal_b4bcc2", (.24, .025, .06), (i * .4, .247, j * .4), r=(0, PI / 4 if (i + j) % 2 else -PI / 4, 0), bevel=.01)
    for s in (-1, 1):
        hazard_strip(b, 5.0, (0, .03, s * 2.51))
        hazard_strip(b, 5.0, (s * 2.51, .03, 0), "z")
    for x in (-1.6, 1.6):
        for z in (-1.6, 1.6):
            b.cyl("metal_8a9096", .28, .25, (x, -.3, z), seg=24)
            b.sphere("emit_66ddff", (.16, .05, .16), (x, -.44, z), seg=16)
    b.save("mover")

def conveyor():
    b = Builder()
    for s in (-1, 1):
        b.box("paint_37606f", (30.0, .5, .22), (0, .08, s * 1.9), bevel=.05)
        b.box("metal_c8ccd0", (30.0, .06, .1), (0, .42, s * 2.02), bevel=.02)
        for x in np.arange(-14.6, 14.7, 1.2):
            b.sphere("metal_c8ccd0", .045, (x, .12, s * 2.02), seg=10)
        for x in np.linspace(-14.5, 14.5, 9):
            b.box("metal_50555a", (.22, .5, .22), (x, -.2, s * 1.85), bevel=.02)
            b.box("metal_50555a", (.4, .07, .4), (x, -.38, s * 1.85), bevel=.015)
    for x in np.arange(-14.7, 14.8, .7):
        b.cyl("metal_aab0b6", .17, 3.6, (x, .14, 0), (PI / 2, 0, 0), seg=18)
    for x in (-14.8, 14.8):
        b.cyl("metal_50555a", .3, 3.7, (x, .1, 0), (PI / 2, 0, 0), seg=28)
    b.save("conveyor")
    b = Builder()  # belt surface, scrolled by shader
    u = np.linspace(-14.8, 14.8, 60)
    b.grid("belt", np.array([[(x, .41, z) for x in u] for z in (1.72, -1.72)]), UV=[[(x, z) for x in u] for z in (1.72, -1.72)])
    b.save("belt")

def press():
    b = Builder()
    b.box("paint_f9a825", (3.0, 1.1, 5.0), (0, .2, 0), bevel=.1, seg=3)
    b.box("metal_6d747a", (2.8, .4, 4.8), (0, -.55, 0), bevel=.05)
    for s in (-1, 1):
        hazard_strip(b, 3.0, (0, -.24, s * 2.52))
        hazard_strip(b, 5.0, (s * 1.52, -.24, 0), "z")
    b.cyl("metal_8a9096", .55, .35, (0, .9, 0), seg=32)
    b.cyl("metal_c8ccd0", .34, 3.0, (0, 2.4, 0), seg=28)
    b.cyl("paint_37474f", .48, .5, (0, 4.0, 0), seg=28)
    for x in (-1.2, 1.2):
        for z in (-2.1, 2.1):
            b.sphere("metal_c8ccd0", .09, (x, .76, z), seg=12)
    b.save("press")

def buoy():
    b = Builder()
    b.lathe("glossy_ff5722", [(0, -.6), (.28, -.58), (.4, -.4), (.4, -.15), (.36, .0)], seg=40)
    b.lathe("glossy_f5f5f5", [(.36, 0), (.3, .2)], seg=40)
    b.lathe("glossy_ff5722", [(.3, .2), (.19, .5), (.1, .6), (0, .62)], seg=40)
    b.torus("rubber", .405, .035, (0, -.28, 0), seg=40)
    b.torus("metal_c8ccd0", .085, .02, (0, .69, 0), r=(PI / 2, 0, 0), seg=20, sides=8)
    b.save("buoy")

def ramp():
    b = Builder()
    for x in (-1.6, 0, 1.6):
        b.box("wood_6d4428", (.3, .22, 10.0), (x, -.09, 0), bevel=.03)
    for i in range(25):
        b.box("wood_c28e50", (4.0, .12, .385), (0, .08, -4.8 + i * .4), bevel=.02)
        for x in (-1.6, 0, 1.6):
            b.cyl("metal_6d6a66", .02, .012, (x, .146, -4.8 + i * .4), seg=8)
    for s in (-1, 1):
        b.box("paint_f2b705", (.12, .16, 10.0), (s * 1.94, .2, 0), bevel=.03)
    b.save("ramp")

def climbwall():
    b = Builder(); rng = np.random.default_rng(17)
    b.box("wood_c7a070", (6.0, 6.0, .84), bevel=.02)
    for s in (-1, 1):
        for x in (-2.93, 2.93):
            b.box("paint_00897b", (.16, 6.0, .12), (x, 0, s * .45), bevel=.03)
        for y in (-2.93, 2.93):
            b.box("paint_00897b", (6.0, .16, .12), (0, y, s * .45), bevel=.03)
        for x in np.arange(-2.4, 2.5, .8):
            for y in np.arange(-2.5, 2.7, .65):
                p = (x + rng.uniform(-.25, .25), y + rng.uniform(-.2, .2), s * .46)
                col = ["glossy_e53935", "glossy_1e88e5", "glossy_fdd835", "glossy_43a047", "glossy_8e24aa"][rng.integers(5)]
                b.sphere(col, (rng.uniform(.09, .17), rng.uniform(.06, .11), rng.uniform(.07, .12)), p, r=(0, 0, rng.uniform(-1, 1)), seg=12)
                b.sphere("metal_50555a", .022, (p[0], p[1], s * .57), seg=8)
    b.save("climbwall")

def deck():
    """6x0.4x4 platform behind the climbing wall, centre 5.8 m up"""
    b = Builder()
    b.box("metal_50555a", (6.0, .2, 4.0), (0, -.09, 0), bevel=.02)
    for i in range(10):
        b.box("wood_9a7048", (.57, .1, 3.96), (-2.7 + i * .6, .15, 0), bevel=.014)
    for a, c in (((-2.9, -1.9), (2.9, -1.9)), ((-2.9, -1.9), (-2.9, 1.9)), ((2.9, -1.9), (2.9, 1.9))):
        railing(b, a, c, .2, "paint_00897b", .9)
    for x in (-2.7, 2.7):
        b.cyl("metal_8a9096", .13, 5.7, (x, -2.95, -1.6), seg=16)
        b.cyl("concrete", .3, .14, (x, -5.75, -1.6), seg=16)
        b.tube("metal_6d747a", [(x, -5.6, -1.6), (x, -.3, 1.4)], .06, seg=8)
    b.save("deck")

def ball():
    b = Builder()
    phi = (1 + 5 ** .5) / 2
    ico = []
    for a in (-1, 1):
        for c in (-phi, phi):
            ico += [(0, a, c), (a, c, 0), (c, 0, a)]
    ico = unit(np.array(ico, float))
    lat = np.linspace(-PI / 2, PI / 2, 65); lon = np.linspace(0, 2 * PI, 129)
    P = np.stack([np.cos(lat)[:, None] * np.sin(lon), np.repeat(np.sin(lat)[:, None], len(lon), 1), np.cos(lat)[:, None] * np.cos(lon)], -1)
    ang = np.arccos(np.clip(P.reshape(-1, 3) @ ico.T, -1, 1))
    srt = np.sort(ang, 1)
    patch = srt[:, 0] < .34
    seam = (np.abs(srt[:, 0] - .34) < .022) | ((srt[:, 1] - srt[:, 0] < .03) & (~patch))
    rad = (1.5 - .018 * seam).reshape(P.shape[:2])
    V = (P * rad[..., None]).reshape(-1, 3)
    F = Builder._quads(len(lat), len(lon))
    cls = np.where(seam, 2, np.where(patch, 1, 0))
    fc = np.median(cls[F], axis=1).astype(int)
    for k, mat in enumerate(("glossy_f2f0ea", "glossy_1c1c22", "matte_55524c")):
        sub = F[fc == k]
        b.add(mat, V, unit(V), V[:, [0, 1]], sub)
    b.save("ball")

def lamp():
    b = Builder(); c = "paint_24313a"
    b.lathe(c, [(0, 0), (.3, 0), (.3, .08), (.19, .22), (.14, .6), (.17, .65), (.1, .75), (.085, 2.5), (.07, 4.4), (.1, 4.45), (0, 4.47)], seg=24, sharp=50)
    b.tube(c, [(0, 4.2, 0), (0, 4.8, .15), (0, 4.95, .55), (0, 4.72, .85)], [.055, .045, .035, .03], seg=12)
    b.tube(c, [(0, 4.3, .02), (0, 4.45, .3), (0, 4.65, .28), (0, 4.6, .15)], .016, seg=8)
    b.cyl(c, .24, .16, (0, 4.66, .85), top=.06, seg=20)
    b.lathe("lampglass", [(0, 4.22), (.1, 4.24), (.16, 4.4), (.18, 4.58), (0, 4.6)], (0, 0, .85), seg=20)
    for k in range(4):
        a = k * PI / 2 + PI / 4
        b.tube(c, [(.19 * math.cos(a), 4.6, .85 + .19 * math.sin(a)), (.11 * math.cos(a), 4.23, .85 + .11 * math.sin(a))], .012, seg=6)
    b.sphere(c, .05, (0, 4.19, .85), seg=10)
    b.save("lamp")

def bench():
    b = Builder()
    for z, y, t in ((.2, .46, 0), (.03, .465, 0), (-.14, .46, 0), (-.29, .68, -1.25), (-.34, .87, -1.3)):
        b.box("wood_a0673a", (1.8, .05, .14), (0, y, z), r=(t, 0, 0), bevel=.018, seg=2)
    for x in (-.78, .78):
        b.tube("metal_2c3438", [(x, 0, .26), (x, .3, .24), (x, .43, .25)], .035, seg=10)
        b.tube("metal_2c3438", [(x, 0, -.32), (x, .42, -.22), (x, .66, -.33), (x, .95, -.4)], .035, seg=10)
        b.tube("metal_2c3438", [(x, .42, .27), (x, .42, -.22)], .032, seg=10)
        b.tube("metal_2c3438", [(x, .44, .27), (x, .66, .24), (x, .68, -.05), (x, .64, -.3)], .03, seg=10)
    b.save("bench")

def bin_():
    b = Builder()
    b.lathe("paint_2e5d46", [(0, .02), (.28, .02), (.3, .1), (.34, .86), (.37, .9), (.33, .92), (.3, .86), (.0, .2)], seg=40, sharp=50)
    for k in range(20):
        a = k * 2 * PI / 20
        b.tube("paint_23483a", [(.305 * math.cos(a), .12, .305 * math.sin(a)), (.342 * math.cos(a), .82, .342 * math.sin(a))], .016, seg=6)
    for y in (.18, .76):
        b.torus("gold", .315 + (y - .18) * .045, .012, (0, y, 0), seg=40, sides=6)
    b.lathe("metal_50555a", [(.38, 1.04), (.36, 1.1), (.18, 1.17), (0, 1.18)], seg=32)
    for x in (-.3, .3):
        b.cyl("metal_50555a", .018, .18, (x, .97, 0), seg=8)
    b.save("bin")

def hydrant():
    b = Builder(); c = "paint_c4281c"
    b.lathe(c, [(0, 0), (.22, 0), (.22, .07), (.15, .1), (.15, .52), (.19, .54), (.19, .6), (.15, .62), (.14, .7), (.1, .79), (.04, .83), (0, .84)], seg=32, sharp=45)
    b.cyl("metal_c8ccd0", .035, .07, (0, .86, 0), seg=6)
    for s in (-1, 1):
        b.cyl(c, .075, .13, (s * .18, .4, 0), (0, 0, PI / 2), seg=20)
        b.cyl("metal_c8ccd0", .05, .03, (s * .255, .4, 0), (0, 0, PI / 2), seg=6)
    b.cyl(c, .1, .12, (0, .38, .18), (PI / 2, 0, 0), seg=24)
    b.cyl("metal_c8ccd0", .065, .03, (0, .38, .25), (PI / 2, 0, 0), seg=6)
    for k in range(8):
        a = k * PI / 4
        b.sphere("metal_c8ccd0", .017, (.195 * math.cos(a), .075, .195 * math.sin(a)), seg=8)
    b.save("hydrant")

def trafficlight():
    b = Builder()
    b.cyl("metal_3a444a", .09, 3.4, (0, 1.7, 0), seg=18)
    b.cyl("metal_3a444a", .18, .18, (0, .09, 0), seg=20)
    b.box("paint_1d2226", (.42, 1.18, .34), (0, 3.95, 0), bevel=.08, seg=3)
    for y, col in ((4.3, "emit_ff2a1a"), (3.95, "emit_ffb300"), (3.6, "emit_19e05a")):
        b.sphere(col, (.12, .12, .05), (0, y, .17), seg=20)
        b.lathe("paint_1d2226", [(.14, 0), (.155, .16)], (0, y, .17), (PI / 2, 0, 0), seg=24, arc=(PI / 2, PI * 1.5))
    b.save("trafficlight")

def bollard():
    b = Builder()
    b.lathe("metal_2c3438", [(0, 0), (.13, 0), (.13, .05), (.09, .09), (.08, .72), (.1, .75), (.1, .8), (.07, .86), (0, .9)], seg=24, sharp=45)
    b.torus("gold", .087, .014, (0, .66, 0), seg=28, sides=6)
    b.save("bollard")

def planter():
    b = Builder()
    for s in (-1, 1):
        b.box("stone", (1.6, .5, .14), (0, .25, s * .73), bevel=.03)
        b.box("stone", (.14, .5, 1.32), (s * .73, .25, 0), bevel=.03)
        b.box("stone_b8b0a4", (1.72, .1, .2), (0, .54, s * .73), bevel=.03)
        b.box("stone_b8b0a4", (.2, .1, 1.3), (s * .76, .54, 0), bevel=.03)
    b.box("matte_3a2a1c", (1.35, .05, 1.35), (0, .46, 0), bevel=.005)
    b.save("planter")

def fountain():
    b = Builder()
    b.lathe("stone", [(0, .02), (2.9, .02), (2.9, .12), (2.7, .16), (2.7, .55), (2.85, .6), (2.85, .7), (2.45, .7), (2.4, .62), (2.4, .2), (0, .2)], seg=8, sharp=20)
    b.lathe("fountainwater", [(2.42, .52), (0, .53)], seg=48)
    b.lathe("stone", [(.5, .2), (.55, .35), (.28, .55), (.22, 1.3), (.35, 1.45), (1.15, 1.7), (1.22, 1.82), (1.1, 1.84), (.95, 1.74), (0, 1.66)], seg=40, sharp=35)
    b.lathe("fountainwater", [(1.02, 1.77), (0, 1.78)], seg=40)
    b.lathe("stone", [(.16, 1.66), (.13, 2.3), (.42, 2.48), (.46, 2.56), (.38, 2.56), (0, 2.5)], seg=32, sharp=35)
    b.sphere("gold", .15, (0, 2.72, 0), seg=24)
    for k in range(8):
        a = k * PI / 4; d = np.array((math.cos(a), 0, math.sin(a)))
        b.tube("waterjet", [d * 1.18 + (0, 1.8, 0), d * 1.55 + (0, 1.86, 0), d * 1.85 + (0, 1.45, 0), d * 2.0 + (0, .55, 0)], [.028, .022, .016, .03], seg=8)
    b.save("fountain")

def busstop():
    b = Builder(); c = "metal_37474f"
    for x in (-1.6, 1.6):
        for z in (-.6, .6):
            b.box(c, (.09, 2.5, .09), (x, 1.25, z), bevel=.015)
    b.box(c, (3.6, .12, 1.7), (0, 2.56, .05), bevel=.04)
    b.box("paint_2e7d32", (3.64, .18, .06), (0, 2.56, .92), bevel=.02)
    for x0, x1 in ((-1.55, -.02), (.02, 1.55)):
        b.box("glass", (x1 - x0, 1.8, .025), ((x0 + x1) / 2, 1.25, -.6), bevel=.004)
    b.box("glass", (.025, 1.8, 1.1), (-1.6, 1.25, 0), bevel=.004)
    b.box("wood_a0673a", (2.6, .07, .4), (0, .5, -.3), bevel=.02)
    for x in (-1.0, 1.0):
        b.box(c, (.08, .48, .3), (x, .24, -.3), bevel=.015)
    b.box("paint_0d47a1", (.6, .6, .06), (2.1, 2.35, .5), bevel=.02)
    b.cyl(c, .04, 2.1, (2.1, 1.05, .5), seg=10)
    b.text("paint_f7f2e4", "A", .4, (2.1, 2.35, .545), depth=.02)
    b.text("paint_f7f2e4", "DAYANACAQ", .14, (0, 2.56, .955), depth=.01)
    b.save("busstop")

def fence():
    """2 m picket segment along X, centred"""
    b = Builder()
    for x in (-1.0, 1.0):
        b.box("wood_e8e2d2", (.11, 1.0, .11), (x, .5, 0), bevel=.02)
    for y in (.28, .7):
        b.box("wood_e8e2d2", (2.0, .08, .05), (0, y, -.02), bevel=.012)
    for i in range(10):
        x = -.9 + i * .2
        b.box("wood_f2eee2", (.1, .84, .03), (x, .47, .025), bevel=.008)
        b.poly("wood_f2eee2", [(x - .05, .89, .04), (x + .05, .89, .04), (x, .97, .025), (x - .05, .89, .01), (x + .05, .89, .01)],
               [(0, 1, 2), (1, 4, 2), (4, 3, 2), (3, 0, 2)])
    b.save("fence")

def cafeset():
    b = Builder()
    b.cyl("metal_2c3438", .34, .04, (0, .02, 0), seg=28)
    b.cyl("metal_2c3438", .045, .76, (0, .4, 0), seg=14)
    b.cyl("stone", .58, .05, (0, .8, 0), seg=48)
    b.cyl("metal_8a9096", .025, 1.6, (0, 1.6, 0), seg=10)
    for i in range(10):
        a, c = i * 2 * PI / 10, (i + 1) * 2 * PI / 10
        col = "fabric_c62828" if i % 2 else "fabric_efeae0"
        rows = []
        for t in np.linspace(.02, 1, 7):
            r = 1.35 * t; y = 2.45 - .5 * t ** 1.6
            rows.append([(r * math.cos(x), y - .06 * t * math.sin(PI * (x - a) / (c - a)), r * math.sin(x)) for x in np.linspace(c, a, 5)])
        P = np.array(rows)
        b.grid(col, P); b.grid(col, P - (0, .015, 0), flip=True)
    b.sphere("metal_8a9096", .05, (0, 2.48, 0), seg=12)
    for s in (-1, 1):
        with b.at((s * .95, 0, 0), (0, -s * PI / 2, 0)):
            b.box("wood_a0673a", (.48, .05, .46), (0, .48, 0), bevel=.022, seg=2)
            for x in (-.2, .2):
                for z in (-.19, .19):
                    b.tube("metal_2c3438", [(x * 1.1, 0, z * 1.12), (x, .46, z)], .022, seg=8)
                b.tube("metal_2c3438", [(x, .46, -.19), (x, .95, -.27)], .022, seg=8)
            for y, z in ((.72, -.232), (.9, -.262)):
                b.box("wood_a0673a", (.46, .1, .03), (0, y, z), r=(-.16, 0, 0), bevel=.012)
    b.cyl("paint_f7f2e4", .06, .09, (.25, .87, .1), seg=16)
    b.cyl("paint_c4281c", .04, .14, (-.2, .9, -.12), seg=14)
    b.save("cafeset")

def beachset():
    b = Builder()
    for x in (-.45, .45):
        for z in (-.8, .55):
            b.box("wood_d8b483", (.07, .34, .07), (x, .17, z), bevel=.015)
        b.box("wood_d8b483", (.08, .08, 1.9), (x, .34, -.05), bevel=.02)
    for i in range(10):
        b.box("wood_e0c090", (.92, .04, .12), (0, .39, -.35 + i * .13), bevel=.012)
    for i in range(6):
        b.box("wood_e0c090", (.92, .04, .12), (0, .43 + i * .1, -.43 - i * .085), r=(.86, 0, 0), bevel=.012)
    b.box("fabric_1e88e5", (.78, .05, 1.1), (0, .43, .25), bevel=.02, seg=2)
    b.tube("metal_c8ccd0", [(1.2, 0, -.4), (1.05, 2.3, -.4)], .03, seg=10)
    for i in range(12):
        a, c = i * 2 * PI / 12, (i + 1) * 2 * PI / 12
        col = ["fabric_ffca28", "fabric_f5f5f5", "fabric_e53935", "fabric_f5f5f5"][i % 4]
        rows = []
        for t in np.linspace(.02, 1, 8):
            r = 1.45 * t; y = 2.5 - .55 * t ** 1.8
            rows.append([(1.05 + r * math.cos(x), y - .08 * t * math.sin(PI * (x - a) / (c - a)), -.4 + r * math.sin(x)) for x in np.linspace(c, a, 5)])
        P = np.array(rows)
        b.grid(col, P); b.grid(col, P - (0, .015, 0), flip=True)
    b.sphere("glossy_e53935", .05, (1.05, 2.54, -.4), seg=12)
    b.save("beachset")

def wheel(b, x, y, z, radius=.54, width=.36):
    s = 1 if x > 0 else -1
    with b.at((x, y, z), (0, 0, -s * PI / 2)):  # local +Y points outwards
        h = width / 2
        b.lathe("rubber", [(.34, -h), (radius - .08, -h), (radius - .02, -h * .7), (radius, -h * .55), (radius, h * .55), (radius - .02, h * .7), (radius - .08, h), (.34, h)], seg=48, sharp=50)
        for g in (-.09, 0, .09):
            b.torus("frame_dark", radius + .001, .009, (0, g, 0), seg=48, sides=5)
        b.lathe("metal_c8ccd0", [(.35, h - .06), (.36, h + .01), (.3, h - .03), (.12, h - .06), (0, h - .02)], seg=40, sharp=40)
        b.cyl("metal_8a9096", .11, .08, (0, h - .01, 0), seg=24)
        for k in range(8):
            a = k * PI / 4
            b.cyl("metal_50555a", .024, .05, (.17 * math.cos(a), h - .02, .17 * math.sin(a)), seg=8)
            b.sphere("frame_dark", (.05, .015, .05), (.25 * math.cos(a + .39), h - .045, .25 * math.sin(a + .39)), seg=12)

def bus():
    """origin = centre of the 3 x 2.6 x 7 collision box, ground is at y = -1.7, front is +Z"""
    b = Builder()
    body, roof, dark = "paint_1f7a45", "paint_eceae4", "frame_dark"
    b.box(body, (2.96, .92, 7.0), (0, -.54, 0), bevel=.16, seg=4)
    b.box(roof, (2.96, .42, 7.0), (0, 1.14, 0), bevel=.2, seg=4)
    b.box("paint_f2b705", (2.99, .09, 6.75), (0, -.16, 0), bevel=.02)
    b.box(dark, (3.0, .2, 6.6), (0, -1.02, 0), bevel=.05)
    for s in (-1, 1):
        for z in (-3.35, -2.0, -.67, .66, 1.99, 3.32):
            b.box(body, (.12, 1.1, .14 if abs(z) < 3 else .28), (s * 1.41, .42, z), bevel=.03)
        b.box("glass", (.025, 1.0, 6.5), (s * 1.44, .43, 0), bevel=.004)
        for z in np.arange(-2.66, 2.7, 1.33):
            b.box("metal_c8ccd0", (.03, .04, 1.2), (s * 1.465, .68, z), bevel=.008)
    for z in (2.35, -.1):  # doors on the right-hand side
        for dz in (-.31, .31):
            b.box(dark, (.05, 2.02, .6), (-1.475, -.0, z + dz), bevel=.015)
            b.box("glass", (.02, 1.6, .46), (-1.51, .1, z + dz), bevel=.004)
            b.cyl("metal_c8ccd0", .018, .8, (-1.525, -.1, z + dz * .22), seg=8)
    for z, s in ((3.47, 1), (-3.47, -1)):
        b.box("glass", (2.6, 1.12, .05), (0, .42, z), bevel=.02)
        for x in (-1.36, 1.36):
            b.box(body, (.24, 1.14, .14), (x, .42, z - s * .03), bevel=.05)
        b.box(dark, (2.55, .34, .1), (0, 1.12, z + s * .02), bevel=.03)
        b.box("metal_50555a", (2.9, .26, .22), (0, -.92, z + s * .02), bevel=.09, seg=3)
        for x in (-1.05, 1.05):
            b.box(dark, (.55, .3, .06), (x, -.6, z + s * .04), bevel=.03)
            col = "emit_fff4d0" if s > 0 else "emit_ff2414"
            b.sphere(col, (.1, .1, .035), (x - .11, -.6, z + s * .075), seg=20)
            b.sphere("emit_ffa000", (.075, .075, .03), (x + .12, -.6, z + s * .072), seg=16)
        b.box("paint_f7f2e4", (.7, .18, .03), (0, -.62, z + s * .045), bevel=.01)
    b.text("frame_dark", "99-BD-001", .11, (0, -.62, 3.535), depth=.008)
    b.text("frame_dark", "99-BD-001", .11, (0, -.62, -3.535), r=(0, PI, 0), depth=.008)
    b.text("emit_ffb300", "1  MƏRKƏZ", .22, (0, 1.12, 3.555), depth=.012, max_width=2.3)
    for x in (-.55, .55):
        b.tube(dark, [(x, -.06, 3.52), (x * .2, .55, 3.52)], .014, seg=6)
    for s in (-1, 1):
        b.tube(dark, [(s * 1.42, .86, 3.3), (s * 1.66, .92, 3.62), (s * 1.68, .7, 3.66)], .028, seg=8)
        b.box(dark, (.12, .42, .2), (s * 1.69, .52, 3.66), bevel=.05, seg=3)
        for z in (2.25, -2.25):
            wheel(b, s * 1.34, -1.16, z)
            b.lathe(dark, [(.6, -.14), (.68, -.02), (.68, .02)], (s * 1.37, -1.16, z), (0, 0, -s * PI / 2), seg=32, arc=(0, PI * 2))  # arch trim
        for y in (-.3, -.75):
            b.box(body, (.02, .03, 3.0), (s * 1.485, y, -.3), bevel=.004)
    # interior
    b.box("matte_55585c", (2.8, .06, 6.7), (0, -.06, 0), bevel=.01)
    b.box("matte_d8d4cc", (2.8, .05, 6.7), (0, .93, 0), bevel=.01)
    for z in np.arange(-2.7, 2.0, .9):
        for x in (-.95, .95):
            b.box("fabric_1e4fa0", (.75, .14, .5), (x, .08, z), bevel=.05, seg=2)
            b.box("fabric_1e4fa0", (.75, .6, .13), (x, .4, z - .24), r=(-.1, 0, 0), bevel=.05, seg=2)
        b.cyl("metal_f2b705", .022, 1.0, (.45, .44, z + .3), seg=8)
    for x in (-.7, .7):
        b.box("emit_e8f4ff", (.1, .02, 5.6), (x, .9, 0), bevel=.006)
    for z in (-1.8, .9):
        b.box(roof, (1.6, .22, 1.3), (0, 1.42, z), bevel=.08, seg=3)
        for i in range(8):
            b.box(dark, (1.2, .015, .05), (0, 1.535, z - .42 + i * .12), bevel=.004)
    b.save("bus")

for f in (crate, chair, door, post, trampoline, chute, tower, spinner, mover, conveyor, press, buoy, ramp, climbwall, deck, ball,
          lamp, bench, bin_, hydrant, trafficlight, bollard, planter, fountain, busstop, fence, cafeset, beachset, bus):
    f()
