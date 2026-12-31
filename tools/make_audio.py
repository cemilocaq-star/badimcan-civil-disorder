#!/usr/bin/env python3
"""Synthesises the footstep, ambience and engine sounds in audio/world (our own, CC0).
Deterministic: running it again gives the same files. Needs numpy."""
import os, wave
import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio", "world")
rng = np.random.default_rng(4151)

def noise(n): return rng.standard_normal(n)

def band(x, low, high):
    """keep low..high Hz (FFT, so loops stay seamless)"""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    gain = 1 / (1 + (low / np.maximum(f, 1e-3)) ** 4) / (1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))

def save(name, x, peak=0.8):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def env(n, attack, decay):
    t = np.arange(n) / RATE
    return np.minimum(t / attack, 1) * np.exp(-t / decay)

def tone(freq, n): return np.sin(2 * np.pi * freq * np.arange(n) / RATE)

# ---------------------------------------------------------------- footsteps
# kind: (seconds, noise band, decay, thump Hz, thump level, grains)
STEPS = {
    "hard":   (0.14, (300, 3500), 0.022, 110, 0.7, 0),
    "stone":  (0.15, (700, 6000), 0.018, 160, 0.6, 0),
    "wood":   (0.18, (150, 1800), 0.030, 190, 1.2, 0),
    "tile":   (0.14, (1200, 8000), 0.012, 420, 0.5, 0),
    "carpet": (0.16, (80, 700), 0.035, 90, 0.8, 0),
    "grass":  (0.20, (900, 5500), 0.055, 80, 0.25, 40),
    "sand":   (0.24, (400, 2600), 0.075, 60, 0.2, 90),
    "water":  (0.30, (500, 4500), 0.090, 140, 0.3, 30),
}
def footsteps():
    for kind, (sec, (lo, hi), decay, thump, level, grains) in STEPS.items():
        for v in range(3):
            n = int(sec * RATE)
            x = band(noise(n), lo, hi) * env(n, 0.002, decay)
            x /= np.abs(x).max()
            x += level * tone(thump * (1 + 0.08 * (v - 1)), n) * env(n, 0.003, 0.025)
            for _ in range(grains):
                at = rng.integers(0, n - 80)
                x[at:at + 80] += noise(80) * env(80, 0.0005, 0.001) * rng.uniform(0.1, 0.5) * np.exp(-at / RATE / (decay * 2))
            save(f"step_{kind}{v}", x * env(n, 0.001, sec), 0.7)

# ---------------------------------------------------------------- loops
def wobble(n, cycles, depth):
    """slow swell that returns to where it began"""
    t = np.arange(n) / n
    return 1 - depth + depth * (0.5 + 0.5 * np.sin(2 * np.pi * (cycles * t + rng.random())))

def stamp(x, at, sound):
    idx = (np.arange(len(sound)) + at) % len(x)     # wraps round, so the loop has no seam
    np.add.at(x, idx, sound)

def loops():
    n = 8 * RATE
    # traffic far off
    x = band(noise(n), 40, 260) * wobble(n, 2, 0.45) + 0.35 * band(noise(n), 300, 1400) * wobble(n, 3, 0.8)
    save("amb_city", x, 0.6)
    # surf
    x = band(noise(n), 90, 900) * (0.15 + wobble(n, 2, 1.0) ** 3) + 0.5 * band(noise(n), 900, 6000) * wobble(n, 2, 1.0) ** 6
    save("amb_sea", x, 0.7)
    # birds over leaves
    x = 0.05 * band(noise(n), 500, 4000) * wobble(n, 3, 0.6)
    for _ in range(16):
        at = rng.integers(0, n); base = rng.uniform(2200, 4600)
        for k in range(rng.integers(2, 5)):
            m = int(rng.uniform(0.05, 0.12) * RATE); t = np.arange(m) / RATE
            chirp = np.sin(2 * np.pi * (base * t + rng.uniform(-6000, 9000) * t * t))
            stamp(x, at + k * int(0.11 * RATE), chirp * np.sin(np.pi * np.arange(m) / m) ** 2 * rng.uniform(0.1, 0.4))
    save("amb_birds", x, 0.55)
    # crickets
    t = np.arange(n) / RATE
    x = 0.02 * band(noise(n), 100, 800)
    for freq, rate, phase in [(4300, 2.0, 0.0), (4800, 1.5, 0.3), (3900, 2.5, 0.6)]:
        gate = ((t * rate + phase) % 1.0 < 0.35) * (0.5 + 0.5 * np.sin(2 * np.pi * 32 * t))
        x += 0.12 * np.sin(2 * np.pi * freq * t) * gate
    save("amb_night", x, 0.4)
    # rain
    x = band(noise(n), 500, 9000)
    for _ in range(900):
        m = 90
        stamp(x, rng.integers(0, n), noise(m) * env(m, 0.0003, 0.0008) * rng.uniform(1, 5))
    save("amb_rain", x, 0.6)
    # many people talking somewhere else: babble of moving formants, no words
    x = np.zeros(n)
    for _ in range(150):
        m = int(rng.uniform(0.12, 0.35) * RATE); t = np.arange(m) / RATE
        pitch = rng.uniform(110, 290)
        voice = sum(np.sin(2 * np.pi * pitch * h * t) / h for h in range(1, 14))
        voice = band(voice, rng.uniform(250, 700), rng.uniform(900, 2400))
        stamp(x, rng.integers(0, n), voice * np.sin(np.pi * np.arange(m) / m) * rng.uniform(0.2, 1.0))
    save("amb_crowd", band(x, 200, 2200), 0.5)
    # pumps and sheds
    t = np.arange(n) / RATE
    x = 0.5 * np.sin(2 * np.pi * 50 * t) + 0.3 * np.sin(2 * np.pi * 100 * t) + 0.4 * band(noise(n), 60, 500) * wobble(n, 4, 0.5)
    for k in range(5):
        m = int(0.5 * RATE)
        clank = sum(tone(f, m) for f in (523, 1187, 2093)) * env(m, 0.001, 0.09)
        stamp(x, int((k * 1.6 + 0.3) * RATE), clank * rng.uniform(0.05, 0.2))
    save("amb_industry", x, 0.55)
    # inside a room
    x = band(noise(n), 40, 350) + 0.08 * np.sin(2 * np.pi * 100 * t)
    save("amb_room", x, 0.25)
    # a small engine; whole periods, so it loops cleanly
    n = 2 * RATE; t = np.arange(n) / RATE
    x = sum(np.sin(2 * np.pi * 45 * h * t + h) / h ** 0.8 for h in range(1, 12)) * (1 + 0.35 * np.sin(2 * np.pi * 22.5 * t))
    x += 1.2 * band(noise(n), 80, 1200)
    save("engine", x, 0.6)

def thunder():
    n = 4 * RATE
    x = band(noise(n), 25, 300) * env(n, 0.05, 1.2) * wobble(n, 7, 0.7) + band(noise(n), 300, 4000) * env(n, 0.005, 0.12)
    save("thunder", x * np.linspace(1, 0, n) ** 0.5, 0.9)

os.makedirs(OUT, exist_ok=True)
footsteps(); loops(); thunder()
print(len([f for f in os.listdir(OUT) if f.endswith(".wav")]), "files")
