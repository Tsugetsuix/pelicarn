"""Rendered instruments for the music sequencer. Each instrument renders one
note: render(midi, dur_seconds, vel, rng) returns a mono array (n,) or a
stereo array (n, 2). The sequencer pans mono notes and balances stereo ones.

Sound-quality notes (2026-12 sound pass):
- Everything acoustic gets a noise component (breath, bow, hammer, pick,
  mallet): pure sine stacks are what make generated music sound cheap.
- Pitch is never perfectly still: flutes scoop into the note, strings and
  pads drift a few cents, vibrato fades in late and wobbles in rate.
- Brightness follows velocity (louder = brighter) and opens up during the
  attack, the way real instruments do.
- Pads, strings, the felt piano and the electric piano are rendered in
  stereo (decorrelated left/right voices) so the mix has width without
  needing fake wideners on the master.
- `LEVEL` keeps each instrument at roughly the loudness the arrangements in
  music.py were balanced for; change a part's `gain` there, not this.
"""
import math

import numpy as np

from dsp import (SR, additive, bandpass, env_adsr, env_perc, highpass, lowpass,
                 noise, phase_of, samples, tvec, spectral, bp_gain, lp_gain, hp_gain)


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def _drift(n, rng, cents=3.0, rate=0.25):
    """Slow random pitch wander as a frequency multiplier (around 1.0)."""
    t = tvec(n)
    a = rng.uniform(0, 6.28, 3)
    r = rate * rng.uniform(0.7, 1.3, 3)
    w = (np.sin(2 * math.pi * r[0] * t + a[0]) + 0.6 * np.sin(2 * math.pi * r[1] * 1.7 * t + a[1])
         + 0.3 * np.sin(2 * math.pi * r[2] * 3.1 * t + a[2])) / 1.9
    return 2 ** (w * cents / 1200)


def _vibrato(n, rng, rate=5.2, depth=0.004, delay=0.25, rise=0.45):
    """Delayed, slightly irregular vibrato as a frequency multiplier."""
    t = tvec(n)
    amt = depth * np.clip((t - delay) / rise, 0, 1) ** 1.5
    rr = rate * (1 + 0.04 * np.sin(2 * math.pi * 0.7 * t + rng.uniform(0, 6)))
    ph = 2 * math.pi * np.cumsum(rr) / SR + rng.uniform(0, 6)
    return 1 + amt * np.sin(ph), amt * np.sin(ph)


def _pluck_core(f, n, pos, t0, bright, inharm, rng, maxf=9000.0, body=None):
    """Modal pluck: harmonics shaped by pluck position, higher ones decaying
    faster (the sound of a Karplus-Strong string, without the tuning error)."""
    t = tvec(n)
    out = np.zeros(n)
    k = 1
    while True:
        fk = f * k * math.sqrt(1 + inharm * k * k)
        if fk > maxf or k > 48:
            break
        amp = abs(math.sin(math.pi * k * pos)) / (k ** bright)
        tk = t0 / (1 + 0.09 * (k - 1) ** 1.5 * (f / 220.0) ** 0.5)
        ph = rng.uniform(0, 0.3)
        out += amp * np.sin(2 * math.pi * fk * t + ph) * np.exp(-t / tk)
        k += 1
    if body:
        out = spectral(out, body)
    return out


class Guitar:
    """Nylon-string guitar (warm, plucked near the middle, with a wooden body
    and a little finger/nail noise)."""
    name = "guitar"
    release = 0.12

    def __init__(self, decay=2.2, bright=0.85, pos=0.18):
        self.decay, self.bright, self.pos = decay, bright, pos

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        ring = max(dur, 0.25) + 0.6
        n = samples(min(ring, 4.0))
        t0 = self.decay * (220.0 / f) ** 0.35
        x = _pluck_core(f, n, self.pos + rng.uniform(-0.02, 0.02), t0, self.bright + 0.25 * (1 - vel), 0.00004, rng,
                        maxf=8000 + vel * 4000,
                        body=lambda fr: (1 + 0.7 * bp_gain(105, 3)(fr) + 0.4 * bp_gain(220, 2.5)(fr)
                                         + 0.25 * bp_gain(420, 2)(fr) + 0.18 * bp_gain(2600, 1.2)(fr)))
        t = tvec(n)
        # finger/nail noise: a short bright tick plus a softer flesh "thup"
        pk = samples(0.02)
        tick = highpass(noise(pk, rng), 2500) * np.exp(-tvec(pk) / 0.003) * 0.10 * (0.5 + vel)
        thup = bandpass(noise(pk, rng), 700, 1.2) * np.exp(-tvec(pk) / 0.006) * 0.08
        x[:pk] += tick + thup
        # damp after the note's length (finger lifts), with a faint squeak-free stop
        damp_at = dur + 0.05
        x *= np.where(t > damp_at, np.exp(-(t - damp_at) / 0.18), 1.0)
        return x * vel * 0.5


