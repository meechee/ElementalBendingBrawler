"""Makes every sound effect in the game as WAV files, from code alone.

    python3 tools/sound/build_sounds.py <out_dir>
    godot --headless --path . -s tools/sound/pack_sounds.gd -- <out_dir>

Needs numpy. The second command packs them into game/audio/bank/. Each name
ends in _1, _2 and so on for the takes the game picks between."""
import os
import sys
import wave

import numpy as np

from synth import (SR, band, clack, debris, decay, finish, grind, noise, put, rng, room, silence, t_of, thump, tilt,
                   whoosh)

SOUNDS = {}


def takes(name, count):
    def keep(make):
        SOUNDS[name] = (make, count)
        return make
    return keep


# --- blows ------------------------------------------------------------------

@takes("hit_light", 4)
def hit_light(r):
    x = silence(0.32)
    put(x, thump(0.16, r.uniform(210, 250), 85, 0.018, 0.028), 0, 0.9)
    put(x, clack(r, 0.12, r.uniform(0.28, 0.42)), 0.001, 0.7)
    put(x, band(noise(r, 0.05), 700, 5200) * decay(0.05, 0.006), 0, 0.12)
    put(x, debris(r, 0.3, 0.02, 4, (0.0, 0.2), 0.05), 0, 0.22)
    return room(x, r, 0.25, 0.05, 0.12)


@takes("hit_heavy", 3)
def hit_heavy(r):
    x = silence(0.75)
    put(x, thump(0.45, r.uniform(165, 190), 48, 0.03, 0.075, 2.6), 0, 1.0)
    put(x, clack(r, 0.3, r.uniform(0.6, 0.72)), 0.002, 0.75)
    put(x, clack(r, 0.2, r.uniform(0.35, 0.5)), 0.013, 0.5)
    put(x, band(noise(r, 0.12), 300, 6500) * decay(0.12, 0.014), 0, 0.3)
    put(x, debris(r, 0.7, 0.04, 14, (0.05, 0.4), 0.11), 0, 0.35)
    return room(x, r, 0.4, 0.08, 0.2)


@takes("hit_big", 2)
def hit_big(r):
    x = silence(1.7)
    put(x, thump(1.0, 150, 34, 0.05, 0.2, 3.4), 0, 1.0)
    put(x, thump(0.3, 320, 90, 0.02, 0.05, 2.0), 0, 0.5)
    for k in range(4):
        put(x, clack(r, 0.4, r.uniform(0.55, 0.95)), k * r.uniform(0.008, 0.02), 0.6)
    put(x, band(noise(r, 0.4), 200, 7000) * decay(0.4, 0.045), 0, 0.35)
    put(x, grind(r, 0.9, 60, 900, 300, lambda u: (1 - u) ** 2.4), 0.03, 0.28)
    put(x, debris(r, 1.7, 0.08, 34, (0.0, 0.5), 0.28), 0, 0.4)
    return room(x, r, 0.9, 0.16, 0.3)


@takes("guard", 3)
def guard(r):
    x = silence(0.3)
    put(x, clack(r, 0.22, r.uniform(0.62, 0.74), 0.8), 0, 0.9)
    put(x, thump(0.15, 170, 95, 0.02, 0.03), 0, 0.5)
    return room(x, r, 0.22, 0.05, 0.12)


@takes("perfect_guard", 2)
def perfect_guard(r):
    # A struck lithophone: clear, high and a little long, so it is known at once.
    t = t_of(1.1)
    f = r.uniform(1010, 1040)
    ring = sum(a * np.sin(2 * np.pi * f * m * t + p) * 0.5 ** (t / h)
               for m, a, h, p in ((1.0, 1.0, 0.16, 0), (1.502, 0.55, 0.12, 1), (2.76, 0.5, 0.075, 2), (5.4, 0.22, 0.03, 0.5)))
    x = ring * np.minimum(1, t / 0.0008) * 0.6
    put(x, clack(r, 0.2, 0.4), 0, 0.6)
    put(x, thump(0.2, 220, 110, 0.02, 0.04), 0, 0.5)
    return room(x, r, 0.8, 0.17, 0.35, 500, 9000)


