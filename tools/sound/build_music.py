"""The fight's music, written and played by this file: 32 bars in D, 126
beats a minute, in four layers that run together so the game can bring them
in and out as a duel heats up.

    python3 tools/sound/build_music.py <out_dir>

low     frame drum, shaker and a plucked bass: always there
drums   big drums, stones and claps: while they fight
strings two plucked lutes, answering each other
lead    horns under a reed tune: the last round, and the title
"""
import os
import sys
import wave

import numpy as np

from build_sounds import pluck
from synth import SR, band, clack, decay, noise, rng, t_of, thump

BEAT = 21000          # samples: 126 beats a minute at 44100
BARS = 32
TOTAL = BEAT * 4 * BARS
TAIL = SR * 3
RATE = 31500          # what is kept: 15000 samples a beat, so loops stay exact

STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name):
    semis = STEP[name[0]] + (1 if "#" in name else 0) + 12 * (int(name[-1]) + 1)
    return 440.0 * 2 ** ((semis - 69) / 12)


CHORDS = {
    "Dm": ("D", "F", "A"), "C": ("C", "E", "G"), "F": ("F", "A", "C"), "G": ("G", "B", "D"), "A": ("A", "C#", "E"),
}
VERSE = ["Dm", "C", "Dm", "Dm", "F", "C", "G", "Dm"]
TURN = ["F", "C", "G", "Dm", "F", "C", "A", "A"]
LAST = ["Dm", "C", "Dm", "Dm", "F", "C", "A", "Dm"]
SONG = VERSE + VERSE + TURN + LAST

# (beat in the phrase, beats long, note)
TUNE_VERSE = [
    (0, 1.5, "D5"), (1.5, 0.5, "E5"), (2, 1, "F5"), (3, 1, "A5"),
    (4, 1.5, "G5"), (5.5, 0.5, "F5"), (6, 1, "E5"), (7, 1, "C5"),
    (8, 1, "D5"), (9, 0.5, "F5"), (9.5, 0.5, "E5"), (10, 1, "D5"), (11, 0.5, "C5"), (11.5, 0.5, "A4"),
    (12, 3, "D5"),
    (16, 1.5, "F5"), (17.5, 0.5, "G5"), (18, 1, "A5"), (19, 1, "C6"),
    (20, 1.5, "G5"), (21.5, 0.5, "A5"), (22, 1, "G5"), (23, 1, "E5"),
    (24, 1, "D5"), (25, 1, "G5"), (26, 1, "B5"), (27, 0.5, "A5"), (27.5, 0.5, "G5"),
    (28, 2, "A5"), (30, 1, "F5"), (31, 0.75, "D5"),
]
TUNE_TURN = [
    (0, 1.5, "A5"), (1.5, 0.5, "C6"), (2, 1, "A5"), (3, 1, "F5"),
    (4, 1.5, "G5"), (5.5, 0.5, "E5"), (6, 2, "C5"),
    (8, 1.5, "B4"), (9.5, 0.5, "D5"), (10, 1, "G5"), (11, 1, "B5"),
    (12, 3, "A5"),
    (16, 0.5, "F5"), (16.5, 0.5, "A5"), (17, 1, "C6"), (18, 1, "A5"), (19, 1, "F5"),
    (20, 0.5, "E5"), (20.5, 0.5, "G5"), (21, 1, "C6"), (22, 1, "G5"), (23, 1, "E5"),
    (24, 1.5, "C#5"), (25.5, 0.5, "E5"), (26, 2, "A5"),
    (28, 3.5, "A5"),
]
TUNE_LAST = [n for n in TUNE_VERSE if n[0] < 24] + [
    (24, 1, "E5"), (25, 1, "A5"), (26, 1, "C#6"), (27, 1, "E5"), (28, 3.2, "D5")]


def blank(sides=1):
    return np.zeros((sides, TOTAL + TAIL))