class Harp(Guitar):
    name = "harp"

    def __init__(self):
        super().__init__(decay=3.2, bright=1.6, pos=0.45)

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(min(3.0 + 220 / f, 5.0))
        t0 = 3.0 * (220.0 / f) ** 0.4
        x = _pluck_core(f, n, 0.3, t0, 1.05 + 0.2 * (1 - vel), 0.00002, rng, maxf=10000,
                        body=lambda fr: 1 + 0.3 * bp_gain(180, 1.5)(fr) + 0.15 * bp_gain(3000, 1)(fr))
        a = samples(0.004)
        x[:a] *= np.linspace(0, 1, a)
        # fingertip on gut string: soft, short
        k = samples(0.015)
        x[:k] += bandpass(noise(k, rng), 1800, 1.0) * np.exp(-tvec(k) / 0.004) * 0.05
        return x * vel * 0.38


class Kalimba:
    """Kalimba (thumb piano) or a soft yarn-mallet marimba."""
    name = "kalimba"

    def __init__(self, marimba=False):
        self.marimba = marimba

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        t_end = 2.4
        if self.marimba:
            d = 0.9 * (300 / f) ** 0.35
            parts = [(1, 1.0, d), (3.93, 0.22 + 0.15 * vel, 0.2 * d), (9.2, 0.05 * vel, 0.05), (1.003, 0.25, d * 1.6)]
            t_end = 2.0
        else:
            d = 1.2 * (400 / f) ** 0.3
            parts = [(1, 1.0, d), (5.93, 0.22 + 0.12 * vel, 0.14), (14.1, 0.07 * vel, 0.035),
                     (2.0, 0.06, 0.4), (3.01, 0.03, 0.2), (1.0015, 0.2, d * 1.4)]
        n = samples(t_end)
        x = additive(f, n, parts, rng)
        t = tvec(n)
        a = samples(0.002)
        x[:a] *= np.linspace(0, 1, a)
        if self.marimba:
            # yarn mallet: soft low thud
            k = samples(0.03)
            x[:k] += lowpass(noise(k, rng), 900) * np.exp(-tvec(k) / 0.006) * 0.18
        else:
            # thumb on metal tine: tiny click and a short wooden box resonance
            k = samples(0.012)
            x[:k] += bandpass(noise(k, rng), 3200, 1.5) * np.exp(-tvec(k) / 0.002) * 0.18
            x += np.sin(2 * math.pi * 260 * t) * np.exp(-t / 0.05) * 0.05 * vel
        return x * vel * (0.48 if self.marimba else 0.36)


class Bell:
    """Glassy celesta / music-box bell with a gentle beat between partials."""
    name = "bell"

    def __init__(self, decay=2.5, glass=False):
        self.decay, self.glass = decay, glass

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        d = self.decay * (500 / f) ** 0.3
        if self.glass:
            parts = [(1, 1.0, d), (1.0012, 0.35, d * 1.2), (2.0, 0.3, d * 0.6), (2.76, 0.18, d * 0.4),
                     (5.4, 0.08 * vel, d * 0.2), (8.93, 0.03 * vel, d * 0.1)]
        else:
            parts = [(1, 1.0, d), (1.001, 0.3, d), (2.0, 0.35, d * 0.5), (3.0, 0.15, d * 0.3),
                     (4.16, 0.1 * vel, d * 0.2), (5.43, 0.05 * vel, d * 0.12)]
        n = samples(min(d * 3, 6.0))
        x = additive(f, n, parts, rng)
        a = samples(0.003)
        x[:a] *= np.linspace(0, 1, a)
        k = samples(0.006)
        x[:k] += highpass(noise(k, rng), 4000) * np.exp(-tvec(k) / 0.0015) * 0.06
        return x * vel * 0.4


