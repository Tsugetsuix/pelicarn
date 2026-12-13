"""Ambient loops (stereo, seamless). Continuous beds are made in the
frequency domain over exactly one loop length, so they wrap perfectly; one-off
events (calls, waves, creaks) are placed in time and their tails folded back
to the start. Keep them subtle: they sit under the music."""
import math

import numpy as np

import dsp
import sfx
from dsp import SR, samples, tvec

LOOPS = {}
# Loudness offset (dB) from the shared ambient target, per loop.
LEVEL = {"open_sea": 2.0, "peaks": 1.0, "ship_interior": -2.0, "night": -1.0}


# Loops were 40-56 s; at that length a listener starts to recognise the
# same gull or gust coming round. They are now about twice as long, and
# event counts are scaled with them (STRETCH) so the density stays the same.
STRETCH = 1.9


def loop(name, seconds):
    seconds = round(seconds * STRETCH)

    def deco(fn):
        def run():
            n = samples(seconds)
            rng = np.random.default_rng(sum(map(ord, name)))
            x = fn(n, rng)
            return dsp.dc_block(x)
        LOOPS[name] = run
        return run
    return deco


def cnoise(n, rng, gain_fn, stereo=True, corr=0.3):
    """Circular coloured noise; `corr` mixes a shared part into both sides."""
    if not stereo:
        return dsp.spectral_circular(rng.standard_normal(n), gain_fn)
    a = dsp.spectral_circular(rng.standard_normal((n, 2)), gain_fn)
    c = dsp.spectral_circular(rng.standard_normal(n), gain_fn)
    return a * math.sqrt(1 - corr) + c[:, None] * math.sqrt(corr)


def slow(n, rng, rate, lo=0.0, hi=1.0):
    """Smooth random periodic control signal in [lo, hi]."""
    s = dsp.spectral_circular(rng.standard_normal(n), dsp.lp_gain(rate, 3))
    s = (s - s.min()) / (s.max() - s.min() + 1e-12)
    return lo + (hi - lo) * s


def pink(f):
    return 1.0 / np.sqrt(np.maximum(f, 20.0))


def wind(n, rng, centers, q=0.7, gust_rate=0.08, depth=0.7, whistle=0.0):
    """Wind: several noise bands whose levels drift with slow gusts."""
    out = np.zeros((n, 2))
    gust = slow(n, rng, gust_rate, 1 - depth, 1.0)
    for i, fc in enumerate(centers):
        band = cnoise(n, rng, lambda f, fc=fc: dsp.bp_gain(fc, q)(f), True, 0.4)
        mod = slow(n, rng, gust_rate * (1.3 + 0.4 * i), 0.3, 1.0) * gust
        out += band * (mod ** (1 + 0.5 * i))[:, None] / (1 + i * 0.5)
    if whistle:
        for fc in (720, 1080):
            w = cnoise(n, rng, lambda f, fc=fc: dsp.bp_gain(fc, 18)(f), True, 0.6)
            out += w * (slow(n, rng, gust_rate * 2, 0, 1) ** 3 * gust)[:, None] * whistle
    return out


def events(n, rng, makers, count, gain=1.0, pan_range=0.8, lp=None, rev=0.0):
    """Scatter `count` one-off sounds (from makers) across the loop."""
    big = np.zeros((n + samples(4), 2))
    count = max(1, int(round(count * STRETCH))) if count > 1 else count
    for k in range(count):
        mk = makers[int(rng.integers(len(makers)))]
        x = mk(rng)
        if lp:
            x = dsp.lowpass(x, lp)
        at = int(rng.integers(0, n))
        st = dsp.pan(x * gain * rng.uniform(0.5, 1.0), float(rng.uniform(-pan_range, pan_range)))
        end = min(big.shape[0], at + st.shape[0])
        big[at:end] += st[:end - at]
    out = dsp.fold_tail(big, n)
    if rev:
        out = dsp.reverb_circular(out, wet=rev, seconds=2.5, damp=0.6, seed=5)
    return out


