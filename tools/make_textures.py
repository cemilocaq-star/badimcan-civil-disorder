# Tileable PBR textures (albedo / normal / roughness): python3 tools/make_textures.py
import numpy as np
from PIL import Image, ImageDraw
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures")
rng = np.random.default_rng(7)

def noise(n, beta=2.0, sx=1.0, sy=1.0):
    fx = np.fft.fftfreq(n)[None, :] * sx; fy = np.fft.fftfreq(n)[:, None] * sy
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) / f ** (beta / 2)).real
    a -= a.min(); return a / a.max()

def norm(a):
    lo, hi = np.percentile(a, [0.5, 99.5]); return np.clip((a - lo) / (hi - lo), 0, 1)

def cells(n, count, jitter=1.0):
    g = int(np.sqrt(count)); step = n / g
    py, px = np.mgrid[0:g, 0:g] * step + step / 2 + (rng.random((2, g, g)) - .5) * step * jitter
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    d1 = np.full((n, n), 1e9, np.float32); d2 = d1.copy(); ident = np.zeros((n, n), np.int32)
    for k, (cy, cx) in enumerate(zip(py.ravel(), px.ravel())):
        dx = np.abs(x - cx); dx = np.minimum(dx, n - dx)
        dy = np.abs(y - cy); dy = np.minimum(dy, n - dy)
        d = dx * dx + dy * dy
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d)); ident = np.where(closer, k, ident); d1 = np.minimum(d1, d)
    return np.sqrt(d1) / step, (np.sqrt(d2) - np.sqrt(d1)) / step, ident

def mix(a, b, t):
    a = np.array(a, np.float32); b = np.array(b, np.float32)
    return a + (b - a) * t[..., None]

def save(name, rgb):
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".jpg"), quality=90)

def gray(name, a):
    Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), "L").save(os.path.join(OUT, name + ".jpg"), quality=88)