def _filtered_stack(f, n, rng, dets, kmax, tilt, cutoff, drift_cents, partial_wobble=0.06):
    """Sum of detuned harmonic voices, each harmonic weighted by 1/k^tilt and a
    time-varying 4-pole low-pass `cutoff` (array, Hz). One channel."""
    t = tvec(n)
    out = np.zeros(n)
    for det in dets:
        fm = f * 2 ** (det / 1200) * _drift(n, rng, drift_cents, 0.18)
        ph = phase_of(fm, n)
        k = 1
        while k <= kmax and k * f < 9000:
            g = 1.0 / np.sqrt(1.0 + (k * f / cutoff) ** 4)
            wob = 1 + partial_wobble * np.sin(2 * math.pi * rng.uniform(0.08, 0.35) * t + rng.uniform(0, 6.28))
            out += (1.0 / k ** tilt) * g * wob * np.sin(ph * k + rng.uniform(0, 6.28))
            k += 1
    return out / len(dets)


class Pad:
    """Soft warm pad in stereo: detuned voices through a slowly opening
    low-pass, a little breath on the airy one."""
    name = "pad"
    release = 1.6

    def __init__(self, bright=1.1, attack=1.0, airy=False):
        self.bright, self.attack, self.airy = bright, attack, airy

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + self.release)
        t = tvec(n)
        open_ = np.clip(t / (self.attack * 1.6), 0, 1) ** 0.7
        close = np.clip(1 - np.maximum(t - dur, 0) / self.release, 0.4, 1)
        cutoff = f * (1.4 + (3.2 + 2.5 * vel) * open_ * close)
        cutoff = np.minimum(cutoff, 5500.0)
        chans = []
        for dets in ((-9, 2, 7), (-6, -1, 10)):
            chans.append(_filtered_stack(f, n, rng, dets, 14, self.bright, cutoff, 3.0))
        out = np.stack(chans, axis=1)
        if self.airy:
            for c in range(2):
                out[:, c] += bandpass(noise(n, rng), min(f * 4, 6000), 0.8) * 0.05
        e = env_adsr(n, self.attack, 0.6, 0.85, self.release, hold=dur)
        return out * e[:, None] * vel * 0.16


class Flute:
    """Breathy wooden flute / tin whistle: pitch scoop into the note, late
    irregular vibrato with matching breath swell, breath noise that sits on
    the harmonics, and a chiff at the start."""
    name = "flute"
    release = 0.16

    def __init__(self, breath=0.07, vib=0.004, bright=0.0, chiff=0.5):
        self.breath, self.vib, self.bright, self.chiff = breath, vib, bright, chiff

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + self.release)
        t = tvec(n)
        scoop = 1 - (0.014 + 0.01 * rng.random()) * np.exp(-t / 0.045)
        vib_mult, vib_sig = _vibrato(n, rng, 5.0 + rng.uniform(-0.3, 0.3), self.vib if dur > 0.35 else self.vib * 0.3, 0.22, 0.5)
        fr = f * scoop * vib_mult * _drift(n, rng, 2.0, 0.3)
        ph = phase_of(fr, n)
        low = float(np.clip((900 - f) / 600, 0.2, 1.0))
        b = 0.55 + 0.45 * vel + self.bright
        amps = [1.0, 0.32 + 0.3 * low, 0.14 * b, 0.07 * b * b, 0.035 * b * b, 0.015 * b * b]
        x = np.zeros(n)
        for k, a in enumerate(amps, 1):
            if k * f > 9000:
                break
            x += a * np.sin(ph * k + 0.2 * k)
        # breath: noise focused round the harmonics plus a soft wide hiss
        def comb(fq, f=f):
            g = 0.18 + 0.0 * fq
            for k in range(1, 7):
                g = g + np.exp(-((fq - k * f) / (f * 0.07)) ** 2) / k ** 0.7
            return g * hp_gain(350, 2)(fq) * lp_gain(7500, 2)(fq)
        br = spectral(noise(n, rng), comb)
        br /= (np.std(br) + 1e-9)
        attack = 0.045 + 0.05 * (1 - vel)
        e = env_adsr(n, attack, 0.12, 0.82, self.release, hold=dur)
        e *= 1 + 0.08 * np.clip(t / max(dur, 0.1), 0, 1) + 3.0 * vib_sig  # breath pulses with the vibrato
        chiff = np.exp(-t / 0.028)
        breath_env = self.breath * (0.6 + 1.6 * chiff * self.chiff / 0.5)
        x = x + br * breath_env
        k = samples(0.04)
        x[:k] += bandpass(noise(k, rng), min(f * 3, 7000), 2.0) * np.exp(-tvec(k) / 0.01) * self.chiff * 0.25
        return x * e * vel * 0.27


