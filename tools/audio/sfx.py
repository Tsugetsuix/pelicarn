"""Sound effects. Each entry in SOUNDS renders one sound (mono numpy array).
Names with _1.._N are variations; audio.gd picks one at random."""
import math

import numpy as np

import dsp
from dsp import (SR, additive, bandpass, bp_gain, env_perc, fade, glide, highpass,
                 lowpass, noise, phase_of, samples, sine, spectral, svf, tvec)

SOUNDS = {}


def short_level(x):
    """Loudest 50 ms RMS (dBFS): how loud a short sound feels."""
    w = samples(0.05)
    if len(x) <= w:
        return dsp.db(dsp.rms(x))
    c = np.concatenate([[0.0], np.cumsum(x ** 2)])
    e = (c[w:] - c[:-w])[::samples(0.01)] / w
    return dsp.db(math.sqrt(max(e.max(), 1e-20)))


def sound(name, peak_db=-6.0, room=0.0, room_size=0.6, level=None):
    """Register a sound: normalise to a peak level (or, with `level`, to a
    short-term loudness, still capped by the peak), add a touch of space."""
    def deco(fn):
        def run():
            x = fn()
            if room > 0:
                st = dsp.reverb(x, wet=room, seconds=room_size, damp=0.6, seed=3, predelay=0.006)
                x = st.mean(axis=1) * math.sqrt(2)
            x = dsp.dc_block(x)
            x = dsp.normalize(x, peak_db)
            if level is not None:
                x = x * min(1.0, dsp.from_db(level - short_level(x)))
            return fade(x, 0.0005, 0.02)
        SOUNDS[name] = run
        return run
    return deco


def variations(base, count, peak_db=-6.0, room=0.0, room_size=0.6, level=None):
    def deco(fn):
        for i in range(1, count + 1):
            sound(f"{base}_{i}", peak_db, room, room_size, level)((lambda i: lambda: fn(np.random.default_rng(1000 * len(base) + i), i))(i))
        return fn
    return deco


def R(seed):
    return np.random.default_rng(seed)


def grains(n, rate, glen, lo, hi, rng, env=None, amp_jitter=0.6):
    """Granular texture: many tiny filtered noise bursts (leaves, sand, snow)."""
    out = np.zeros(n)
    count = max(1, int(rate * n / SR))
    gl = samples(glen)
    base = bandpass(noise(n + gl, rng), math.sqrt(lo * hi), math.sqrt(lo * hi) / (hi - lo) * 1.2)
    for _ in range(count):
        p = int(rng.integers(0, max(1, n - gl)))
        g = int(gl * rng.uniform(0.4, 1.2))
        w = np.hanning(g) * (1 - amp_jitter * rng.random())
        src = int(rng.integers(0, n))
        seg = base[src:src + g]
        if len(seg) < g:
            seg = base[:g]
        out[p:p + g] += seg[:len(out[p:p + g])] * w[:len(out[p:p + g])]
    if env is not None:
        out *= env
    return out


def thump(n, f0, f1, decay, rng):
    t = tvec(n)
    return sine(glide(f0, f1, n, 0.4), n) * np.exp(-t / decay) + lowpass(noise(n, rng), f0 * 2) * np.exp(-t / (decay * 0.5)) * 0.5


def modes(n, freqs, decays, amps, rng=None):
    t = tvec(n)
    out = np.zeros(n)
    for f, d, a in zip(freqs, decays, amps):
        out += a * np.sin(2 * math.pi * f * t + (rng.uniform(0, 6) if rng is not None else 0)) * np.exp(-t / d)
    return out


def tone(f, dur, parts=((1, 1.0), (2, 0.2), (3, 0.05)), attack=0.004, decay=0.3):
    n = samples(dur)
    x = additive(f, n, parts)
    return x * env_perc(n, attack, decay)


def place(dst, src, at):
    i = samples(at) if isinstance(at, float) else at
    j = min(len(dst), i + len(src))
    dst[i:j] += src[:j - i]
    return dst


def chirp(f0, f1, dur, curve=1.0, harm=0.15):
    n = samples(dur)
    f = glide(f0, f1, n, curve)
    ph = phase_of(f, n)
    x = np.sin(ph) + harm * np.sin(2 * ph)
    w = np.sin(np.linspace(0, math.pi, n)) ** 1.5
    return x * w


def kalimba(m, dur=0.6, vel=1.0):
    f = 440 * 2 ** ((m - 69) / 12)
    n = samples(dur)
    x = additive(f, n, [(1, 1.0, 0.5), (5.95, 0.15, 0.06), (2, 0.05, 0.2)])
    x[: samples(0.002)] *= np.linspace(0, 1, samples(0.002))
    return x * vel


def bell(m, dur=1.5, vel=1.0, glass=True):
    f = 440 * 2 ** ((m - 69) / 12)
    n = samples(dur)
    parts = [(1, 1.0, dur * 0.4), (2.0, 0.25, dur * 0.2), (2.76, 0.12, dur * 0.12), (5.4, 0.05, dur * 0.06)] if glass else \
        [(1, 1.0, dur * 0.35), (2, 0.3, dur * 0.2), (3, 0.1, dur * 0.1)]
    x = additive(f, n, parts)
    x[: samples(0.002)] *= np.linspace(0, 1, samples(0.002))
    return x * vel


# --- footsteps --------------------------------------------------------------
# Eight variations each (the game also never plays the same one twice in a
# row), and every step is a heel strike followed by a lighter toe roll 50-90
# ms later: a single hit is what makes generated footsteps sound like taps.

def heel_toe(fn):
    def step(rng, i):
        heel = fn(rng, i)
        toe = highpass(fn(rng, i), 300) * rng.uniform(0.3, 0.5)
        x = np.zeros(len(heel) + samples(0.1))
        place(x, heel, 0)
        place(x, toe, samples(rng.uniform(0.05, 0.09)))
        return x
    return step


@variations("footstep_grass", 8, -6, level=-27, room=0.05)
@heel_toe
def _fs_grass(rng, i):
    n = samples(0.22)
    t = tvec(n)
    x = thump(n, 120, 70, 0.03, rng) * 0.5
    x += grains(n, 900, 0.006, 1500, 6000, rng, np.exp(-t / 0.07)) * 0.9
    x += lowpass(noise(n, rng), 900) * np.exp(-t / 0.025) * 0.4
    return lowpass(x, 7000)


@variations("footstep_sand", 8, -6, level=-27, room=0.03)
@heel_toe
def _fs_sand(rng, i):
    n = samples(0.26)
    t = tvec(n)
    e = np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.08)
    x = grains(n, 2500, 0.004, 1200, 5000, rng, e) * 1.0
    x += lowpass(noise(n, rng), 500) * np.exp(-t / 0.03) * 0.5
    return lowpass(x, 5000)