def place(out, x, beat, gain=1.0, pan=0.0, r=None):
    """`pan` -1 to 1. A player is never dead on the beat."""
    at = int(beat * BEAT) + (int(r.normal(0, 0.0035) * SR) if r is not None else 0)
    at = max(0, at)
    n = min(len(x), out.shape[1] - at)
    if out.shape[0] == 1:
        out[0, at:at + n] += x[:n] * gain
    else:
        a = (pan + 1) * np.pi / 4
        out[0, at:at + n] += x[:n] * gain * np.cos(a) * 1.414
        out[1, at:at + n] += x[:n] * gain * np.sin(a) * 1.414


def hall(out, r, wet, half=0.32, low=200, high=5000):
    n = int(1.8 * SR)
    t = np.arange(n) / SR
    done = []
    for side in range(out.shape[0]):
        ir = band(r.standard_normal(n), low, high) * 0.5 ** (t / half)
        ir[: int(0.018 * SR)] = 0
        ir /= np.sqrt((ir ** 2).sum())
        m = out.shape[1] + n
        done.append(out[side] + np.fft.irfft(np.fft.rfft(out[side], m) * np.fft.rfft(ir, m), m)[: out.shape[1]] * wet)
    return np.stack(done)


def wrap(out):
    """What still rings at the end rings on over the beginning."""
    x = out[:, :TOTAL].copy()
    x[:, :TAIL] += out[:, TOTAL:TOTAL + TAIL]
    return x


def low():
    r = rng("low")
    out = blank()
    dum = [thump(0.5, 118 + k * 4, 74, 0.02, 0.075, 1.6) * 0.9 + np.pad(band(noise(r, 0.1), 200, 1800) * decay(0.1, 0.012), (0, int(0.5 * SR) - int(0.1 * SR))) * 0.35 for k in range(3)]
    tek = [band(noise(r, 0.09), 900, 5200) * decay(0.09, 0.011) + clack(r, 0.09, 0.3)[: int(0.09 * SR)] * 0.12 for _ in range(4)]
    shake = [band(noise(r, 0.06), 4500, 11000) * decay(0.06, 0.012, 0.012) for _ in range(4)]
    bass = {}
    for bar in range(BARS):
        chord = CHORDS[SONG[bar]]
        root = chord[0]
        for i, g in ((0, 1.0), (3, 0.72), (6, 0.85)):
            place(out, dum[(bar + i) % 3], bar * 4 + i / 2, 0.62 * g, r=r)
        for i in (1, 2, 4, 5, 7):
            place(out, tek[r.integers(4)], bar * 4 + i / 2, 0.16 * r.uniform(0.6, 1.0), r=r)
        for i in range(16):
            place(out, shake[r.integers(4)], bar * 4 + i / 4, (0.075 if i % 4 == 2 else 0.035) * r.uniform(0.7, 1.1), r=r)
        fifth = chord[2]
        line = [(0, root + "2", 1.0), (3, root + "2", 0.75), (6, fifth + ("2" if STEP[fifth[0]] > STEP[root[0]] else "3"), 0.85)]
        if bar % 2 == 1:
            line.append((7, root + "3", 0.6))
        for i, note, g in line:
            if note not in bass:
                f = hz(note)
                x = pluck(f, 1.2, rng("bass", note), 0.28, 0.34)
                bass[note] = x + np.sin(2 * np.pi * f * t_of(1.2)) * decay(1.2, 0.22, 0.004) * 0.6
            place(out, bass[note], bar * 4 + i / 2, 0.42 * g, r=r)
    return wrap(hall(out, r, 0.16, 0.2))