class Reed:
    """Soft concertina / reed organ: two slightly detuned reeds that beat,
    a buzzy reed edge, bellows that breathe."""
    name = "reed"
    release = 0.15

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + self.release)
        t = tvec(n)
        out = np.zeros(n)
        for det in (-5, 5):
            ph = phase_of(f * 2 ** (det / 1200) * _drift(n, rng, 1.5, 0.4), n)
            for k in range(1, 16):
                if k * f > 7500:
                    break
                out += np.sin(ph * k + 0.3 * k) * (0.9 / k ** 1.15 if k % 2 else 0.55 / k ** 1.15)
        out = spectral(out, lambda fr: lp_gain(2400 + 1600 * vel, 2)(fr) * (1 + 0.5 * bp_gain(1300, 1.2)(fr)))
        out += highpass(noise(n, rng), 2500) * 0.02 * np.exp(-t / 0.05)
        e = env_adsr(n, 0.05 + 0.04 * (1 - vel), 0.2, 0.85, self.release, hold=dur)
        e *= 1 + 0.05 * np.sin(2 * math.pi * 4.3 * t + rng.uniform(0, 6))
        return out * e * vel * 0.075


class Piano:
    """Soft felt piano (the warm, close, intimate piano of cosy games):
    inharmonic struck strings in unison pairs/triples that beat gently,
    two-stage decay, felt-dark tone that brightens with velocity, hammer
    thump and damper. Stereo: the unison strings sit left to right."""
    name = "piano"
    release = 0.25

    def __init__(self, felt=0.7):
        self.felt = felt

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        T = float(np.clip(7.5 * (130.0 / f) ** 0.7, 0.9, 13.0))
        damped = m < 89
        length = dur + 0.5 if damped else T
        n = samples(min(length, T * 1.4, 7.0))
        t = tvec(n)
        B = float(np.clip(0.00022 * (f / 262.0) ** 0.9, 0.00004, 0.003))
        slope = 1.6 + 0.8 * self.felt - 0.8 * vel
        cents = [-0.8, 0.15, 0.9] if m >= 45 else [-0.6, 0.6]
        cents = [c * rng.uniform(0.6, 1.4) for c in cents]
        pans = np.linspace(-0.6, 0.6, len(cents))
        L = np.zeros(n)
        R = np.zeros(n)
        k = 1
        maxf = 4500 + 6000 * vel * (1 - 0.4 * self.felt)
        while k <= 36:
            fk = f * k * math.sqrt(1 + B * k * k)
            if fk > maxf:
                break
            a = abs(math.sin(math.pi * k / 8.3)) / k ** slope
            tk = T / (1 + 0.28 * (k - 1) ** 1.15)
            env = 0.72 * np.exp(-t / (tk * 0.2)) + 0.28 * np.exp(-t / tk)
            strings = cents if k <= 10 else cents[:2] if k <= 20 else cents[:1]
            for si, c in enumerate(strings):
                s = np.sin(2 * math.pi * fk * 2 ** (c / 1200) * t + rng.uniform(0, 6.28)) * (a * env / len(strings))
                p = pans[si] if len(strings) > 1 else 0.0
                L += s * math.cos((p + 1) * math.pi / 4) * 1.414
                R += s * math.sin((p + 1) * math.pi / 4) * 1.414
            k += 1
        out = np.stack([L, R], axis=1)
        # hammer felt thump and a soundboard knock
        h = samples(0.06)
        th = tvec(h)
        ham = lowpass(noise(h, rng), 900 + 1800 * vel) * np.exp(-th / 0.008) * 0.05 * vel
        knock = np.sin(2 * math.pi * 95 * th) * np.exp(-th / 0.03) * 0.05
        out[:h] += (ham + knock)[:, None]
        # damper after the key is released
        if damped:
            rel = dur + 0.02
            out *= np.where(t > rel, np.exp(-(t - rel) / 0.11), 1.0)[:, None]
            k2 = samples(0.08)
            j = samples(rel)
            if j + k2 < n:
                out[j:j + k2] += (lowpass(noise(k2, rng), 600) * np.exp(-tvec(k2) / 0.02) * 0.006)[:, None]
        a = samples(0.002)
        out[:a] *= np.linspace(0, 1, a)[:, None]
        return out * vel * 1.6