@variations("footstep_stone", 8, -6, level=-27, room=0.12, room_size=0.5)
@heel_toe
def _fs_stone(rng, i):
    n = samples(0.2)
    t = tvec(n)
    x = bandpass(noise(n, rng), 2200 + 300 * i, 1.5) * np.exp(-t / 0.008) * 0.9
    x += thump(n, 160, 90, 0.02, rng) * 0.3
    x += grains(n, 600, 0.003, 2500, 7000, rng, np.exp(-t / 0.04)) * 0.6
    return x


@variations("footstep_wood", 8, -6, level=-27, room=0.15, room_size=0.5)
@heel_toe
def _fs_wood(rng, i):
    n = samples(0.3)
    t = tvec(n)
    k = rng.uniform(0.93, 1.07)
    x = modes(n, [170 * k, 410 * k, 930 * k, 1750 * k], [0.06, 0.045, 0.025, 0.012], [0.8, 0.6, 0.35, 0.15], rng)
    x *= np.clip(t / 0.002, 0, 1)
    x += bandpass(noise(n, rng), 1600, 1.2) * np.exp(-t / 0.006) * 0.5
    x += lowpass(noise(n, rng), 300) * np.exp(-t / 0.02) * 0.4
    return x


@variations("footstep_metal", 8, -6, level=-27, room=0.15, room_size=0.6)
@heel_toe
def _fs_metal(rng, i):
    n = samples(0.45)
    t = tvec(n)
    k = rng.uniform(0.95, 1.05)
    x = modes(n, [520 * k, 1310 * k, 2470 * k, 3900 * k], [0.12, 0.08, 0.05, 0.03], [0.4, 0.5, 0.3, 0.15], rng)
    x *= np.clip(t / 0.001, 0, 1)
    x += thump(n, 140, 80, 0.025, rng) * 0.9
    return lowpass(x, 6000)


@variations("footstep_snow", 8, -6, level=-27, room=0.02)
@heel_toe
def _fs_snow(rng, i):
    n = samples(0.3)
    t = tvec(n)
    e = np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.09)
    x = grains(n, 1800, 0.008, 700, 3500, rng, e) * 1.2
    x += lowpass(noise(n, rng), 350) * np.exp(-t / 0.04) * 0.4
    return lowpass(x, 4500)


@variations("footstep_water", 8, -6, level=-27, room=0.05)
def _fs_water(rng, i):
    n = samples(0.4)
    t = tvec(n)
    x = svf(noise(n, rng), glide(700, 2400, n, 0.5), 1.5, "bp") * np.exp(-t / 0.08) * 0.8
    for _ in range(int(rng.integers(2, 5))):
        f0 = rng.uniform(500, 1100)
        b = chirp(f0, f0 * rng.uniform(1.6, 2.4), rng.uniform(0.02, 0.05), 0.7, 0.0) * 0.25
        place(x, b, float(rng.uniform(0.02, 0.2)))
    x += lowpass(noise(n, rng), 400) * np.exp(-t / 0.03) * 0.4
    return x


# --- body ------------------------------------------------------------------

@sound("jump", -12)
def _jump():
    rng = R(11)
    n = samples(0.3)
    t = tvec(n)
    e = np.sin(np.clip(t / 0.3, 0, 1) * math.pi) ** 2
    x = svf(noise(n, rng), glide(500, 1500, n), 1.2, "bp") * e
    x += lowpass(noise(n, rng), 300) * np.exp(-t / 0.02) * 0.5
    return x


@sound("land_soft", -11, room=0.05)
def _land_soft():
    rng = R(12)
    n = samples(0.3)
    t = tvec(n)
    x = thump(n, 110, 60, 0.05, rng)
    x += grains(n, 1200, 0.006, 1500, 6000, rng, np.exp(-t / 0.06)) * 0.6
    return x


@sound("land_hard", -7, room=0.08)
def _land_hard():
    rng = R(13)
    n = samples(0.45)
    t = tvec(n)
    x = thump(n, 130, 45, 0.09, rng) * 1.3
    x += grains(n, 1500, 0.008, 1000, 5000, rng, np.exp(-t / 0.08)) * 0.7
    x += lowpass(noise(n, rng), 800) * np.exp(-t / 0.04) * 0.6
    return x


def _bubbles(x, rng, count, start, spread, lo=400, hi=1400, amp=0.2):
    for _ in range(count):
        f0 = rng.uniform(lo, hi)
        d = rng.uniform(0.015, 0.06)
        b = chirp(f0, f0 * rng.uniform(1.5, 2.5), d, 0.6, 0.0) * amp * rng.uniform(0.4, 1.0)
        place(x, b, float(start + rng.uniform(0, spread)))
    return x


@sound("splash_in", -5, room=0.06)
def _splash_in():
    rng = R(14)
    n = samples(1.4)
    t = tvec(n)
    x = svf(noise(n, rng), glide(500, 3000, n, 0.3), 0.9, "bp") * np.exp(-t / 0.18) * 1.0
    x += lowpass(noise(n, rng), 250) * np.exp(-t / 0.08) * 0.8
    x += grains(n, 800, 0.01, 2000, 8000, rng, np.clip(t / 0.05, 0, 1) * np.exp(-t / 0.35)) * 0.5
    _bubbles(x, rng, 30, 0.1, 0.9, amp=0.25)
    return x


@sound("splash_out", -9, room=0.05)
def _splash_out():
    rng = R(15)
    n = samples(1.1)
    t = tvec(n)
    x = svf(noise(n, rng), glide(1600, 700, n, 0.5), 1.0, "bp") * np.exp(-t / 0.12) * 0.7
    for k in range(10):  # drips
        d = chirp(rng.uniform(900, 1500), rng.uniform(1800, 3000), 0.025, 0.5, 0.0) * 0.3
        place(x, d, float(0.15 + rng.uniform(0, 0.85)))
    return x


@variations("swim", 3, -10, room=0.04)
def _swim(rng, i):
    n = samples(0.6)
    t = tvec(n)
    e = np.sin(np.clip(t / 0.5, 0, 1) * math.pi) ** 1.5
    x = svf(noise(n, rng), glide(400, 1600, n, 0.8), 1.0, "bp") * e
    _bubbles(x, rng, 8, 0.2, 0.35, amp=0.12)
    return x


# --- handling ---------------------------------------------------------------

def _wicker(n, rng, dens=180, amp=0.4):
    t = tvec(n)
    out = np.zeros(n)
    for _ in range(int(dens * n / SR)):
        c = samples(0.004)
        click = bandpass(noise(c, rng), rng.uniform(2000, 4500), 2.0) * np.hanning(c)
        place(out, click * rng.uniform(0.3, 1.0), int(rng.integers(0, n - c)))
    return out * amp


@sound("pickup", -9, room=0.06)
def _pickup():
    rng = R(16)
    n = samples(0.45)
    t = tvec(n)
    x = _wicker(n, rng) * np.exp(-t / 0.18)
    x += svf(noise(n, rng), glide(300, 900, n), 1.0, "bp") * np.sin(np.clip(t / 0.35, 0, 1) * math.pi) * 0.4
    return x