@takes("guard_break", 2)
def guard_break(r):
    x = silence(1.0)
    put(x, thump(0.5, 200, 55, 0.03, 0.09, 2.4), 0, 0.8)
    for k in range(6):
        put(x, clack(r, 0.25, r.uniform(0.3, 0.8)), k * r.uniform(0.012, 0.03), 0.75)
    put(x, band(noise(r, 0.2), 900, 9000) * decay(0.2, 0.02), 0, 0.4)
    put(x, debris(r, 1.0, 0.07, 26, (0.0, 0.4), 0.16), 0, 0.5)
    return room(x, r, 0.5, 0.1, 0.22)


@takes("slam", 2)
def slam(r):
    x = silence(1.2)
    put(x, thump(0.6, 130, 40, 0.035, 0.12, 2.8), 0, 1.0)
    put(x, band(noise(r, 0.2), 120, 1800) * decay(0.2, 0.03), 0, 0.7)
    put(x, clack(r, 0.4, 0.9), 0.004, 0.5)
    put(x, debris(r, 1.2, 0.09, 22, (0.0, 0.4), 0.2), 0, 0.4)
    return room(x, r, 0.6, 0.12, 0.28)


# --- the Stonewright's moves --------------------------------------------------

@takes("throw", 4)
def throw(r):
    x = silence(0.34)
    put(x, whoosh(r, 0.24, r.uniform(500, 640), r.uniform(1500, 1900), 0.35), 0, 0.7)
    put(x, clack(r, 0.08, r.uniform(0.15, 0.3)), 0.012, 0.45)
    put(x, grind(r, 0.1, 500, 5000, 900, lambda u: np.sin(u * np.pi)), 0, 0.12)
    return x


@takes("stomp", 3)
def stomp(r):
    x = silence(0.6)
    put(x, thump(0.4, r.uniform(115, 130), 44, 0.03, 0.08, 2.4), 0, 1.0)
    put(x, band(noise(r, 0.12), 90, 1800) * decay(0.12, 0.018), 0, 0.7)
    put(x, clack(r, 0.3, r.uniform(0.7, 0.8)), 0.002, 0.45)
    put(x, debris(r, 0.55, 0.02, 9, (0.0, 0.25), 0.09), 0, 0.25)
    return room(x, r, 0.35, 0.07, 0.18)


@takes("rock_rise", 2)
def rock_rise(r):
    x = silence(0.95)
    put(x, grind(r, 0.42, 70, 1500, 420, lambda u: np.minimum(1, u * 6) * (1 - u) ** 0.6), 0, 0.75)
    put(x, thump(0.5, 95, 42, 0.05, 0.12, 2.0), 0, 0.7)
    put(x, clack(r, 0.35, 0.92), 0.25, 0.8)
    put(x, debris(r, 0.95, 0.12, 22, (0.0, 0.35), 0.18), 0, 0.4)
    return room(x, r, 0.4, 0.08, 0.18)


@takes("rock_send", 2)
def rock_send(r):
    x = silence(0.9)
    put(x, clack(r, 0.35, 0.85), 0, 0.9)
    put(x, thump(0.4, 180, 60, 0.03, 0.08, 2.2), 0, 0.8)
    put(x, whoosh(r, 0.7, 210, 620, 0.22, 1.3), 0.02, 0.75)
    put(x, grind(r, 0.4, 100, 1800, 300, lambda u: (1 - u) ** 1.5), 0, 0.35)
    return room(x, r, 0.35, 0.07, 0.14)