class EPiano:
    """Mellow FM electric piano with a soft tine and a gentle stereo tremolo."""
    name = "epiano"

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(min(dur + 1.2, 5.0))
        t = tvec(n)
        idx = (1.2 + 1.4 * vel) * np.exp(-t / 0.35) + 0.35
        mod = np.sin(2 * math.pi * f * t) * idx
        x = np.sin(2 * math.pi * f * t + mod)
        tine_f = min(f * 14, 9000)
        x += np.sin(2 * math.pi * tine_f * t) * np.exp(-t / 0.03) * (0.06 + 0.1 * vel)
        x += np.sin(2 * math.pi * f * 1.002 * t) * 0.25  # slight chorus beating
        e = np.exp(-t / (1.7 * (300 / f) ** 0.3))
        damp_at = dur + 0.05
        e *= np.where(t > damp_at, np.exp(-(t - damp_at) / 0.25), 1.0)
        a = samples(0.003)
        e[:a] *= np.linspace(0, 1, a)
        x = x * e
        trem = 0.22 * np.sin(2 * math.pi * 3.6 * t + rng.uniform(0, 6))
        out = np.stack([x * (1 + trem), x * (1 - trem)], axis=1)
        return out * vel * 0.23


class Bass:
    """Round plucked upright bass: string harmonics that die fast, a soft
    finger thump and a wooden body."""
    name = "bass"

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + 0.3)
        t = tvec(n)
        ph = phase_of(f, n)
        x = np.zeros(n)
        for k, (a, d) in enumerate(((1.0, 1.6), (0.45, 0.45), (0.2, 0.22), (0.1, 0.12), (0.05, 0.07), (0.025, 0.05)), 1):
            if k * f > 2500:
                break
            x += a * (0.7 + 0.5 * vel if k > 1 else 1.0) * np.sin(ph * k + 0.4 * k) * np.exp(-t / d)
        e = env_perc(n, 0.006, 2.0)
        e *= np.where(t > dur, np.exp(-(t - dur) / 0.08), 1.0)
        thump = samples(0.03)
        x[:thump] += lowpass(noise(thump, rng), 500) * np.exp(-tvec(thump) / 0.008) * 0.35
        x = spectral(x, lambda fr: 1 + 0.4 * bp_gain(120, 1.5)(fr))
        return x * e * vel * 0.46


class Strings(Pad):
    """Gentle bowed strings ensemble in stereo: several players per side,
    each with its own vibrato and drift, a bow that brightens as it bites,
    a little bow hair noise and a wooden body."""
    name = "strings"

    def __init__(self):
        super().__init__(bright=1.0, attack=0.45)

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + 0.9)
        t = tvec(n)
        bite = np.clip(t / 0.5, 0, 1)
        cutoff = np.minimum(f * (2.0 + (4.5 + 3 * vel) * bite) + 600, 7000.0)
        chans = []
        for dets in ((-10, -2, 6), (-5, 3, 11)):
            ch = np.zeros(n)
            for det in dets:
                vm, _ = _vibrato(n, rng, rng.uniform(4.6, 5.8), 0.0028, rng.uniform(0.15, 0.4), 0.5)
                fm = f * 2 ** (det / 1200) * vm * _drift(n, rng, 2.5, 0.2)
                ph = phase_of(fm, n)
                k = 1
                while k <= 18 and k * f < 9000:
                    g = 1.0 / np.sqrt(1.0 + (k * f / cutoff) ** 4)
                    ch += (1.0 / k ** 1.05) * g * np.sin(ph * k + rng.uniform(0, 6.28))
                    k += 1
            ch /= len(dets)
            ch += highpass(noise(n, rng), 3000) * 0.012 * (0.4 + bite * 0.6)
            chans.append(ch)
        out = np.stack(chans, axis=1)
        out = spectral(out, lambda fr: lp_gain(7500, 2)(fr) * (1 + 0.45 * bp_gain(280, 1.5)(fr) + 0.35 * bp_gain(1100, 1.2)(fr)
                                                                 + 0.25 * bp_gain(2800, 1.0)(fr)) * (1 - 0.35 * bp_gain(1600, 2.5)(fr)))
        e = env_adsr(n, 0.3 + 0.15 * (1 - vel), 0.3, 0.9, 0.9, hold=dur)
        return out * e[:, None] * vel * 0.11