@sound("putdown", -8, room=0.06)
def _putdown():
    rng = R(17)
    n = samples(0.45)
    t = tvec(n)
    x = thump(n, 150, 80, 0.05, rng) * 0.6
    x += _wicker(n, rng, 320, 0.9) * np.exp(-t / 0.12)
    return x


@variations("bush_rustle", 3, -11, room=0.03)
def _rustle(rng, i):
    n = samples(0.7)
    t = tvec(n)
    e = np.sin(np.clip(t / 0.65, 0, 1) * math.pi) ** 0.8
    return grains(n, 1400, 0.012, 1500, 7000, rng, e) + grains(n, 300, 0.02, 400, 1200, rng, e) * 0.5


@variations("prop_knock", 3, -9, room=0.1, room_size=0.5)
def _knock(rng, i):
    n = samples(0.8)
    x = np.zeros(n)
    k = rng.uniform(0.85, 1.2)
    times = [0.0, 0.18 + rng.uniform(0, 0.05), 0.31 + rng.uniform(0, 0.05), 0.4]
    for j, at in enumerate(times):
        m = samples(0.2)
        hit = modes(m, [240 * k, 610 * k, 1300 * k], [0.05, 0.03, 0.015], [0.8, 0.5, 0.25], rng) * (0.75 ** (j * 1.6))
        hit += bandpass(noise(m, rng), 2000, 1.0) * np.exp(-tvec(m) / 0.004) * 0.3 * 0.7 ** j
        place(x, hit, float(at))
    return x


# --- UI ----------------------------------------------------------------------

@sound("ui_click", -12)
def _ui_click():
    n = samples(0.09)
    t = tvec(n)
    x = sine(glide(1500, 1050, n, 0.3), n) * np.exp(-t / 0.015) + 0.3 * np.sin(2 * math.pi * 3100 * t) * np.exp(-t / 0.006)
    x += lowpass(noise(n, R(18)), 2000) * np.exp(-t / 0.003) * 0.2
    return x


@sound("ui_hover", -22)
def _ui_hover():
    n = samples(0.06)
    t = tvec(n)
    return np.sin(2 * math.pi * 2300 * t) * np.exp(-t / 0.012) * np.clip(t / 0.002, 0, 1)


@sound("ui_tick", -22)
def _ui_tick():
    n = samples(0.04)
    t = tvec(n)
    return np.sin(2 * math.pi * 1900 * t) * np.exp(-t / 0.006)


def _seq(notes, total, inst=kalimba):
    x = np.zeros(samples(total))
    for at, m, v in notes:
        place(x, inst(m, 0.8, v), float(at))
    return x


@sound("ui_open", -12, room=0.15, room_size=0.8)
def _ui_open():
    x = _seq([(0, 79, 0.8), (0.06, 84, 1.0)], 0.9)
    rng = R(19)
    n = samples(0.25)
    sw = svf(noise(n, rng), glide(800, 3000, n), 1.0, "bp") * np.sin(np.linspace(0, math.pi, n)) * 0.15
    return place(x, sw, 0.0)


@sound("ui_close", -13, room=0.15, room_size=0.8)
def _ui_close():
    x = _seq([(0, 84, 0.8), (0.06, 79, 0.8)], 0.9)
    rng = R(20)
    n = samples(0.22)
    sw = svf(noise(n, rng), glide(2500, 700, n), 1.0, "bp") * np.sin(np.linspace(0, math.pi, n)) * 0.13
    return place(x, sw, 0.0)


@sound("ui_confirm", -11, room=0.2, room_size=0.9)
def _ui_confirm():
    return _seq([(0, 76, 0.8), (0.07, 79, 0.85), (0.14, 84, 1.0)], 1.1)


@sound("ui_purchase", -9, room=0.22, room_size=1.0)
def _ui_purchase():
    x = _seq([(0, 72, 0.8), (0.08, 76, 0.85), (0.16, 79, 0.9), (0.24, 84, 1.0)], 1.6)
    place(x, bell(96, 1.2, 0.35), 0.24)
    rng = R(21)
    for k in range(5):  # coin-ish clinks
        place(x, bell(100 + int(rng.integers(0, 4)), 0.25, 0.12), 0.02 + 0.05 * k)
    return x


@sound("ui_error", -14, room=0.1)
def _ui_error():
    def boop(f):
        n = samples(0.18)
        t = tvec(n)
        return (np.sin(2 * math.pi * f * t) + 0.25 * np.sin(4 * math.pi * f * t)) * env_perc(n, 0.006, 0.06)
    x = np.zeros(samples(0.45))
    place(x, boop(330), 0.0)
    place(x, boop(262), 0.12)
    return lowpass(x, 2500)


# --- moments -----------------------------------------------------------------

@sound("discovery", -9, room=0.35, room_size=1.6)
def _discovery():
    x = np.zeros(samples(1.8))
    for k, m in enumerate([79, 84, 88, 91]):
        place(x, bell(m, 1.4, 0.7 + 0.1 * k), 0.07 * k)
    return x


@sound("release", -7, room=0.25, room_size=1.4)
def _release():
    rng = R(22)
    n = samples(2.2)
    t = tvec(n)
    # wing flutter: amplitude-modulated airy noise, slowing down as it flies off
    rate = glide(22, 12, n)
    am = 0.5 + 0.5 * np.sin(phase_of(rate, n))
    flutter = bandpass(noise(n, rng), 900, 0.8) * am ** 2 * np.exp(-t / 0.7) * 0.9
    x = flutter
    # rising whistle of joy + sparkles
    place(x, chirp(700, 1600, 0.5, 0.6, 0.1) * 0.25, 0.05)
    for k, m in enumerate([84, 88, 91, 96, 100]):
        place(x, bell(m, 1.0, 0.35), 0.25 + 0.09 * k)
    return x


@sound("rank_up", -8, room=0.3, room_size=1.4)
def _rank_up():
    x = _seq([(0, 74, 0.8), (0.1, 78, 0.85), (0.2, 81, 0.9), (0.3, 86, 1.0)], 1.6)
    place(x, bell(98, 1.3, 0.3), 0.3)
    return x


@sound("gather", -10, room=0.15, room_size=0.8)
def _gather():
    rng = R(23)
    n = samples(1.0)
    x = np.zeros(n)
    m = samples(0.25)
    clunk = modes(m, [200, 470, 980], [0.05, 0.035, 0.02], [0.8, 0.5, 0.2], rng)
    place(x, clunk, 0.0)
    place(x, clunk * 0.6, 0.09)
    place(x, kalimba(84, 0.6, 0.5), 0.12)
    place(x, kalimba(91, 0.6, 0.45), 0.2)
    return x