def call(family, pitch=1.0, dist=1.0):
    """A creature call from sfx.py, as an event maker (pitch shift by resampling)."""
    def mk(rng):
        i = int(rng.integers(1, 5))
        x = sfx.SOUNDS[f"call_{family}_{i}"]()
        p = pitch * rng.uniform(0.92, 1.08)
        if abs(p - 1) > 1e-3:
            idx = np.arange(0, len(x) - 1, p)
            x = np.interp(idx, np.arange(len(x)), x)
        if dist > 1:
            x = dsp.lowpass(x, 9000 / dist) * (1 / dist)
        return x
    return mk


def waves(n, rng, period=(6.0, 9.0), size=1.0, fizz=1.0):
    """Shore waves: each a slow swell, a soft break and a fizzing wash."""
    big = np.zeros((n + samples(12), 2))
    t = 0.0
    L = n / SR
    while t < L:
        d = rng.uniform(*period)
        m = samples(d + 3)
        tt = tvec(m)
        swell = np.clip(tt / (d * 0.55), 0, 1) ** 2 * np.exp(-np.maximum(tt - d * 0.55, 0) / (d * 0.35))
        body = dsp.lowpass(rng.standard_normal((m, 2)), 700 * size, 2) * swell[:, None]
        wash_env = np.clip((tt - d * 0.5) / 0.4, 0, 1) * np.exp(-np.maximum(tt - d * 0.55, 0) / (d * 0.25))
        wash = dsp.highpass(dsp.lowpass(rng.standard_normal((m, 2)), 6000), 1500) * wash_env[:, None] * 0.45 * fizz
        w = (body + wash) * rng.uniform(0.6, 1.0)
        p = rng.uniform(-0.4, 0.4)
        w[:, 0] *= 1 - p * 0.5
        w[:, 1] *= 1 + p * 0.5
        i = samples(t)
        big[i:i + m] += w[:big.shape[0] - i]
        t += d * rng.uniform(0.55, 0.85)
    return dsp.fold_tail(big, n)


def crickets(n, rng, count=4, level=1.0):
    out = np.zeros((n, 2))
    L = n / SR
    for c in range(count):
        f = rng.uniform(3900, 5200)
        rate = round(rng.uniform(1.2, 2.4) * L) / L  # chirps per second, whole number per loop
        t = tvec(n)
        ph = (t * rate + rng.random()) % 1.0
        pulse_len = 0.11
        # each chirp is 3-4 quick pulses
        gate = (ph * (1 / rate) < pulse_len) * (0.5 + 0.5 * np.sin(2 * math.pi * 30 * t)) ** 4
        jitter = 1 + 0.25 * np.sin(2 * math.pi * rate * 0.37 * t + rng.uniform(0, 6))
        tone = (np.sin(2 * math.pi * f * t) + 0.25 * np.sin(2 * math.pi * 2 * f * t + 0.5)
                + 0.12 * np.sin(2 * math.pi * 3 * f * t)) * gate * jitter
        tone = dsp.spectral_circular(tone, dsp.lp_gain(7000, 2))
        mod = slow(n, rng, 0.05, 0.2, 1.0)  # each cricket pauses now and then
        out += dsp.pan(tone * mod * level * rng.uniform(0.4, 1.0), float(rng.uniform(-0.8, 0.8)))
    return out


def frog(rng):
    """A croak: a few low throaty pulses."""
    k = int(rng.integers(2, 6))
    f0 = rng.uniform(140, 260)
    pulse = samples(0.045)
    gap = samples(rng.uniform(0.03, 0.06))
    x = np.zeros(k * (pulse + gap) + samples(0.1))
    for j in range(k):
        tt = tvec(pulse)
        p = sfx._harmonic(f0 * (1 + 0.1 * tt / tt[-1]), pulse, 14, 0.9) * np.sin(np.linspace(0, math.pi, pulse))
        x[j * (pulse + gap): j * (pulse + gap) + pulse] += p
    return sfx._formant(x, [(700, 2, 1.0), (1500, 3, 0.4)])


def chime(rng):
    pent = [0, 2, 4, 7, 9]
    x = np.zeros(samples(3.0))
    for k in range(int(rng.integers(2, 5))):
        m = 81 + pent[int(rng.integers(5))] + 12 * int(rng.integers(0, 2))
        sfx.place(x, sfx.bell(m, 2.4, rng.uniform(0.3, 0.7)), float(k * rng.uniform(0.12, 0.35)))
    return x