@takes("lintel", 2)
def lintel(r):
    # The slab drives up out of the floor and stops dead.
    x = silence(1.3)
    put(x, grind(r, 0.3, 60, 1600, 520, lambda u: u ** 0.5 * (1 - u) ** 0.25), 0, 0.8)
    put(x, thump(0.8, 120, 36, 0.05, 0.16, 3.0), 0.02, 1.0)
    for k in range(4):
        put(x, clack(r, 0.4, r.uniform(0.6, 1.0)), 0.05 + k * r.uniform(0.02, 0.045), 0.7)
    put(x, debris(r, 1.3, 0.15, 32, (0.0, 0.45), 0.22), 0, 0.45)
    return room(x, r, 0.6, 0.11, 0.22)


@takes("terrace", 2)
def terrace(r):
    x = silence(0.55)
    put(x, grind(r, 0.2, 120, 2600, 700, lambda u: np.sin(u * np.pi) ** 0.6), 0, 0.7)
    put(x, clack(r, 0.3, 0.75), 0.09, 0.85)
    put(x, thump(0.3, 140, 60, 0.03, 0.06, 1.8), 0.08, 0.7)
    return room(x, r, 0.3, 0.06, 0.15)


@takes("swell", 2)
def swell(r):
    # Paving lifting and falling flat again, slab after slab.
    x = silence(0.8)
    put(x, grind(r, 0.55, 45, 700, 260, lambda u: np.sin(np.minimum(1, u * 1.6) * np.pi / 2) * (1 - u)), 0, 0.8)
    for k in range(8):
        put(x, clack(r, 0.2, r.uniform(0.55, 0.85)), 0.02 + k * 0.045 + r.uniform(0, 0.012), 0.5 * (1 - k / 10))
    put(x, whoosh(r, 0.5, 200, 520, 0.3, 1.2), 0, 0.4)
    return room(x, r, 0.3, 0.06, 0.14)


@takes("quarry_call", 1)
def quarry_call(r):
    # The signature gathering: the floor hums and climbs.
    t = t_of(0.67)
    u = t / 0.67
    f = 38 + 40 * u ** 1.6
    hum = np.tanh(np.sin(2 * np.pi * np.cumsum(f) / SR) * 2.5) * u ** 1.2 * np.minimum(1, (1 - u) * 14)
    x = hum * 0.8
    put(x, grind(r, 0.67, 60, 2200, 420, lambda v: v ** 1.8 * np.minimum(1, (1 - v) * 14)), 0, 0.7)
    put(x, debris(r, 0.66, 0.1, 18, (0.0, 0.3), 0.3), 0, 0.25)
    return x


@takes("quarry_ring", 3)
def quarry_ring(r):
    x = silence(1.6)
    put(x, thump(1.1, 135, 32, 0.06, 0.2, 3.2), 0, 1.0)
    for k in range(9):
        put(x, clack(r, 0.4, r.uniform(0.5, 1.0)), k * r.uniform(0.012, 0.03), 0.6)
    put(x, grind(r, 0.7, 60, 1500, 420, lambda u: np.minimum(1, u * 12) * (1 - u) ** 1.6), 0, 0.5)
    put(x, debris(r, 1.6, 0.12, 40, (0.0, 0.45), 0.3), 0, 0.45)
    return room(x, r, 0.8, 0.15, 0.28)


@takes("stone_hit", 3)
def stone_hit(r):
    x = silence(0.35)
    put(x, clack(r, 0.25, r.uniform(0.5, 0.7)), 0, 1.0)
    put(x, clack(r, 0.1, r.uniform(0.15, 0.3)), 0.004, 0.5)
    put(x, debris(r, 0.33, 0.02, 6, (0.0, 0.2), 0.06), 0, 0.3)
    return room(x, r, 0.25, 0.05, 0.12)


@takes("stone_crack", 3)
def stone_crack(r):
    x = silence(0.5)
    for k in range(5):
        put(x, clack(r, 0.18, r.uniform(0.2, 0.6)), r.uniform(0, 0.05) * k, 0.8)
    put(x, band(noise(r, 0.08), 1500, 10000) * decay(0.08, 0.008), 0, 0.5)
    put(x, debris(r, 0.5, 0.05, 10, (0.0, 0.25), 0.1), 0, 0.35)
    return room(x, r, 0.3, 0.06, 0.15)