def drums():
    r = rng("drums")
    out = blank()
    big = [thump(1.0, 128 + 6 * k, 50 + 2 * k, 0.045, 0.16, 2.4) for k in range(3)]
    for b in big:
        b[: int(0.12 * SR)] += band(noise(r, 0.12), 180, 2600) * decay(0.12, 0.014) * 0.5
    tom = [thump(0.5, 200 + 45 * k, 105 + 24 * k, 0.03, 0.08, 1.8) for k in range(3)]
    stone = [clack(r, 0.16, s) for s in (0.36, 0.42, 0.5, 0.56)]
    clap = []
    for _ in range(3):
        x = np.zeros(int(0.2 * SR))
        for k in range(3):
            c = band(noise(r, 0.1), 800, 5200) * decay(0.1, 0.012 if k < 2 else 0.028)
            a = int(k * 0.011 * SR)
            x[a:a + len(c)] += c[: len(x) - a]
        clap.append(x / np.abs(x).max())
    slab = clack(r, 0.5, 1.0) * 0.7 + thump(0.5, 100, 40, 0.04, 0.12, 2.0)
    for bar in range(BARS):
        at = bar * 4
        phrase = bar % 8
        for i, g in ((0, 1.0), (3, 0.8), (6, 0.9)) if bar % 2 == 0 else ((0, 1.0), (3, 0.8), (5, 0.6), (6, 0.9)):
            place(out, big[r.integers(3)], at + i / 2, 0.62 * g, r=r)
        for beat in (1, 3):
            place(out, clap[r.integers(3)], at + beat, 0.24, r=r)
        pattern = (0, 3, 6, 8, 11, 14) if bar % 2 == 0 else (0, 3, 6, 10, 12, 13, 14)
        for i in pattern:
            place(out, stone[r.integers(4)], at + i / 4, 0.15 * r.uniform(0.7, 1.0), r=r)
        if bar % 4 == 0:
            place(out, slab, at, 0.5, r=r)
        if phrase == 7 or phrase == 3:
            count = 8 if phrase == 7 else 4
            for i in range(count):
                place(out, tom[min(2, (count - 1 - i) * 3 // count)], at + 4 - (count - i) / 4, 0.36 * (0.55 + 0.45 * i / count), r=r)
    return wrap(hall(out, r, 0.22, 0.26))


def strings():
    r = rng("strings")
    out = blank(2)
    kept = {}

    def note(name, bright):
        key = (name, round(bright, 1))
        if key not in kept:
            f = hz(name)
            # Two strings a hair apart, as on a lute.
            kept[key] = pluck(f, 1.1, rng("lute", key, 0), bright, 0.2) + pluck(f * 1.0022, 1.1, rng("lute", key, 1), bright, 0.2) * 0.7
        return kept[key]

    def tones(chord):
        names = []
        for octave in (3, 4, 5):
            names += [n + str(octave) for n in chord]
        return sorted((n for n in names if hz("D3") <= hz(n) <= hz("A5")), key=hz)

    for bar in range(BARS):
        ladder = tones(CHORDS[SONG[bar]])
        at = bar * 4
        turn = 16 <= bar < 24
        up = [0, 2, 3, 2, 4, 3, 2, 1] if not turn else [2, 4, 5, 4, 3, 5, 4, 2]
        for i, k in enumerate(up):
            g = 1.0 if i in (0, 3, 6) else 0.62
            place(out, note(ladder[min(k, len(ladder) - 1)], 0.5), at + i / 2, 0.24 * g, -0.45, r)
        # The second lute answers off the beat, busier in the second half.
        reply = ((1.5, 4), (2.25, 5), (2.5, 4), (3.5, 3)) if bar % 2 == 0 else ((0.75, 5), (1.5, 6), (2.5, 5), (2.75, 4), (3.25, 3), (3.5, 4))
        for beat, k in reply:
            place(out, note(ladder[min(k, len(ladder) - 1)], 0.7), at + beat, 0.17, 0.5, r)
        if bar % 4 == 0:
            for k in range(4):
                place(out, note(ladder[k], 0.6), at + k * 0.03, 0.2, -0.1 + 0.1 * k, r)
    return wrap(hall(out, r, 0.3, 0.34))


def horn(f, seconds, r):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    swell = np.minimum(1, t / 0.09) * np.minimum(1, (seconds - t) / 0.18)
    x = np.zeros(n)
    for voice in range(3):
        ff = f * (1 + r.normal(0, 0.0015)) * (1 + 0.002 * np.sin(2 * np.pi * 4.6 * t + voice))
        phase = 2 * np.pi * np.cumsum(ff) / SR
        for h in range(1, 13):
            if h * f > 6000:
                break
            # Louder means brighter, as with real brass.
            x += np.sin(phase * h) / h ** (1.0 + 0.9 * (1.25 - swell)) * swell
    return x / np.abs(x).max()


def reed(f, seconds, r, slide=None):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    env = np.minimum(1, t / 0.035) * np.minimum(1, np.maximum(0, seconds - t) / 0.07) * (0.86 + 0.14 * np.exp(-t / 0.12))
    vib = 0.006 * np.minimum(1, np.maximum(0, t - 0.22) / 0.3) * np.sin(2 * np.pi * 5.4 * t)
    bend = 1 - 0.028 * np.exp(-t / 0.03) if slide is None else 1 + (slide / f - 1) * np.exp(-t / 0.03)
    phase = 2 * np.pi * np.cumsum(f * bend * (1 + vib)) / SR
    x = np.zeros(n)
    for h, a in ((1, 1.0), (2, 0.28), (3, 0.62), (4, 0.18), (5, 0.34), (6, 0.10), (7, 0.15), (9, 0.06)):
        x += a * np.sin(phase * h + 0.3 * h)
    x += band(r.standard_normal(n), 1500, 5000) * 0.12
    return x * env / 2.4


def lead():
    r = rng("lead")
    out = blank(2)
    for start, tune in ((0, TUNE_VERSE), (32, TUNE_VERSE), (64, TUNE_TURN), (96, TUNE_LAST)):
        before = None
        for beat, long, name in tune:
            f = hz(name)
            x = reed(f, long * BEAT / SR * 0.96, r, before if before is not None and long >= 1 else None)
            place(out, x, start + beat, 0.2, 0.12, r)
            if start == 32 or start == 96:
                # The second time a voice below joins in.
                place(out, reed(f / 2, long * BEAT / SR * 0.96, r), start + beat, 0.1, -0.25, r)
            before = f
    bar = 0
    while bar < BARS:
        long = 2 if bar + 1 < BARS and SONG[bar + 1] == SONG[bar] else 1
        chord = CHORDS[SONG[bar]]
        for name, pan, g in ((chord[0] + "3", -0.3, 0.2), (chord[2] + "3", 0.3, 0.14), (chord[0] + "2", 0.0, 0.17)):
            place(out, horn(hz(name), long * 4 * BEAT / SR * 0.97, r), bar * 4, g, pan)
        bar += long
    return wrap(hall(out, r, 0.38, 0.42))


def resampled(x):
    """To RATE by way of the spectrum. The loop is a whole cycle, so this is
    exact and leaves no seam."""
    n = x.shape[1] * RATE // SR
    spec = np.fft.rfft(x, axis=1)[:, : n // 2 + 1]
    return np.fft.irfft(spec, n, axis=1) * n / x.shape[1]


def write(path, x):
    pcm = (np.clip(x.T, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[0])
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


LAYERS = {"low": (low, 0.8), "drums": (drums, 0.85), "strings": (strings, 0.7), "lead": (lead, 0.75)}


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for name in sys.argv[2:] or LAYERS:
        make, level = LAYERS[name]
        x = resampled(make())
        # A little squeeze, so one hard strum does not hold the rest down.
        x = np.tanh(x / np.abs(x).max() * 1.6)
        write(os.path.join(sys.argv[1], "music_%s.wav" % name), x / np.abs(x).max() * level)