@sound("hatch", -8, room=0.15, room_size=0.6)
def _hatch():
    rng = R(24)
    n = samples(0.9)
    t = tvec(n)
    # creak: resonant filter swept over a rough, stick-slip excitation
    pulses = np.zeros(n)
    pos = 0.0
    while pos < 0.6:
        place(pulses, np.array([1.0, -0.6]), float(pos))
        pos += rng.uniform(0.006, 0.014) * (1 + pos)
    creak = svf(pulses + noise(n, rng) * 0.02, glide(500, 900, n), 6.0, "bp") * np.clip(1 - t / 0.65, 0, 1)
    x = creak * 1.2
    m = samples(0.2)
    latch = modes(m, [1200, 2900, 4100], [0.03, 0.015, 0.01], [0.5, 0.3, 0.2], rng)
    place(x, latch, 0.62)
    place(x, thump(m, 140, 80, 0.04, rng) * 0.6, 0.62)
    return x


@sound("door", -8, room=0.15, room_size=0.6)
def _door():
    return SOUNDS["hatch"]()


@sound("page_turn", -12, room=0.05)
def _page():
    rng = R(25)
    n = samples(0.45)
    t = tvec(n)
    e = np.sin(np.clip(t / 0.4, 0, 1) * math.pi) ** 2
    x = svf(noise(n, rng), glide(1500, 4500, n), 0.8, "bp") * e * 0.6
    x += grains(n, 600, 0.004, 2500, 8000, rng, e) * 0.5
    return x


@sound("sad_tone", -10, room=0.4, room_size=2.2)
def _sad():
    from instruments import INSTRUMENTS
    pad = INSTRUMENTS["pad"]
    rng = R(26)
    x = np.zeros(samples(4.5))
    for m in (57, 60, 64):  # A minor, soft
        place(x, pad.render(m, 2.6, 0.7, rng), 0.0)
    for at, m in ((0.2, 76), (1.0, 74), (1.8, 72), (2.6, 69)):
        place(x, kalimba(m, 1.5, 0.5), at)
    return x


@sound("sunrise_chime", -10, room=0.35, room_size=1.8)
def _sunrise():
    x = np.zeros(samples(2.8))
    for k, m in enumerate([74, 76, 79, 81, 86]):
        place(x, bell(m, 1.6, 0.6, glass=False), 0.16 * k)
    rng = R(27)
    for k in range(3):  # a morning bird
        place(x, chirp(3200, 4200, 0.06, 0.5) * 0.12, 1.1 + 0.11 * k)
    return x


@sound("sleep_whoosh", -9, room=0.3, room_size=2.0)
def _sleep():
    rng = R(28)
    n = samples(3.0)
    t = tvec(n)
    e = np.sin(np.clip(t / 2.8, 0, 1) * math.pi) ** 2
    x = svf(noise(n, rng), glide(300, 1400, n, 1.5), 0.8, "bp") * e * 0.7
    from instruments import INSTRUMENTS
    for m in (65, 69, 72, 76):
        place(x, INSTRUMENTS["pad"].render(m, 1.6, 0.6, rng), 0.5)
    return x


# --- ship ---------------------------------------------------------------------

def _chuff(rng, dur=0.28, f=500):
    n = samples(dur)
    t = tvec(n)
    e = np.clip(t / 0.01, 0, 1) * np.exp(-t / (dur * 0.3))
    x = svf(noise(n, rng), glide(f * 1.6, f, n), 1.2, "bp") * e
    x += lowpass(noise(n, rng), 200) * np.exp(-t / 0.04) * 0.6
    return x


def _engine_bed(n, rng, rpm=1.0, circular=False):
    """Propeller thrum + low hum + steam hiss. Blade rate and hum are chosen
    so a whole number of cycles fit when circular."""
    t = tvec(n)
    L = n / SR
    def snap(f):
        return round(f * L) / L if circular else f
    blade = snap(9.0 * rpm)
    hum = snap(58.0 * rpm)
    thrum = (np.sin(2 * math.pi * hum * t) + 0.5 * np.sin(4 * math.pi * hum * t) + 0.2 * np.sin(6 * math.pi * hum * t))
    thrum *= 0.65 + 0.35 * np.sin(2 * math.pi * blade * t)
    flt = (lambda f: dsp.bp_gain(1200, 0.5)(f))
    hiss = (dsp.spectral_circular if circular else spectral)(noise(n, rng), lambda f: dsp.hp_gain(3000, 2)(f) * dsp.lp_gain(9000, 2)(f))
    whoosh = (dsp.spectral_circular if circular else spectral)(noise(n, rng), flt) * (0.6 + 0.4 * np.sin(2 * math.pi * blade * t + 1.0))
    return thrum * 0.35 + hiss * 0.04 + whoosh * 0.2


@sound("engine_loop", -10)
def _engine_loop():
    """Steampunk engine (loopable 4 s): steady chuffs, gears, propeller."""
    rng = R(29)
    L = 4.0
    n = samples(L)
    x = _engine_bed(n, rng, 1.0, circular=True)
    beats = 12  # 3 chuffs a second, exact in the loop
    big = np.zeros(n + samples(1))
    for k in range(beats):
        at = k * L / beats
        ch = _chuff(np.random.default_rng(100 + k), 0.3, 480 if k % 2 else 420) * (1.0 if k % 2 == 0 else 0.7)
        place(big, ch, float(at))
        tick = modes(samples(0.08), [2300, 3600], [0.01, 0.006], [0.12, 0.08])
        place(big, tick, float(at + L / beats / 2))
    x = x + dsp.fold_tail(big, n)
    return dsp.spectral_circular(x, dsp.hp_gain(30, 2))


@sound("ship_creak_loop", -12)
def _creak_loop():
    """Timber creaks and rope strain (loopable 12 s)."""
    rng = R(30)
    L = 12.0
    n = samples(L)
    big = np.zeros(n + samples(2))
    pos = 0.3
    while pos < L:
        m = samples(rng.uniform(0.4, 1.1))
        tt = tvec(m)
        pulses = np.zeros(m)
        p = 0.0
        step = rng.uniform(0.005, 0.012)
        while p < m / SR - 0.05:
            place(pulses, np.array([1.0, -0.5]), float(p))
            p += step * rng.uniform(0.7, 1.4)
        f0 = rng.uniform(250, 600)
        c = svf(pulses + noise(m, rng) * 0.01, glide(f0, f0 * rng.uniform(0.7, 1.4), m), 7.0, "bp")
        c *= np.sin(np.linspace(0, math.pi, m)) * rng.uniform(0.3, 1.0)
        place(big, c, float(pos))
        pos += rng.uniform(1.0, 2.6)
    x = dsp.fold_tail(big, n)
    # very low wooden hull resonance bed
    bed = dsp.spectral_circular(noise(n, rng), lambda f: dsp.bp_gain(140, 1.5)(f)) * 0.03
    return x + bed