# --- percussion -------------------------------------------------------------

def _grains(n, count, rng, lo, hi, glen=0.004):
    out = np.zeros(n)
    g = samples(glen)
    src = bandpass(noise(n + g, rng), math.sqrt(lo * hi), 0.8)
    for _ in range(count):
        p = int(rng.integers(0, max(1, n - g)))
        out[p:p + g] += src[p:p + g] * np.hanning(g) * rng.uniform(0.3, 1.0)
    return out


class Perc:
    name = "perc"

    def render(self, kind, vel, rng):
        if kind == "kick":       # soft felt kick
            n = samples(0.45)
            t = tvec(n)
            f = 50 + 65 * np.exp(-t / 0.03)
            x = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / 0.17)
            x += lowpass(noise(n, rng), 2000) * np.exp(-t / 0.004) * 0.15
            return x * vel * 0.6
        if kind == "frame":      # frame drum / bodhran
            n = samples(0.5)
            t = tvec(n)
            f = 82 + 45 * np.exp(-t / 0.025)
            x = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / 0.2)
            x += np.sin(2 * math.pi * 186 * t) * np.exp(-t / 0.07) * 0.2
            x += bandpass(noise(n, rng), 900, 0.8) * np.exp(-t / 0.025) * 0.4
            x += highpass(noise(n, rng), 3000) * np.exp(-t / 0.006) * 0.1
            return x * vel * 0.45
        if kind == "shaker":     # seeds in a gourd: a cloud of tiny grains
            n = samples(0.14)
            t = tvec(n)
            x = _grains(n, 70, rng, 4500, 11000, 0.003)
            e = np.sin(np.clip(t / 0.05, 0, 1) * math.pi / 2) * np.exp(-np.maximum(t - 0.045, 0) / 0.022)
            return highpass(x, 3500) * e * vel * 0.2
        if kind == "wood":       # woodblock / rim
            n = samples(0.15)
            t = tvec(n)
            fr = 820 * rng.uniform(0.98, 1.02)
            x = (np.sin(2 * math.pi * fr * t) + 0.5 * np.sin(2 * math.pi * fr * 1.67 * t)) * np.exp(-t / 0.025)
            x += bandpass(noise(n, rng), 2500, 1.0) * np.exp(-t / 0.003) * 0.3
            return x * vel * 0.18
        if kind == "brush":
            n = samples(0.3)
            t = tvec(n)
            x = _grains(n, 160, rng, 2000, 9000, 0.003) * np.exp(-t / 0.09)
            x += bandpass(noise(n, rng), 3500, 0.6) * np.exp(-t / 0.06) * 0.4
            return x * vel * 0.15
        if kind == "tri":        # tiny triangle / chime tick
            n = samples(1.2)
            t = tvec(n)
            x = sum(np.sin(2 * math.pi * fr * t) * a for fr, a in ((2637, 1), (2641, 0.5), (6900, 0.3), (8800, 0.15)))
            return x * np.exp(-t / 0.35) * vel * 0.045
        if kind == "tamb":
            n = samples(0.25)
            t = tvec(n)
            x = _grains(n, 40, rng, 6000, 12000, 0.006) * np.exp(-t / 0.08)
            x += bandpass(noise(n, rng), 7000, 1.5) * np.exp(-t / 0.05) * 0.5
            return x * vel * 0.16
        raise ValueError(kind)


INSTRUMENTS = {
    "guitar": Guitar(),
    "harp": Harp(),
    "kalimba": Kalimba(),
    "marimba": Kalimba(marimba=True),
    "bell": Bell(),
    "glass": Bell(decay=3.5, glass=True),
    "pad": Pad(),
    "airpad": Pad(bright=1.35, attack=1.8, airy=True),
    "flute": Flute(),
    "whistle": Flute(breath=0.045, vib=0.006, bright=0.35, chiff=0.8),
    "reed": Reed(),
    "piano": Piano(),
    "epiano": EPiano(),
    "bass": Bass(),
    "strings": Strings(),
}
PERC = Perc()