def creak(rng):
    m = samples(rng.uniform(0.5, 1.2))
    pulses = np.zeros(m)
    p = 0.0
    step = rng.uniform(0.006, 0.013)
    while p < m / SR - 0.05:
        sfx.place(pulses, np.array([1.0, -0.5]), float(p))
        p += step * rng.uniform(0.7, 1.4)
    f0 = rng.uniform(220, 520)
    c = dsp.svf(pulses + rng.standard_normal(m) * 0.01, sfx.glide(f0, f0 * rng.uniform(0.7, 1.4), m), 7.0, "bp")
    return c * np.sin(np.linspace(0, math.pi, m))


def lapping(rng):
    m = samples(rng.uniform(0.4, 0.9))
    tt = tvec(m)
    e = np.sin(np.linspace(0, math.pi, m)) ** 2
    x = dsp.svf(rng.standard_normal(m), sfx.glide(400, 1200, m), 1.2, "bp") * e
    return x


# --- the loops -------------------------------------------------------------

@loop("shore", 48)
def _shore(n, rng):
    x = waves(n, rng) * 1.0
    x += wind(n, rng, [300, 900], gust_rate=0.06) * 0.08
    x += events(n, rng, [call("seabird", 1.0, 2.5), call("seabird", 1.1, 3.0)], 7, 0.25, rev=0.25)
    return x


@loop("harbour", 48)
def _harbour(n, rng):
    x = waves(n, rng, (4.0, 6.0), size=0.6, fizz=0.4) * 0.6
    x += events(n, rng, [lapping], 30, 0.15)
    x += events(n, rng, [creak], 8, 0.08, rev=0.2)
    x += events(n, rng, [call("seabird", 1.0, 2.0), call("songbird", 0.8, 3.0)], 6, 0.25, rev=0.25)
    bell = np.zeros(samples(3))
    sfx.place(bell, sfx.SOUNDS["helm_bell"](), 0)
    x += events(n, rng, [lambda r: dsp.lowpass(bell, 2500)], 1, 0.08, rev=0.4)
    return x


@loop("woodland", 52)
def _woodland(n, rng):
    leaves = cnoise(n, rng, lambda f: dsp.hp_gain(900, 2)(f) * dsp.lp_gain(4000, 2)(f), True, 0.2)
    gust = slow(n, rng, 0.07, 0.15, 1.0)
    x = leaves * (gust ** 2)[:, None] * 0.15
    x += wind(n, rng, [250, 600], gust_rate=0.07) * 0.08
    x += events(n, rng, [call("songbird", 1.0, 1.5), call("songbird", 0.85, 2.0), call("songbird", 1.2, 2.5)], 18, 0.35, rev=0.3)
    x += events(n, rng, [call("owl", 1.6, 3.0)], 1, 0.15, rev=0.4)
    return x


@loop("marsh", 50)
def _marsh(n, rng):
    x = crickets(n, rng, 3, 0.03)
    hum = cnoise(n, rng, lambda f: dsp.bp_gain(4800, 4)(f), True, 0.2) * slow(n, rng, 0.1, 0.3, 1.0)[:, None] * 0.04
    x += hum
    x += events(n, rng, [frog], 26, 0.22, rev=0.25, lp=3000)
    x += events(n, rng, [lapping], 14, 0.12)
    x += events(n, rng, [call("duck", 1.0, 3.0), call("songbird", 0.7, 2.5)], 4, 0.2, rev=0.3)
    x += wind(n, rng, [400, 1200], gust_rate=0.05) * 0.05
    return x


@loop("reef", 46)
def _reef(n, rng):
    x = waves(n, rng, (5.0, 7.0), size=0.8, fizz=0.8) * 0.75
    x += events(n, rng, [lapping], 20, 0.12)
    x += wind(n, rng, [500, 1500], gust_rate=0.05) * 0.06
    x += events(n, rng, [call("songbird", 1.15, 2.0), call("seabird", 1.25, 2.5), call("squeak", 0.9, 3.0)], 10, 0.25, rev=0.3)
    return x