@sound("engine_start", -8, room=0.1)
def _engine_start():
    rng = R(31)
    L = 3.2
    n = samples(L)
    x = np.zeros(n + samples(1))
    at = 0.0
    k = 0
    while at < L - 0.3:
        gap = max(0.333, 0.9 * 0.82 ** k)
        place(x, _chuff(np.random.default_rng(200 + k), 0.35, 380 + 10 * k) * min(1.0, 0.5 + 0.08 * k), float(at))
        at += gap
        k += 1
    x = x[:n]
    t = tvec(n)
    ramp = np.clip(t / 2.6, 0, 1)
    bed = _engine_bed(n, rng, 0.6 + 0.4 * 1.0) * ramp ** 1.5
    # rising whistle of steam
    wh = sine(glide(600, 900, n), n) * np.sin(np.clip((t - 0.4) / 1.2, 0, 1) * math.pi) * 0.05
    return x + bed + wh


@sound("anchor_thud", -5, room=0.12, room_size=0.9)
def _anchor():
    rng = R(32)
    n = samples(2.2)
    x = np.zeros(n)
    t = tvec(n)
    place(x, thump(samples(0.7), 90, 40, 0.18, rng) * 1.4, 0.0)
    place(x, modes(samples(1.0), [210, 530, 1190], [0.25, 0.15, 0.08], [0.4, 0.3, 0.15], rng), 0.0)
    # chain rattle
    at = 0.15
    k = 0
    while at < 1.9:
        clink = modes(samples(0.12), np.array([1900, 3100, 4700]) * rng.uniform(0.85, 1.15), [0.03, 0.02, 0.012], [0.4, 0.3, 0.15], rng)
        place(x, clink * rng.uniform(0.2, 0.6) * (1 - at / 2.2), float(at))
        at += rng.uniform(0.03, 0.07) * (1 + at)
        k += 1
    return x


@sound("chain", -9, room=0.1)
def _chain():
    rng = R(33)
    n = samples(1.4)
    x = np.zeros(n)
    at = 0.0
    while at < 1.2:
        clink = modes(samples(0.12), np.array([1800, 3000, 4500]) * rng.uniform(0.85, 1.15), [0.03, 0.02, 0.012], [0.4, 0.3, 0.15], rng)
        place(x, clink * rng.uniform(0.3, 0.9), float(at))
        at += rng.uniform(0.035, 0.08)
    return x


@sound("helm_bell", -6, room=0.25, room_size=1.5)
def _helm_bell():
    n = samples(3.0)
    x = np.zeros(n)
    f = 880.0
    parts = [(0.5, 0.5, 1.6), (1.0, 1.0, 1.2), (1.19, 0.35, 0.9), (1.5, 0.3, 0.7), (2.0, 0.4, 0.6), (2.5, 0.15, 0.35), (2.66, 0.2, 0.4), (3.0, 0.1, 0.25)]
    def ding():
        m = samples(2.6)
        y = additive(f, m, parts)
        y[: samples(0.002)] *= np.linspace(0, 1, samples(0.002))
        return y
    place(x, ding(), 0.0)
    place(x, ding() * 0.7, 0.42)
    return x


# --- creature calls ---------------------------------------------------------

def _harmonic(fcurve, n, nh=12, tilt=1.2):
    ph = phase_of(fcurve, n)
    out = np.zeros(n)
    for k in range(1, nh + 1):
        out += np.sin(ph * k) / k ** tilt
    return out


def _formant(x, formants):
    return spectral(x, lambda f: sum(a * bp_gain(fc, q)(f) for fc, q, a in formants))


@variations("call_songbird", 4, -4, level=-17, room=0.12, room_size=1.0)
def _songbird(rng, i):
    x = np.zeros(samples(1.2))
    at = 0.0
    base = rng.uniform(2600, 3800)
    for k in range(int(rng.integers(3, 7))):
        d = rng.uniform(0.04, 0.1)
        if i % 2 and k == 2:  # a little trill
            for j in range(6):
                place(x, chirp(base * 1.3, base * 1.1, 0.025, 1.0, 0.05) * 0.7, at + j * 0.03)
            at += 0.2
            continue
        f0 = base * rng.uniform(0.8, 1.3)
        place(x, chirp(f0, f0 * rng.uniform(0.7, 1.5), d, rng.uniform(0.5, 2), 0.1), at)
        at += d + rng.uniform(0.02, 0.08)
    return x


@variations("call_seabird", 4, -4, level=-17, room=0.1, room_size=1.2)
def _seabird(rng, i):
    if i == 4:  # puffin-ish low purring growl
        n = samples(0.9)
        t = tvec(n)
        f = 180 + 40 * np.sin(np.linspace(0, math.pi, n))
        x = _harmonic(f, n, 20, 1.0) * (0.6 + 0.4 * np.sin(2 * math.pi * 28 * t)) * np.sin(np.linspace(0, math.pi, n))
        return _formant(x, [(600, 2, 1.0), (1400, 2, 0.5)])
    x = np.zeros(samples(1.4))
    at = 0.0
    for k in range(int(rng.integers(1, 4))):
        d = rng.uniform(0.22, 0.38)
        n = samples(d)
        f0 = rng.uniform(650, 900)
        s = np.linspace(0, 1, n)
        f = f0 * (1 + 0.6 * np.sin(s * math.pi) ** 0.6 - 0.25 * s)
        tone_ = _harmonic(f, n, 16, 1.1) * np.sin(s * math.pi) ** 0.7
        tone_ *= 1 + 0.15 * np.sin(2 * math.pi * 45 * tvec(n))
        tone_ = _formant(tone_, [(1300, 1.5, 1.0), (2700, 2.5, 0.5)])
        place(x, tone_, at)
        at += d + rng.uniform(0.05, 0.15)
    return x


@variations("call_duck", 4, -4, level=-17, room=0.08)
def _duck(rng, i):
    x = np.zeros(samples(1.0))
    at = 0.0
    goose = i >= 3
    for k in range(int(rng.integers(2, 4))):
        d = rng.uniform(0.12, 0.2) * (1.4 if goose else 1.0)
        n = samples(d)
        s = np.linspace(0, 1, n)
        f0 = rng.uniform(330, 420) if goose else rng.uniform(230, 300)
        f = f0 * (1 + 0.15 * np.sin(s * math.pi) - 0.1 * s)
        q = _harmonic(f, n, 18, 0.9) * (np.clip(s / 0.1, 0, 1) * np.clip((1 - s) / 0.3, 0, 1))
        q = _formant(q, [(900, 2, 1.0), (1700, 3, 0.7), (2600, 3, 0.35)])
        place(x, q, at)
        at += d + rng.uniform(0.04, 0.1)
    return x


