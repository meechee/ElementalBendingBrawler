"""The few building blocks every sound in the game is made from. Nothing here
is recorded or downloaded: it is noise, sines and struck-stone modes."""
import zlib

import numpy as np

SR = 44100


def rng(*seed):
    """The same seed always gives the same sound, on every machine."""
    return np.random.default_rng(zlib.crc32(repr(seed).encode()))


def silence(seconds):
    return np.zeros(int(seconds * SR))


def t_of(seconds):
    return np.arange(int(seconds * SR)) / SR


def decay(seconds, half, attack=0.001):
    """Rises over `attack`, then halves every `half` seconds."""
    t = t_of(seconds)
    # The last sixth fades right out, so nothing stops with a click.
    ending = np.minimum(1.0, (seconds - t) / (seconds / 6.0))
    return np.minimum(1.0, t / max(attack, 1e-5)) * 0.5 ** (t / half) * ending


def band(x, low, high, soft=0.35):
    """Keep `low` to `high` hertz, with edges `soft` octaves-ish wide."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    lf = np.log2(np.maximum(f, 1.0))
    up = 1 / (1 + np.exp(-(lf - np.log2(max(low, 1.0))) / soft * 4)) if low > 0 else np.ones_like(f)
    down = 1 / (1 + np.exp((lf - np.log2(high)) / soft * 4))
    return np.fft.irfft(np.fft.rfft(x) * up * down, n)


def tilt(x, db_per_octave, pivot=1000.0):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = (np.maximum(f, 20.0) / pivot) ** (db_per_octave / 6.02)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def noise(r, seconds):
    return r.standard_normal(int(seconds * SR))


def thump(seconds, f_from, f_to, fall, half, drive=1.5):
    """A drum-like body: a sine whose pitch drops, pushed a little hard."""
    t = t_of(seconds)
    f = f_to + (f_from - f_to) * np.exp(-t / fall)
    return np.tanh(np.sin(2 * np.pi * np.cumsum(f) / SR) * drive) * decay(seconds, half, 0.0015)


def clack(r, seconds, size, bright=1.0):
    """One stone struck once. `size` 0 is a pebble, 1 a boulder: bigger ones
    ring lower and longer, and none of the partials are in tune."""
    t = t_of(seconds)
    base = 2600.0 * (0.055 ** size)
    out = np.zeros_like(t)
    for k in range(9):
        f = base * (1.0 + k * r.uniform(0.45, 0.8) + r.uniform(-0.1, 0.1))
        if f > 15000:
            break
        half = (0.006 + 0.032 * size) / (1.0 + 0.35 * k)
        out += np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * 0.5 ** (t / half) * bright ** k / (1 + 0.3 * k)
    tick = band(noise(r, seconds), 1500, 9000) * 0.5 ** (t / 0.0022)
    grit = band(noise(r, seconds), base * 0.8, base * 6 + 2000) * 0.5 ** (t / (0.008 + 0.03 * size))
    out = out / max(1e-9, np.abs(out).max()) * 0.8 + tick * 0.35 + grit * 0.45
    out *= np.minimum(1.0, t / 0.0006)
    return out / max(1e-9, np.abs(out).max())


def put(out, x, at, gain=1.0):
    i = int(at * SR)
    if i >= len(out):
        return
    n = min(len(x), len(out) - i)
    out[i:i + n] += x[:n] * gain


def debris(r, seconds, start, count, size=(0.0, 0.35), half=0.22, gain=1.0):
    """Pieces landing: many at first, then fewer and quieter."""
    out = silence(seconds)
    for _ in range(count):
        at = start + r.exponential(half * 1.4)
        if at > seconds - 0.05:
            continue
        loud = 0.5 ** ((at - start) / half) * r.uniform(0.3, 1.0)
        put(out, clack(r, 0.12, r.uniform(*size), 0.9), at, loud * gain)
        if r.random() < 0.5:
            put(out, clack(r, 0.08, r.uniform(*size) * 0.8, 0.9), at + r.uniform(0.03, 0.09), loud * gain * 0.4)
    return out


def grind(r, seconds, low, high, rate, shape):
    """Stone dragged over stone: a rough rumble made of many small catches."""
    n = int(seconds * SR)
    pulses = np.zeros(n)
    k = r.poisson(rate * seconds)
    pulses[r.integers(0, n, k)] = r.exponential(1.0, k) * r.choice([-1, 1], k)
    body = band(pulses, low, high) * 6.0
    body = body / max(1e-9, np.std(body))
    rough = band(noise(r, seconds), low, high)
    rough = rough / max(1e-9, np.std(rough))
    slow = np.abs(band(noise(r, seconds), 4, 28, 0.6))
    slow = 0.35 + slow / max(1e-9, slow.max())
    return np.tanh((body * 0.7 + rough * 0.5) * slow * 0.6) * shape(np.linspace(0, 1, n))


def whoosh(r, seconds, f_from, f_to, peak=0.4, wide=1.0):
    """Something passing through air: a band of noise that sweeps."""
    n = int(seconds * SR)
    u = np.linspace(0, 1, n)
    x = noise(r, seconds)
    out = np.zeros(n)
    steps = 10
    centres = np.geomspace(min(f_from, f_to) * 0.7, max(f_from, f_to) * 1.4, steps)
    now = f_from * (f_to / f_from) ** u
    for c in centres:
        near = np.exp(-(np.log2(now / c) / (0.55 * wide)) ** 2)
        out += band(x, c * 0.75, c * 1.33) * near
    shape = np.where(u < peak, np.sin(u / peak * np.pi / 2) ** 2, np.cos((u - peak) / (1 - peak) * np.pi / 2) ** 2)
    out *= shape
    return out / max(1e-9, np.abs(out).max())


def bubbles(r, seconds, count, low, high, size=(0.015, 0.05), when=(0.0, 0.7)):
    """Water closing over air: many short blips that slide up in pitch."""
    out = silence(seconds)
    for _ in range(count):
        d = r.uniform(*size)
        tt = t_of(d)
        f = r.uniform(low, high) * (1 + tt / d * r.uniform(0.2, 1.0))
        put(out, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(tt / d * np.pi) ** 2, r.uniform(*when) * seconds, r.uniform(0.3, 1.0))
    return out / max(1e-9, np.abs(out).max())


def slap(r, seconds, low=250, high=5200, half=0.03):
    """A sheet of water hitting something: a dull smack and its spray."""
    x = band(noise(r, seconds), low, high) * decay(seconds, half, 0.002)
    spray = band(noise(r, seconds), 2600, 11000) * decay(seconds, half * 2.6, 0.012)
    return x / max(1e-9, np.abs(x).max()) + spray / max(1e-9, np.abs(spray).max()) * 0.35


def roar(r, seconds, low, high, flutter, shape):
    """Fire: a low rush that gutters `flutter` times a second or so, with a
    crackle over it."""
    n = int(seconds * SR)
    u = np.linspace(0, 1, n)
    slow = np.abs(band(noise(r, seconds), flutter * 0.4, flutter * 1.8, 0.6))
    slow = 0.45 + slow / max(1e-9, slow.max())
    x = band(noise(r, seconds), low, high) * slow
    pops = np.zeros(n)
    k = r.poisson(46 * seconds)
    pops[r.integers(0, n, k)] = r.exponential(1.0, k)
    pops = band(pops, 1800, 9000)
    x = x / max(1e-9, np.std(x)) * 0.33 + pops / max(1e-9, np.abs(pops).max()) * 0.45
    return np.tanh(x * 1.3) * shape(u)


def whistle(r, seconds, f_from, f_to, width=0.06, peak=0.4):
    """Air made to sing by an edge: noise held in a narrow, moving band, with
    a breath of tone in the middle of it."""
    n = int(seconds * SR)
    u = np.linspace(0, 1, n)
    f = f_from * (f_to / f_from) ** u
    phase = 2 * np.pi * np.cumsum(f * (1 + 0.012 * np.sin(2 * np.pi * 6.5 * u * seconds))) / SR
    wander = band(noise(r, seconds), 2, f_from * width + 20, 0.5)
    other = band(noise(r, seconds), 2, f_from * width + 20, 0.5)
    x = np.cos(phase) * wander + np.sin(phase) * other
    shape = np.where(u < peak, np.sin(u / peak * np.pi / 2) ** 2, np.cos((u - peak) / (1 - peak) * np.pi / 2) ** 2)
    x = x * shape
    return x / max(1e-9, np.abs(x).max())


def room(x, r, seconds=0.5, half=0.09, wet=0.18, low=250, high=4500, stereo=False):
    """The stone bowl of the arena answering."""
    n = int(seconds * SR)
    t = np.arange(n) / SR

    def tail(rr):
        ir = band(rr.standard_normal(n), low, high) * 0.5 ** (t / half)
        ir[: int(0.012 * SR)] = 0
        ir /= np.sqrt((ir ** 2).sum())
        m = len(x) + n
        return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)

    dry = np.concatenate([x, np.zeros(n)])
    if stereo:
        return np.stack([dry + tail(r) * wet, dry + tail(r) * wet])
    return dry + tail(r) * wet


def finish(x, peak=0.89, drive=0.0, fade=0.012):
    """Trim the quiet end, soften the edges, set the level."""
    x = np.asarray(x, dtype=float)
    mono = x if x.ndim == 1 else np.abs(x).max(axis=0)
    mono = mono - mono.mean() if x.ndim == 1 else mono
    if x.ndim == 1:
        x = x - x.mean()
    if drive > 0:
        x = np.tanh(x / max(1e-9, np.abs(x).max()) * (1 + drive))
    top = np.abs(x).max()
    loud = np.nonzero(np.abs(mono) > np.abs(mono).max() * 0.0012)[0]
    end = min(x.shape[-1], int(loud[-1]) + int(fade * SR) + 1)
    x = x[..., :end].copy()
    k = int(fade * SR)
    x[..., -k:] *= np.linspace(1, 0, k)
    first = int(0.0008 * SR)
    x[..., :first] *= np.linspace(0, 1, first)
    return x / max(1e-9, top) * peak