@loop("badlands", 50)
def _badlands(n, rng):
    x = wind(n, rng, [180, 450, 1100, 2600], q=0.8, gust_rate=0.09, depth=0.8, whistle=0.05) * 0.5
    x += events(n, rng, [call("insect", 0.8, 2.0)], 8, 0.15)
    x += events(n, rng, [call("seabird", 1.3, 4.0)], 2, 0.15, rev=0.5)  # a distant hawk
    return x


@loop("peaks", 50)
def _peaks(n, rng):
    x = wind(n, rng, [220, 600, 1500, 3500], q=0.9, gust_rate=0.11, depth=0.85, whistle=0.12) * 0.6
    x += events(n, rng, [chime], 1, 0.05, rev=0.6)
    return x


@loop("sky", 56)
def _sky(n, rng):
    x = wind(n, rng, [350, 900, 2200], q=0.7, gust_rate=0.06, depth=0.6, whistle=0.06) * 0.45
    x += events(n, rng, [chime], 7, 0.18, rev=0.6)
    return x


@loop("night", 48)
def _night(n, rng):
    x = crickets(n, rng, 5, 0.06)
    x += wind(n, rng, [300, 800], gust_rate=0.05) * 0.05
    x += events(n, rng, [call("owl", 1.0, 2.5)], 2, 0.3, rev=0.45)
    return x


def rope(rng):
    """A rope or line taking strain: a short dry stretch."""
    m = samples(rng.uniform(0.25, 0.6))
    g = sfx.grains(m, 350, 0.004, 600, 2500, rng) * np.sin(np.linspace(0, math.pi, m)) ** 2
    return g


def thunk(rng):
    """Something settling in a cupboard: a muffled wooden knock."""
    m = samples(0.25)
    t = tvec(m)
    f = rng.uniform(140, 260)
    return (np.sin(2 * math.pi * f * t) * np.exp(-t / 0.05) + dsp.lowpass(rng.standard_normal(m), 900) * np.exp(-t / 0.01) * 0.4)


@loop("ship_interior", 44)
def _ship(n, rng):
    # (the old loop was mostly a 55 Hz hum: a drone on headphones, nothing on
    # laptop speakers.) Now: a soft warm room tone, the engine far off through
    # the planks, the hull breathing in the wind, creaks, ropes and knocks.
    t = tvec(n)
    L = n / SR
    room = cnoise(n, rng, lambda f: pink(f) * dsp.hp_gain(90, 2)(f) * dsp.lp_gain(1800, 2)(f), True, 0.6)
    x = room * 0.12 * slow(n, rng, 0.05, 0.75, 1.0)[:, None]
    chuff_rate = round(2.2 * L) / L
    ch = (0.5 + 0.5 * np.cos(2 * math.pi * chuff_rate * t)) ** 6
    engine = cnoise(n, rng, lambda f: dsp.bp_gain(170, 1.2)(f), True, 0.9) * ch[:, None]
    x += engine * 0.06
    x += wind(n, rng, [220, 520], q=0.9, gust_rate=0.05, depth=0.8) * 0.05
    x += events(n, rng, [creak], 12, 0.9, rev=0.3)
    x += events(n, rng, [rope], 6, 0.1, rev=0.2)
    x += events(n, rng, [thunk], 3, 0.05, lp=1500, rev=0.3)
    return x


@loop("open_sea", 40)
def _open_sea(n, rng):
    x = wind(n, rng, [150, 400, 1000, 2500], q=0.6, gust_rate=0.1, depth=0.5) * 0.7
    # far below: the sea
    x += waves(n, rng, (3.0, 5.0), size=0.5, fizz=0.3) * 0.12
    # canvas flutter
    flap = cnoise(n, rng, lambda f: dsp.bp_gain(250, 1.0)(f), True, 0.7)
    t = tvec(n)
    L = n / SR
    fr = round(7 * L) / L
    x += flap * ((0.5 + 0.5 * np.sin(2 * math.pi * fr * t)) ** 6 * slow(n, rng, 0.08, 0, 1) ** 2)[:, None] * 0.25
    return x