def normal(name, h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    v = np.stack([-dx, dy, np.ones_like(h)], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    Image.fromarray((v * 127.5 + 127.5).astype(np.uint8)).save(os.path.join(OUT, name + "_n.jpg"), quality=93)

N = 1024
def brick():
    y, x = np.mgrid[0:N, 0:N]
    rows, cols = 16, 6
    rh, bw = N / rows, N / cols
    warp = (noise(N, 3.0) - .5) * 5
    yy = y + warp; xx = x + warp[::-1]
    r = np.floor(yy / rh).astype(int) % rows
    xs = xx + (r % 2) * bw / 2
    c = np.floor(xs / bw).astype(int) % cols
    ex = np.minimum(xs % bw, bw - xs % bw); ey = np.minimum(yy % rh, rh - yy % rh)
    edge = np.minimum(ex, ey)
    face = np.clip((edge - 3.5) / 4.0, 0, 1)
    tone = rng.random((rows, cols))[r, c]
    grain = norm(noise(N, 1.2)); blotch = norm(noise(N, 2.6))
    col = mix((128, 56, 40), (184, 92, 62), tone) * (0.8 + 0.4 * blotch[..., None]) * (0.85 + 0.3 * grain[..., None])
    mortar = mix((150, 142, 130), (192, 184, 170), grain)
    save("brick", mortar + (col - mortar) * face[..., None])
    normal("brick", face * 1.0 + grain * .16 + blotch * .2, 3.0)
    gray("brick_r", .95 - face * .15 - blotch * .08)

def plaster():
    a = norm(noise(N, 1.6)); b = norm(noise(N, 3.2)); streak = norm(noise(N, 2.4, 6.0, 1.0))
    v = 236 - 18 * b - 10 * a - 12 * np.clip(streak - .55, 0, 1) * 2
    save("plaster", np.stack([v, v, v * .99], -1))
    normal("plaster", a * .6 + norm(noise(N, .6)) * .25 + b * .4, 2.2)

def asphalt():
    d, gap, i = cells(512, 4900)
    tone = rng.random(5000)[i]
    stone = np.clip(1 - d * 1.5, 0, 1)
    big = norm(noise(512, 3.0))
    v = 46 + 62 * tone * stone + 16 * big + 14 * norm(noise(512, .8))
    crack_d, crack_gap, _ = cells(512, 16)
    crack = np.clip(1 - crack_gap * 90, 0, 1) * np.clip(norm(noise(512, 2.6)) * 3 - 1.7, 0, 1)
    v = v * (1 - .55 * crack)
    save("asphalt", np.stack([v, v, v * 1.04], -1))
    normal("asphalt", stone * .8 + norm(noise(512, 1.0)) * .4 - crack * 2, 1.6)
    gray("asphalt_r", .93 - .22 * stone * tone)

def paving():
    y, x = np.mgrid[0:N, 0:N]; s = N / 8
    r = (y // s).astype(int); xs = x + (r % 2) * s / 2
    c = (xs // s).astype(int) % 8
    edge = np.minimum(np.minimum(xs % s, s - xs % s), np.minimum(y % s, s - y % s))
    face = np.clip((edge - 2) / 6, 0, 1)
    tone = rng.random((8, 8))[r % 8, c]
    g = norm(noise(N, 1.0)); b = norm(noise(N, 2.8))
    col = mix((150, 146, 140), (188, 180, 168), tone) * (.84 + .2 * g[..., None] + .12 * b[..., None])
    joint = mix((78, 72, 64), (104, 96, 84), g)
    save("paving", joint + (col - joint) * face[..., None])
    normal("paving", face + g * .2 + b * .15, 2.6)
    gray("paving_r", .92 - face * .14 - b * .1)

def concrete():
    a = norm(noise(512, 2.8)); g = norm(noise(512, 1.0))
    d, _, _ = cells(512, 1600)
    pit = np.clip(1 - d * 5, 0, 1) * (rng.random((512, 512)) > .4)
    v = 176 + 32 * a + 16 * g - 60 * pit
    save("concrete", np.stack([v, v * .99, v * .96], -1))
    normal("concrete", g * .5 + a * .4 - pit, 2.0)

def wood():
    y, x = np.mgrid[0:N, 0:N]; pw = N / 6
    c = (x // pw).astype(int)
    off = rng.random(6)[c] * N
    wob = noise(N, 3.4)
    grain = norm(noise(N, 2.0, 28.0, 1.0))
    ring = .5 + .5 * np.sin((x + wob * 130) / 9.0 + grain * 7)
    tone = rng.random(6)[c]
    col = mix((126, 82, 46), (178, 128, 78), tone * .6 + grain * .4) * (.8 + .25 * ring[..., None])
    edge = np.minimum(x % pw, pw - x % pw)
    seam = np.clip((edge - 1) / 4, 0, 1)
    cut = np.clip((np.abs(((y + off) % (N / 1.5)) - 3) - 1) / 3, 0, 1)
    col = col * (.35 + .65 * (seam * cut))[..., None]
    save("wood", col)
    normal("wood", seam * cut + grain * .35 + ring * .08, 2.0)
    gray("wood_r", .72 - .18 * ring)

def grass():
    a = norm(noise(N, 2.4)); g = norm(noise(N, .9)); b = norm(noise(N, 3.2))
    col = mix((50, 74, 28), (100, 128, 46), a)
    col = col + (np.array((150, 134, 80)) - col) * np.clip(b * 2.4 - 1.5, 0, 1)[..., None] * .7
    col = col * (.66 + .66 * g[..., None])
    im = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(im)
    for _ in range(14000):
        px, py = rng.integers(0, N, 2); ang = rng.random() * 6.283; ln = rng.integers(5, 15)
        base = np.array(im.getpixel((int(px), int(py))), float)
        c = tuple(int(v) for v in np.clip(base * rng.uniform(.75, 1.55), 0, 255))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -20 < px + ox < N + 20 and -20 < py + oy < N + 20:
                    d.line([(px + ox, py + oy), (px + ox + np.cos(ang) * ln, py + oy + np.sin(ang) * ln)], fill=c, width=2)
    arr = np.asarray(im, np.float32)
    save("grass", arr)
    normal("grass", norm(arr[..., 1]) * .7 + a * .3, 2.0)

def sand():
    g = norm(noise(512, .4)); a = norm(noise(512, 2.8))
    y, x = np.mgrid[0:512, 0:512]
    rip = .5 + .5 * np.sin(y / 512 * 2 * np.pi * 14 + a * 9)
    col = mix((196, 170, 118), (232, 212, 164), a * .5 + rip * .2 + g * .3)
    col = col * (.88 + .24 * g[..., None])
    save("sand", col)
    normal("sand", rip * 1.2 + g * .35 + a, 1.5)

def rock():
    d, gap, i = cells(512, 36)
    a = norm(noise(512, 2.6)); g = norm(noise(512, 1.2))
    col = mix((92, 88, 82), (158, 150, 138), a * .7 + g * .3)
    col = col * (.75 + .25 * np.clip(gap * 6, 0, 1))[..., None]
    save("rock", col)
    normal("rock", a * 2 + g * .5 + np.clip(gap * 3, 0, 1), 2.4)

def bark():
    y, x = np.mgrid[0:512, 0:512]
    w = noise(512, 3.0); ridge = norm(noise(512, 2.2, 1.0, 7.0))
    f = np.abs(np.sin(x / 512 * np.pi * 16 + w * 14 + ridge * 4))
    g = norm(noise(512, 1.0))
    col = mix((46, 34, 24), (134, 108, 82), np.clip(f * .7 + g * .35, 0, 1))
    save("bark", col)
    normal("bark", f ** .6 * 1.4 + g * .5, 3.0)

def skin():
    # near-white detail map, tinted in Godot by albedo_color
    n = N
    streak = norm(noise(n, 2.2, 9.0, 1.0)); a = norm(noise(n, 3.0)); g = norm(noise(n, .8))
    d, _, i = cells(n, 2500)
    dot = np.clip(1 - d * 6.0, 0, 1) * (rng.random(2600)[i] > .45)
    v = 205 + 34 * streak + 16 * a + 8 * g + 60 * dot
    v = v * (.93 + .07 * a)
    save("skin", np.stack([v, v * (.97 + .03 * streak), v], -1))
    dp, _, _ = cells(n, 12100)
    pore = np.clip(1 - dp * 2.6, 0, 1)
    normal("skin", -pore * .5 + g * .12 + a * .5, 1.3)
    gray("skin_r", .24 + .12 * a + .1 * g + .25 * dot)

def calyx():
    y, x = np.mgrid[0:512, 0:512]
    a = norm(noise(512, 2.4)); g = norm(noise(512, 1.0)); fib = norm(noise(512, 2.0, 10.0, 1.0))
    col = mix((52, 82, 30), (116, 146, 56), a * .6 + fib * .4) * (.85 + .3 * g[..., None])
    save("calyx", col)
    normal("calyx", fib * 1.2 + g * .4, 1.8)

def fabric():
    y, x = np.mgrid[0:512, 0:512]
    w = np.sin(x * np.pi / 4) * np.sin(y * np.pi / 4)
    g = norm(noise(512, 1.2))
    normal("fabric", w * .5 + g * .4, 1.4)

def leaves():
    S = 1024
    im = Image.new("RGBA", (S, S), (60, 92, 34, 0)); d = ImageDraw.Draw(im)
    def leaf(cx, cy, ang, ln, shade):
        u = np.array([np.cos(ang), np.sin(ang)]); v = np.array([-u[1], u[0]])
        pts = []
        ts = np.linspace(0, 1, 14)
        for t in ts: pts.append(np.array([cx, cy]) + u * ln * t + v * ln * .27 * np.sin(np.pi * t) ** .85 * (1 - .25 * t))
        for t in ts[::-1]: pts.append(np.array([cx, cy]) + u * ln * t - v * ln * .27 * np.sin(np.pi * t) ** .85 * (1 - .25 * t))
        col = np.array([72, 112, 36]) * shade + rng.uniform(-9, 9, 3)
        d.polygon([tuple(p) for p in pts], fill=tuple(int(c) for c in np.clip(col, 0, 255)) + (255,))
        rib = tuple(int(c) for c in np.clip(col * 1.35, 0, 255)) + (255,)
        base = np.array([cx, cy])
        d.line([tuple(base), tuple(base + u * ln * .93)], fill=rib, width=3)
        for t in (.22, .4, .58, .74):
            for s in (-1, 1):
                d.line([tuple(base + u * ln * t), tuple(base + u * ln * (t + .16) + v * s * ln * .17)], fill=rib, width=1)
    c = S / 2
    for k in range(170):
        r = np.sqrt(rng.random()) * S * .36; t = rng.random() * 6.283
        px, py = c + np.cos(t) * r, c + np.sin(t) * r
        d.line([(c, c), (px, py)], fill=(78, 62, 40, 255), width=2) if k % 9 == 0 else None
        leaf(px, py, t + rng.uniform(-.9, .9), rng.uniform(80, 135), .6 + .65 * k / 170)
    im.save(os.path.join(OUT, "leaves.png"), optimize=True)

def water():
    h = norm(noise(512, 3.0)) * .7 + norm(noise(512, 2.2)) * .3
    normal("water", h, 14.0)

def clouds():
    a = noise(512, 3.1) * .75 + noise(512, 2.0) * .25
    gray("clouds", norm(a))

for f in (brick, plaster, asphalt, paving, concrete, wood, grass, sand, rock, bark, skin, calyx, fabric, leaves, water, clouds):
    f(); print(f.__name__, flush=True)