@takes("stone_break", 3)
def stone_break(r):
    x = silence(1.5)
    put(x, thump(0.6, 110, 42, 0.04, 0.11, 2.4), 0, 0.7)
    for k in range(9):
        put(x, clack(r, 0.35, r.uniform(0.4, 0.95)), k * r.uniform(0.02, 0.045), 0.75)
    put(x, grind(r, 0.6, 90, 2600, 420, lambda u: np.minimum(1, u * 20) * (1 - u) ** 1.8), 0, 0.55)
    put(x, debris(r, 1.5, 0.1, 44, (0.0, 0.5), 0.26), 0, 0.6)
    return room(x, r, 0.6, 0.11, 0.2)


# --- feet and bodies ----------------------------------------------------------

@takes("step", 6)
def step(r):
    x = silence(0.16)
    put(x, thump(0.08, r.uniform(120, 160), 70, 0.012, 0.014), 0, 0.6)
    put(x, band(noise(r, 0.1), 350, r.uniform(2200, 3200)) * decay(0.1, 0.012, 0.004), 0, 0.5)
    put(x, band(noise(r, 0.07), 2500, 8000) * decay(0.07, 0.012, 0.012), 0.02, 0.10)
    return x


@takes("fall", 2)
def fall(r):
    x = silence(0.6)
    put(x, thump(0.35, 105, 45, 0.03, 0.06, 2.0), 0, 1.0)
    put(x, band(noise(r, 0.2), 150, 2400) * decay(0.2, 0.03, 0.003), 0, 0.9)
    put(x, thump(0.2, 120, 60, 0.02, 0.04), 0.13, 0.4)
    put(x, band(noise(r, 0.12), 250, 3000) * decay(0.12, 0.02, 0.003), 0.13, 0.5)
    put(x, band(noise(r, 0.25), 1200, 6000) * decay(0.25, 0.05, 0.02), 0.02, 0.12)
    return room(x, r, 0.3, 0.06, 0.12)


@takes("cloth", 3)
def cloth(r):
    return whoosh(r, 0.22, r.uniform(700, 900), r.uniform(1800, 2600), 0.4, 1.4)


# --- the other trades, simply -------------------------------------------------

@takes("water", 3)
def water(r):
    x = whoosh(r, 0.5, 500, 1700, 0.25, 1.6) * 0.8
    t = t_of(0.5)
    for _ in range(26):
        at = r.uniform(0, 0.38)
        d = r.uniform(0.02, 0.05)
        tt = t_of(d)
        f = r.uniform(500, 1500) * (1 + tt / d * r.uniform(0.3, 0.9))
        put(x, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(tt / d * np.pi), at, 0.16)
    return room(x[: len(t)], r, 0.25, 0.05, 0.12)


@takes("air", 3)
def air(r):
    return whoosh(r, 0.45, r.uniform(500, 700), r.uniform(2600, 3400), 0.3, 1.2)


@takes("fire", 3)
def fire(r):
    x = whoosh(r, 0.55, 260, 1100, 0.18, 1.8)
    flutter = 0.6 + 0.4 * np.abs(band(noise(r, 0.55), 12, 60, 0.6))[: len(x)] / 0.03
    x = x * np.clip(flutter, 0, 1.4)
    n = len(x)
    pops = np.zeros(n)
    pops[r.integers(0, n, 30)] = r.uniform(0.3, 1, 30)
    return x + band(pops, 1500, 9000) * 6


@takes("steam", 2)
def steam(r):
    x = band(noise(r, 1.4), 2200, 12000) * decay(1.4, 0.35, 0.05)
    return x + band(noise(r, 1.4), 400, 1200) * decay(1.4, 0.2, 0.03) * 0.5