@variations("call_owl", 4, -4, level=-17, room=0.25, room_size=1.8)
def _owl(rng, i):
    x = np.zeros(samples(2.2))
    pattern = [(0, 0.3), (0.45, 0.18), (0.7, 0.6)] if i % 2 else [(0, 0.4), (0.6, 0.7)]
    f0 = rng.uniform(380, 460)
    for k, (at, d) in enumerate(pattern):
        n = samples(d)
        s = np.linspace(0, 1, n)
        f = f0 * (1 + 0.06 * np.sin(s * math.pi) - (0.05 * s if k == len(pattern) - 1 else 0))
        h = sine(f, n) + 0.12 * np.sin(2 * phase_of(f, n))
        h *= np.sin(s * math.pi) ** 0.8
        h += bandpass(noise(n, rng), f0 * 2, 1.0) * np.sin(s * math.pi) * 0.05
        if k == len(pattern) - 1 and i % 2:  # wavering end
            h *= 1 + 0.4 * np.sin(2 * math.pi * 9 * tvec(n))
        place(x, h, float(at))
    return x


@variations("call_squeak", 4, -4, level=-17, room=0.08)
def _squeak(rng, i):
    x = np.zeros(samples(0.8))
    at = 0.0
    for k in range(int(rng.integers(2, 5))):
        d = rng.uniform(0.04, 0.09)
        f0 = rng.uniform(2200, 3800) * (0.7 if i == 4 else 1.0)
        n = samples(d)
        s = np.linspace(0, 1, n)
        f = f0 * (1 + 0.3 * np.sin(s * math.pi * rng.uniform(1, 2)))
        ph = phase_of(f, n)
        sq = (np.sin(ph) + 0.3 * np.sin(2 * ph)) * np.sin(s * math.pi)
        place(x, sq, at)
        at += d + rng.uniform(0.03, 0.12)
    return x


@variations("call_grunt", 4, -4, level=-17, room=0.1)
def _grunt(rng, i):
    x = np.zeros(samples(1.1))
    at = 0.0
    for k in range(int(rng.integers(1, 3))):
        d = rng.uniform(0.25, 0.45)
        n = samples(d)
        s = np.linspace(0, 1, n)
        f = rng.uniform(85, 130) * (1 - 0.15 * s)
        v = _harmonic(f, n, 25, 1.0) * 0.6
        v += noise(n, rng) * 0.5  # breathy huff
        env = np.clip(s / 0.12, 0, 1) * np.clip((1 - s) / 0.5, 0, 1)
        v = _formant(v * env, [(380, 2.0, 1.0), (850, 2.5, 0.6), (1900, 3.0, 0.2)])
        place(x, v, at)
        at += d + rng.uniform(0.15, 0.3)
    return lowpass(x, 3000)


@variations("call_reptile", 4, -4, level=-17, room=0.05)
def _reptile(rng, i):
    n = samples(0.9)
    t = tvec(n)
    x = np.zeros(n)
    if i in (1, 3):
        e = np.sin(np.clip(t / 0.7, 0, 1) * math.pi) ** 0.7
        x += highpass(noise(n, rng), 2500) * e * 0.5
    for k in range(int(rng.integers(2, 6))):
        c = modes(samples(0.04), [rng.uniform(1500, 2600), rng.uniform(3500, 4500)], [0.006, 0.004], [0.6, 0.3], rng)
        place(x, c, float(rng.uniform(0.0, 0.75)))
    return x


@variations("call_insect", 4, -4, level=-17, room=0.05)
def _insect(rng, i):
    x = np.zeros(samples(0.9))
    at = 0.0
    f = rng.uniform(2500, 4500)
    burst = int(rng.integers(4, 10))
    for k in range(burst):
        c = modes(samples(0.03), [f, f * 1.7], [0.004, 0.003], [0.7, 0.3], rng)
        place(x, c * rng.uniform(0.5, 1.0), at)
        at += rng.uniform(0.025, 0.06) if i < 3 else 0.018
    return x


@variations("call_magic", 4, -4, level=-17, room=0.35, room_size=2.0)
def _magic(rng, i):
    x = np.zeros(samples(2.2))
    # soft coo with a gentle glide
    n = samples(0.6)
    s = np.linspace(0, 1, n)
    f0 = rng.uniform(420, 620)
    f = f0 * (1 + 0.12 * np.sin(s * math.pi) + 0.01 * np.sin(2 * math.pi * 6 * tvec(n)))
    coo = (sine(f, n) + 0.15 * np.sin(2 * phase_of(f, n))) * np.sin(s * math.pi) ** 1.2
    place(x, coo * 0.8, 0.0)
    if i % 2:
        place(x, coo * 0.6, 0.65)
    # sparkle: pentatonic glass bells
    pent = [0, 2, 4, 7, 9]
    root = 79 + int(rng.integers(0, 5))
    for k in range(int(rng.integers(3, 6))):
        m = root + pent[int(rng.integers(0, 5))] + 12 * int(rng.integers(0, 2))
        place(x, bell(m, 1.0, 0.35), float(0.15 + k * rng.uniform(0.08, 0.16)))
    return x


@sound("ratchet", -9, room=0.08)
def _ratchet():
    """A spanner tightening a fitting: quick metal clicks, then a clunk."""
    rng = R(34)
    x = np.zeros(samples(0.8))
    for k in range(7):
        c = modes(samples(0.05), [2600 * rng.uniform(0.95, 1.05), 4100, 6200], [0.008, 0.005, 0.003], [0.5, 0.3, 0.15], rng)
        place(x, c * (0.6 + 0.05 * k), 0.06 * k)
    place(x, modes(samples(0.3), [420, 980, 1900], [0.06, 0.04, 0.02], [0.6, 0.4, 0.2], rng), 0.47)
    return x


# --- care chores ------------------------------------------------------------

@sound("pump_gush", -8, room=0.08)
def _pump_gush():
    """Hand pump: two squeaky strokes, then water gushing into a basin."""
    rng = R(40)
    n = samples(1.6)
    t = tvec(n)
    x = np.zeros(n)
    for k in range(2):
        m = samples(0.22)
        s = np.linspace(0, 1, m)
        sq = svf(noise(m, rng) * 0.3 + np.sin(phase_of(glide(700, 1100, m), m)) * 0.4,
                 glide(900, 1500, m), 5.0, "bp") * np.sin(s * math.pi)
        place(x, sq * 0.5, 0.25 * k)
        place(x, thump(samples(0.15), 160, 90, 0.03, rng) * 0.5, 0.25 * k + 0.18)
    g0 = samples(0.45)
    e = np.zeros(n)
    e[g0:] = np.clip((t[g0:] - t[g0]) / 0.05, 0, 1) * np.exp(-(t[g0:] - t[g0]) / 0.55)
    x += svf(noise(n, rng), glide(700, 1300, n, 0.5), 0.8, "bp") * e * 0.9
    x += lowpass(noise(n, rng), 400) * e * 0.5
    _bubbles(x, rng, 25, 0.5, 0.9, amp=0.2)
    return x


@sound("bucket_pour", -9, room=0.06)
def _bucket_pour():
    rng = R(41)
    n = samples(1.3)
    t = tvec(n)
    e = np.clip(t / 0.12, 0, 1) * np.clip((1.1 - t) / 0.4, 0, 1)
    x = svf(noise(n, rng), glide(1800, 900, n, 0.6), 1.1, "bp") * e * 0.8
    x += lowpass(noise(n, rng), 500) * e * 0.4
    _bubbles(x, rng, 35, 0.05, 1.0, lo=500, hi=1800, amp=0.18)
    # bucket handle clank at the start
    place(x, modes(samples(0.25), [880, 1730, 3100], [0.06, 0.04, 0.02], [0.4, 0.25, 0.1], rng), 0.0)
    return x


@variations("broom_swish", 3, -12, room=0.04)
def _broom(rng, i):
    n = samples(0.5)
    t = tvec(n)
    e = np.sin(np.clip(t / 0.4, 0, 1) * math.pi) ** 1.3
    x = svf(noise(n, rng), glide(2500, 5000, n) if i % 2 else glide(5000, 2500, n), 1.2, "bp") * e * 0.6
    x += grains(n, 1400, 0.003, 3000, 9000, rng, e) * 0.5
    return x


@sound("food_plop", -10, room=0.06)
def _food_plop():
    rng = R(42)
    n = samples(0.5)
    x = np.zeros(n)
    # handful landing in a clay bowl: a soft thud, a few bits rattling, a bowl ring
    place(x, thump(samples(0.2), 220, 120, 0.03, rng) * 0.7, 0.0)
    for k in range(6):
        c = modes(samples(0.03), [rng.uniform(1800, 3200)], [0.006], [0.4], rng)
        place(x, c * rng.uniform(0.4, 1.0), float(0.01 + rng.uniform(0, 0.12)))
    place(x, modes(samples(0.4), [620, 1430, 2600], [0.12, 0.06, 0.03], [0.25, 0.12, 0.05], rng), 0.0)
    return x


@sound("dial_click", -12, room=0.06)
def _dial_click():
    """Lamp or valve dial: three quick detents and a soft brass tick."""
    rng = R(43)
    x = np.zeros(samples(0.35))
    for k in range(3):
        c = modes(samples(0.04), [3200 * rng.uniform(0.97, 1.03), 5200], [0.006, 0.004], [0.5, 0.2], rng)
        place(x, c * (0.6 + 0.15 * k), 0.05 * k)
    place(x, modes(samples(0.2), [1500, 2900], [0.05, 0.03], [0.3, 0.15], rng), 0.16)
    return x


# --- treatment --------------------------------------------------------------

@sound("bandage_wrap", -11, room=0.04)
def _bandage_wrap():
    rng = R(44)
    n = samples(0.9)
    t = tvec(n)
    x = np.zeros(n)
    for k in range(3):  # three soft cloth passes
        m = samples(0.26)
        s = np.linspace(0, 1, m)
        e = np.sin(s * math.pi) ** 1.5
        p = svf(noise(m, rng), glide(1200, 2800, m), 0.9, "bp") * e * 0.6
        p += grains(m, 500, 0.005, 1500, 5000, rng, e) * 0.3
        place(x, p, 0.28 * k)
    return lowpass(x, 6000)


@sound("thorn_pop", -9, room=0.05)
def _thorn_pop():
    rng = R(45)
    x = np.zeros(samples(0.45))
    # small tug, then a cork-like pop and a tiny sparkle of relief
    m = samples(0.12)
    s = np.linspace(0, 1, m)
    place(x, svf(noise(m, rng), glide(600, 1400, m), 4.0, "bp") * s * 0.3, 0.0)
    pop = chirp(400, 1300, 0.03, 0.4, 0.3) + highpass(noise(samples(0.03), rng), 1500) * np.exp(-tvec(samples(0.03)) / 0.005) * 0.6
    place(x, pop, 0.12)
    place(x, bell(96, 0.3, 0.12), 0.15)
    return x


@sound("medicine_gulp", -10, room=0.04)
def _medicine_gulp():
    rng = R(46)
    x = np.zeros(samples(0.7))
    for k, f in enumerate([260, 230]):  # two gulps
        m = samples(0.12)
        s = np.linspace(0, 1, m)
        g = sine(glide(f * 1.6, f, m, 0.5), m) * np.sin(s * math.pi) ** 0.8
        g += lowpass(noise(m, rng), 600) * np.sin(s * math.pi) * 0.3
        place(x, g, 0.05 + 0.22 * k)
    # satisfied little "mm"
    m = samples(0.2)
    place(x, _formant(_harmonic(np.full(m, 330.0), m, 12, 1.2) * np.sin(np.linspace(0, math.pi, m)),
                      [(300, 2, 1.0), (900, 3, 0.2)]) * 0.4, 0.48)
    return x


@variations("creature_eep", 3, -8, level=-18, room=0.05)
def _eep(rng, i):
    """Startled little flinch: a short rising squeak."""
    f0 = rng.uniform(1300, 2000) * (1.3 if i == 2 else 1.0)
    d = rng.uniform(0.09, 0.14)
    x = np.zeros(samples(0.3))
    n = samples(d)
    s = np.linspace(0, 1, n)
    f = f0 * (1 + 0.45 * s ** 0.6)
    ph = phase_of(f, n)
    place(x, (np.sin(ph) + 0.25 * np.sin(2 * ph)) * np.sin(s * math.pi) ** 0.6, 0.0)
    return x


@sound("heart_chime", -12, room=0.35, room_size=1.6)
def _heart_chime():
    x = np.zeros(samples(1.4))
    place(x, kalimba(79, 0.9, 0.7), 0.0)
    place(x, kalimba(84, 0.9, 0.7), 0.1)
    place(x, bell(91, 1.0, 0.25), 0.2)
    return x


# --- loose creatures --------------------------------------------------------

@variations("startle_flap", 3, -8, room=0.05)
def _startle_flap(rng, i):
    """Wings beating away: a burst of soft feathery whumps."""
    x = np.zeros(samples(0.7))
    at = 0.0
    for k in range(int(rng.integers(4, 7))):
        m = samples(0.07)
        s = np.linspace(0, 1, m)
        w = svf(noise(m, rng), glide(500, 1500, m), 0.8, "bp") * np.sin(s * math.pi) ** 2
        w += lowpass(noise(m, rng), 300) * np.sin(s * math.pi) * 0.6
        place(x, w * (1 - 0.1 * k), at)
        at += rng.uniform(0.06, 0.09)
    return x


@variations("startle_squeak", 3, -8, level=-18, room=0.05)
def _startle_squeak(rng, i):
    x = np.zeros(samples(0.5))
    at = 0.0
    for k in range(2):
        n = samples(rng.uniform(0.06, 0.1))
        s = np.linspace(0, 1, n)
        f = rng.uniform(2000, 3200) * (1 + 0.35 * np.sin(s * math.pi))
        ph = phase_of(f, n)
        place(x, (np.sin(ph) + 0.3 * np.sin(2 * ph)) * np.sin(s * math.pi), at)
        at += samples(0.05) / SR + n / SR
    return x


@sound("toss_whoosh", -13, room=0.03)
def _toss_whoosh():
    rng = R(47)
    n = samples(0.4)
    t = tvec(n)
    e = np.sin(np.clip(t / 0.35, 0, 1) * math.pi) ** 2
    return svf(noise(n, rng), glide(800, 3500, n, 0.7), 1.5, "bp") * e