# --- the crowd ----------------------------------------------------------------

def voices(r, seconds, count, pitch, vowel, shape, wobble=0.02):
    """Many people at once: buzzing sources through two mouth resonances,
    each a little early, late, high or low."""
    out = silence(seconds)
    n = len(out)
    t = np.arange(n) / SR
    f_axis = np.fft.rfftfreq(n, 1 / SR)
    groups = 6
    for g in range(groups):
        src = np.zeros(n)
        for _ in range(count // groups):
            f0 = pitch * r.choice([1.0, 1.0, 1.5, 1.8]) * r.uniform(0.82, 1.2)
            drift = np.interp(t, np.linspace(0, seconds, 9), r.normal(0, wobble * 2.5, 9))
            glide = np.interp(t, np.linspace(0, seconds, 5), shape["glide"])
            phase = np.cumsum(f0 * glide * (1 + drift)) / SR + r.random()
            buzz = 2 * (phase % 1.0) - 1
            late = r.uniform(0, shape["spread"])
            env = np.interp(t - late, np.array(shape["at"]) * seconds, shape["level"], left=0, right=0)
            env *= 0.7 + 0.3 * np.interp(t, np.linspace(0, seconds, int(seconds * 5) + 2), r.random(int(seconds * 5) + 2))
            src += buzz * env * r.uniform(0.4, 1.0)
        spec = np.fft.rfft(src)
        gain = np.zeros_like(f_axis)
        for f, w, a in vowel:
            fc = f * r.uniform(0.9, 1.12)
            gain += a * np.exp(-((f_axis - fc) / w) ** 2)
        gain += 0.03 * np.exp(-f_axis / 4000)
        out += np.fft.irfft(spec * gain, n)
    return out / max(1e-9, np.abs(out).max())


AH = ((720, 130, 1.0), (1180, 170, 0.6), (2600, 300, 0.16))
OH = ((430, 100, 1.0), (820, 130, 0.55), (2500, 300, 0.07))


@takes("crowd_cheer", 3)
def crowd_cheer(r):
    secs = 3.0
    shape = {"glide": [0.86, 1.08, 1.12, 1.02, 0.9], "spread": 0.28, "at": [0, 0.06, 0.3, 0.6, 1.0], "level": [0, 0.8, 1.0, 0.55, 0]}
    x = voices(r, secs, 60, 165, AH, shape)
    n = len(x)
    claps = silence(secs)
    for _ in range(240):
        at = r.uniform(0.15, secs - 0.3)
        put(claps, band(noise(r, 0.03), 700, 4200) * decay(0.03, 0.004), at, r.uniform(0.2, 1) * np.sin(at / secs * np.pi))
    x = x + claps[:n] / max(1e-9, np.abs(claps).max()) * 0.35 + band(noise(r, secs), 600, 3500)[:n] * np.sin(np.linspace(0, np.pi, n)) ** 1.5 * 0.05
    return room(x, r, 0.7, 0.16, 0.5, 250, 3800, stereo=True)


@takes("crowd_gasp", 2)
def crowd_gasp(r):
    shape = {"glide": [1.05, 1.12, 1.0, 0.86, 0.78], "spread": 0.12, "at": [0, 0.08, 0.35, 0.75, 1.0], "level": [0, 1.0, 0.8, 0.25, 0]}
    x = voices(r, 1.6, 48, 150, OH, shape)
    return room(x, r, 0.6, 0.15, 0.5, 200, 3200, stereo=True)


def loop(x, seconds, fold):
    """Fold the end over the start, so it runs round without a seam."""
    n, k = int(seconds * SR), int(fold * SR)
    y = x[..., :n].copy()
    u = np.linspace(0, 1, k)
    y[..., :k] = y[..., :k] * np.sqrt(u) + x[..., n:n + k] * np.sqrt(1 - u)
    return y


@takes("crowd_bed", 1)
def crowd_bed(r):
    # Talk that never becomes words, wind over the rim, and canvas.
    secs, fold = 14.0, 2.0
    total = secs + fold
    sides = []
    for side in range(2):
        rr = rng("bed", side)
        talk = silence(total)
        for v in range(3):
            shape = {"glide": rr.uniform(0.9, 1.1, 5), "spread": 0.5, "at": np.linspace(0, 1.05, 60), "level": rr.random(60) ** 1.5}
            put(talk, voices(rr, total, 24, 120 + 30 * v, (AH, OH, AH)[v], shape, 0.05), 0, 0.5)
        wind = band(noise(rr, total), 120, 520)
        wind *= 0.6 + 0.4 * np.interp(t_of(total), np.linspace(0, total, 14), rr.random(14))
        x = band(talk, 180, 2400) + wind / np.abs(wind).max() * 0.35
        sides.append(x)
    return loop(np.stack(sides), secs, fold)


# --- calls and menus ------------------------------------------------------------

@takes("gong", 1)
def gong(r):
    # A hung slab of stone struck with a wooden beam: the round begins.
    t = t_of(2.6)
    x = np.zeros_like(t)
    for m, a, h in ((1.0, 1.0, 0.7), (1.48, 0.7, 0.5), (2.09, 0.5, 0.38), (2.93, 0.35, 0.22), (4.2, 0.2, 0.12), (5.7, 0.14, 0.07)):
        x += a * np.sin(2 * np.pi * 146.8 * m * t * (1 + 0.0004 * np.sin(2 * np.pi * 3 * t)) + r.uniform(0, 6)) * 0.5 ** (t / h)
    x *= np.minimum(1, t / 0.002)
    x /= np.abs(x).max()
    put(x, thump(0.5, 180, 60, 0.03, 0.1, 2.0), 0, 0.7)
    put(x, clack(r, 0.3, 0.8), 0, 0.4)
    return room(x, r, 1.0, 0.25, 0.4, 100, 3000, stereo=True)


@takes("fight", 1)
def fight(r):
    x = silence(1.4)
    for at, g in ((0.0, 0.75), (0.13, 1.0)):
        put(x, thump(0.8, 150, 52, 0.045, 0.16, 2.6), at, g)
        put(x, clack(r, 0.3, 0.7), at, 0.7 * g)
    return room(x, r, 0.9, 0.2, 0.4, 100, 3500, stereo=True)


@takes("knockout", 1)
def knockout(r):
    x = silence(3.0)
    put(x, thump(2.0, 110, 30, 0.08, 0.45, 2.8), 0, 1.0)
    t = t_of(2.8)
    for m, a, h in ((1.0, 0.6, 0.9), (1.51, 0.4, 0.6), (2.2, 0.3, 0.4), (3.1, 0.15, 0.25)):
        put(x, a * np.sin(2 * np.pi * 73.4 * m * t) * 0.5 ** (t / h) * np.minimum(1, t / 0.004), 0, 0.9)
    put(x, band(noise(r, 1.4), 80, 1600) * decay(1.4, 0.2), 0, 0.5)
    for k in range(4):
        put(x, clack(r, 0.4, 0.6 + 0.1 * k), 0.012 * k, 0.5)
    return room(x, r, 1.2, 0.3, 0.45, 80, 2500, stereo=True)


def pluck(f, seconds, r, bright=0.5, half=None):
    """A plucked gut string: a burst going round a loop that dulls it."""
    n = int(seconds * SR)
    mix = 0.5 + 0.32 * bright
    # The averaging below holds the string up a little; tune for it.
    period = SR / f - (1 - mix)
    size = int(period)
    frac = period - size
    buf = r.uniform(-1, 1, size + 2)
    buf = band(np.tile(buf, 4), 60, 1500 + 7000 * bright)[: size + 2]
    out = np.zeros(n + size + 2)
    out[: size + 2] = buf
    keep = 0.5 ** (1 / (f * (half if half else 0.35)))
    # Block by block: every period depends only on the one before it.
    at = size + 2
    while at < len(out):
        m = min(size, len(out) - at)
        a = out[at - size: at - size + m]
        b = out[at - size - 1: at - size - 1 + m]
        c = out[at - size - 2: at - size - 2 + m]
        near = a * (1 - frac) + b * frac
        far = b * (1 - frac) + c * frac
        out[at: at + m] = keep * (mix * near + (1 - mix) * far)
        at += m
    out = out[:n]
    out *= np.minimum(1, np.arange(n) / (0.0015 * SR))
    return out / max(1e-9, np.abs(out).max())


@takes("win", 1)
def win(r):
    x = silence(3.6)
    for at, f in ((0.0, 146.83), (0.16, 220.0), (0.32, 293.66), (0.48, 349.23), (0.72, 440.0), (0.72, 293.66), (0.72, 146.83)):
        put(x, pluck(f, 2.6, r, 0.6, 0.7), at, 0.7)
    put(x, thump(0.9, 130, 48, 0.05, 0.18, 2.2), 0.72, 0.8)
    return room(x, r, 1.0, 0.25, 0.35, 150, 5000, stereo=True)


@takes("lose", 1)
def lose(r):
    x = silence(3.4)
    for at, f in ((0.0, 293.66), (0.26, 261.63), (0.52, 220.0), (0.9, 146.83), (0.9, 174.61)):
        put(x, pluck(f, 2.4, r, 0.35, 0.7), at, 0.7)
    put(x, thump(1.0, 90, 40, 0.05, 0.2, 1.8), 0.9, 0.6)
    return room(x, r, 1.0, 0.25, 0.35, 120, 3500, stereo=True)


@takes("ui_move", 3)
def ui_move(r):
    return clack(r, 0.05, r.uniform(0.1, 0.16), 0.8)


@takes("ui_tick", 2)
def ui_tick(r):
    return clack(r, 0.05, r.uniform(0.2, 0.26), 0.7)


@takes("ui_pick", 1)
def ui_pick(r):
    x = silence(0.4)
    put(x, clack(r, 0.2, 0.5), 0, 0.8)
    put(x, thump(0.2, 190, 90, 0.02, 0.04), 0, 0.7)
    put(x, pluck(293.66, 0.35, r, 0.6, 0.12), 0.01, 0.4)
    return room(x, r, 0.3, 0.06, 0.15)


@takes("ui_back", 1)
def ui_back(r):
    x = silence(0.3)
    put(x, clack(r, 0.15, 0.4), 0, 0.6)
    put(x, clack(r, 0.15, 0.55), 0.06, 0.8)
    return x


@takes("refused", 2)
def refused(r):
    x = silence(0.2)
    put(x, thump(0.12, 130, 80, 0.02, 0.02, 1.2), 0, 0.8)
    put(x, band(noise(r, 0.08), 200, 900) * decay(0.08, 0.012, 0.004), 0, 0.4)
    return x


@takes("last_seconds", 1)
def last_seconds(r):
    x = silence(0.3)
    put(x, clack(r, 0.2, 0.35), 0, 0.7)
    put(x, thump(0.2, 200, 120, 0.02, 0.03), 0, 0.6)
    return room(x, r, 0.3, 0.08, 0.2)


def write(path, x):
    x = np.atleast_2d(x)
    pcm = (np.clip(x.T, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[0])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main(out_dir, only=None):
    os.makedirs(out_dir, exist_ok=True)
    for name, (make, count) in SOUNDS.items():
        if only and name not in only:
            continue
        for take in range(1, count + 1):
            x = make(rng(name, take))
            x = x / np.abs(x).max() * 0.85 if name == "crowd_bed" else finish(x)
            write(os.path.join(out_dir, "%s_%d.wav" % (name, take)), x)


if __name__ == "__main__":
    main(sys.argv[1], set(sys.argv[2:]) or None)