@variations("munch", 3, -7, room=0.03)
def _munch(rng, i):
    x = np.zeros(samples(0.7))
    for k in range(int(rng.integers(3, 5))):
        m = samples(0.06)
        c = grains(m, 2500, 0.003, 1500, 6000, rng, np.exp(-tvec(m) / 0.02)) * 0.8
        c += thump(m, 180, 120, 0.015, rng) * 0.3
        place(x, c, float(k * rng.uniform(0.11, 0.16)))
    return x


@variations("wriggle_squeak", 3, -9, level=-19, room=0.04)
def _wriggle(rng, i):
    """Protesting wriggle: wicker creak and a grumbly squeak."""
    n = samples(0.6)
    t = tvec(n)
    x = _wicker(n, rng, dens=120, amp=0.3) * np.exp(-t / 0.3)
    m = samples(rng.uniform(0.15, 0.22))
    s = np.linspace(0, 1, m)
    f = rng.uniform(1200, 1800) * (1 + 0.2 * np.sin(s * math.pi * 3))
    ph = phase_of(f, m)
    place(x, (np.sin(ph) + 0.3 * np.sin(2 * ph)) * np.sin(s * math.pi) * 0.8, 0.05)
    return x


@sound("pinch_ow", -9, room=0.05)
def _pinch_ow():
    """A nip (snap) and a small comic yelp from the player."""
    rng = R(48)
    x = np.zeros(samples(0.6))
    place(x, modes(samples(0.05), [2200, 3600], [0.006, 0.004], [0.6, 0.3], rng), 0.0)
    m = samples(0.28)
    s = np.linspace(0, 1, m)
    f = 380 * (1 + 0.5 * np.sin(np.clip(s * 1.4, 0, 1) * math.pi * 0.5)) * (1 - 0.25 * s)
    v = _harmonic(f, m, 20, 1.0) * np.clip(s / 0.08, 0, 1) * np.clip((1 - s) / 0.4, 0, 1)
    v = _formant(v, [(800, 2, 1.0), (1200, 2.5, 0.7), (2500, 3, 0.25)])  # "ow"
    place(x, v * 0.7, 0.04)
    return x


# --- glider, winch line, ship flight -------------------------------------------

@sound("glider_open", -8, room=0.06)
def _glider_open():
    """Steam umbrella snapping open: canvas whump, rib clatter, a puff of steam."""
    rng = R(50)
    n = samples(0.9)
    t = tvec(n)
    x = svf(noise(n, rng), glide(400, 1800, n, 0.4), 0.9, "bp") * np.clip(t / 0.05, 0, 1) * np.exp(-t / 0.09) * 0.9
    x += lowpass(noise(n, rng), 220) * np.exp(-t / 0.06) * 0.9  # canvas catching air
    for k in range(5):
        c = modes(samples(0.04), [rng.uniform(2600, 3600), rng.uniform(4800, 5600)], [0.006, 0.004], [0.4, 0.2], rng)
        place(x, c, float(0.04 + 0.018 * k))
    s0 = samples(0.15)
    e = np.zeros(n)
    e[s0:] = np.exp(-(t[s0:] - t[s0]) / 0.25) * np.clip((t[s0:] - t[s0]) / 0.03, 0, 1)
    x += highpass(noise(n, rng), 3500) * e * 0.35  # steam
    return x


@sound("glider_fold", -11, room=0.05)
def _glider_fold():
    rng = R(51)
    n = samples(0.5)
    t = tvec(n)
    e = np.sin(np.clip(t / 0.3, 0, 1) * math.pi) ** 1.5
    x = svf(noise(n, rng), glide(2200, 900, n), 1.0, "bp") * e * 0.6
    place(x, modes(samples(0.2), [1800, 3100], [0.03, 0.02], [0.4, 0.2], rng), 0.28)  # catch clicks shut
    return x


@sound("glide_wind_loop", -14)
def _glide_wind_loop():
    """Air rushing past while gliding (loopable 6 s)."""
    rng = R(52)
    L = 6.0
    n = samples(L)
    t = tvec(n)
    x = dsp.spectral_circular(noise(n, rng), lambda f: dsp.bp_gain(700, 0.6)(f))
    x += dsp.spectral_circular(noise(n, rng), lambda f: dsp.bp_gain(2200, 1.2)(f)) * 0.35 * (0.5 + 0.5 * np.sin(2 * math.pi * 2 * t / L))
    return x * (0.75 + 0.25 * np.sin(2 * math.pi * 3 * t / L + 0.7))


@sound("line_whirr", -10, room=0.08)
def _line_whirr():
    """Winch pulley running: ratchety whirr that speeds up, rope hum."""
    rng = R(53)
    n = samples(1.6)
    t = tvec(n)
    x = np.zeros(n)
    at, gap = 0.0, 0.07
    while at < 1.5:
        c = modes(samples(0.03), [2100 * rng.uniform(0.97, 1.03), 3900], [0.006, 0.004], [0.35, 0.15], rng)
        place(x, c * min(1.0, 0.4 + at), at)
        at += gap
        gap = max(0.028, gap * 0.93)
    hum = sine(glide(140, 260, n, 0.6), n) * 0.25 + svf(noise(n, rng), glide(500, 1100, n), 2.0, "bp") * 0.3
    x += hum * np.clip(t / 0.3, 0, 1) * np.clip((1.6 - t) / 0.3, 0, 1)
    return x


@sound("line_clunk", -8, room=0.1, room_size=0.6)
def _line_clunk():
    rng = R(54)
    n = samples(0.5)
    x = thump(n, 150, 80, 0.05, rng) * 0.8
    place(x, modes(samples(0.35), [520, 1240, 2700], [0.08, 0.05, 0.02], [0.5, 0.3, 0.12], rng), 0.0)
    return x


@sound("ship_bump", -5, room=0.2, room_size=1.2)
def _ship_bump():
    """The airship nudging an island: big soft hull thud, creak, rattle."""
    rng = R(55)
    n = samples(1.8)
    t = tvec(n)
    x = thump(n, 90, 45, 0.18, rng) * 1.0
    x += lowpass(noise(n, rng), 300) * np.exp(-t / 0.1) * 0.6
    pulses = np.zeros(n)
    pos = 0.25
    while pos < 1.2:
        place(pulses, np.array([1.0, -0.6]), float(pos))
        pos += rng.uniform(0.01, 0.02) * (1 + pos)
    x += svf(pulses + noise(n, rng) * 0.01, glide(300, 520, n), 6.0, "bp") * np.clip((1.3 - t) / 0.6, 0, 1) * 0.9
    for k in range(6):
        c = modes(samples(0.06), [rng.uniform(900, 2400)], [0.02], [0.25], rng)
        place(x, c, float(0.05 + rng.uniform(0, 0.4)))
    return x
