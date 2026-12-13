"""Rendered instruments for the music sequencer. Each instrument renders one
note to a mono numpy array: render(midi, dur_seconds, vel, rng)."""
import math

import numpy as np

from dsp import (SR, additive, bandpass, env_adsr, env_perc, highpass, lowpass,
                 noise, phase_of, samples, tvec, sine, spectral, bp_gain, lp_gain)


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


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
    """Nylon-string guitar (warm, plucked near the middle)."""
    name = "guitar"
    release = 0.12

    def __init__(self, decay=2.2, bright=0.85, pos=0.18):
        self.decay, self.bright, self.pos = decay, bright, pos

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        ring = max(dur, 0.25) + 0.6
        n = samples(min(ring, 4.0))
        t0 = self.decay * (220.0 / f) ** 0.35
        x = _pluck_core(f, n, self.pos + rng.uniform(-0.02, 0.02), t0, self.bright, 0.00004, rng,
                        maxf=7000 + vel * 3000,
                        body=lambda fr: 1 + 0.6 * bp_gain(110, 2.5)(fr) + 0.35 * bp_gain(240, 2)(fr))
        # pick noise
        pk = samples(0.012)
        x[:pk] += highpass(noise(pk, rng), 1500) * np.linspace(1, 0, pk) * 0.08
        # damp after the note's length (finger lifts)
        t = tvec(n)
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
        x = _pluck_core(f, n, 0.3, t0, 1.15, 0.00002, rng, maxf=8000)
        a = samples(0.004)
        x[:a] *= np.linspace(0, 1, a)
        return x * vel * 0.45


class Kalimba:
    name = "kalimba"

    def __init__(self, marimba=False):
        self.marimba = marimba

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        if self.marimba:
            parts = [(1, 1.0, 0.9 * (300 / f) ** 0.3), (3.99, 0.25, 0.18), (9.9, 0.05, 0.05)]
            n = samples(1.8)
        else:
            parts = [(1, 1.0, 1.1 * (400 / f) ** 0.3), (5.95, 0.3, 0.15), (14.2, 0.1, 0.04), (2.0, 0.08, 0.4), (3.0, 0.04, 0.2)]
            n = samples(2.2)
        x = additive(f, n, parts)
        a = samples(0.002)
        x[:a] *= np.linspace(0, 1, a)
        click = samples(0.006)
        x[:click] += bandpass(noise(click, rng), 2500, 1.5) * np.linspace(1, 0, click) * 0.15
        return x * vel * 0.42


class Bell:
    """Glassy celesta / music-box bell."""
    name = "bell"

    def __init__(self, decay=2.5, glass=False):
        self.decay, self.glass = decay, glass

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        d = self.decay * (500 / f) ** 0.3
        if self.glass:
            parts = [(1, 1.0, d), (2.0, 0.3, d * 0.6), (2.76, 0.18, d * 0.4), (5.4, 0.08, d * 0.2), (8.93, 0.03, d * 0.1)]
        else:
            parts = [(1, 1.0, d), (2.0, 0.35, d * 0.5), (3.0, 0.15, d * 0.3), (4.16, 0.1, d * 0.2), (5.43, 0.05, d * 0.12)]
        n = samples(min(d * 3, 6.0))
        x = additive(f, n, parts, rng)
        a = samples(0.003)
        x[:a] *= np.linspace(0, 1, a)
        return x * vel * 0.3


class Pad:
    """Soft warm pad: detuned additive voices, slow swell, gentle movement."""
    name = "pad"
    release = 1.6

    def __init__(self, bright=1.35, attack=1.0, airy=False):
        self.bright, self.attack, self.airy = bright, attack, airy

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + self.release)
        t = tvec(n)
        out = np.zeros(n)
        for det in (-7, 0, 6):
            ff = f * 2 ** (det / 1200)
            ph = phase_of(ff, n)
            k = 1
            while k * ff < 5000 and k <= 14:
                amp = 1.0 / k ** self.bright
                wob = 1 + 0.25 * np.sin(2 * math.pi * (0.13 + 0.05 * k) * t + rng.uniform(0, 6.28))
                out += amp * np.sin(ph * k + rng.uniform(0, 6.28)) * wob
                k += 1
        out /= 3
        if self.airy:
            out += lowpass(highpass(noise(n, rng), f * 2), f * 6) * 0.04
        e = env_adsr(n, self.attack, 0.5, 0.85, self.release, hold=dur)
        return out * e * vel * 0.16


class Flute:
    """Breathy wooden flute / ocarina."""
    name = "flute"
    release = 0.18

    def __init__(self, breath=0.07, vib=0.004):
        self.breath, self.vib = breath, vib

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + self.release)
        t = tvec(n)
        vib_amt = self.vib * np.clip((t - 0.25) / 0.4, 0, 1)
        fr = f * (1 + vib_amt * np.sin(2 * math.pi * 5.1 * t + rng.uniform(0, 6)))
        ph = phase_of(fr, n)
        lowness = float(np.clip((900 - f) / 600, 0.2, 1.0))
        x = np.sin(ph) + 0.45 * lowness * np.sin(2 * ph) + 0.2 * lowness * np.sin(3 * ph) + 0.08 * np.sin(4 * ph) + 0.04 * np.sin(5 * ph)
        e = env_adsr(n, 0.07, 0.15, 0.8, self.release, hold=dur)
        # a little swell on long notes
        e *= 1 + 0.12 * np.clip(t / max(dur, 0.1), 0, 1)
        br = (bandpass(noise(n, rng), f * 1.5, 1.2) + highpass(noise(n, rng), 3000) * 0.15) * self.breath
        chiff = np.exp(-t / 0.03) * 0.5 + 0.5
        x = x + br * chiff * 3
        return x * e * vel * 0.28


class Reed:
    """Soft concertina / reed organ."""
    name = "reed"
    release = 0.15

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + self.release)
        t = tvec(n)
        out = np.zeros(n)
        for det in (-4, 4):
            ph = phase_of(f * 2 ** (det / 1200), n)
            for k in range(1, 12):
                if k * f > 6000:
                    break
                out += np.sin(ph * k + 0.3 * k) * (0.9 / k ** 1.3 if k % 2 else 0.5 / k ** 1.3)
        out = lowpass(out, 2600, 1)
        e = env_adsr(n, 0.06, 0.2, 0.85, self.release, hold=dur)
        e *= 1 + 0.06 * np.sin(2 * math.pi * 4.5 * t)
        return out * e * vel * 0.09


class EPiano:
    """Mellow FM electric piano."""
    name = "epiano"

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(min(dur + 1.2, 5.0))
        t = tvec(n)
        idx = (1.8 + vel) * np.exp(-t / 0.4) + 0.5
        mod = np.sin(2 * math.pi * f * t) * idx
        x = np.sin(2 * math.pi * f * t + mod)
        tine = np.sin(2 * math.pi * min(f * 14, 12000) * t) * np.exp(-t / 0.05) * 0.12
        x += tine
        e = np.exp(-t / (1.6 * (300 / f) ** 0.3))
        damp_at = dur + 0.05
        e *= np.where(t > damp_at, np.exp(-(t - damp_at) / 0.25), 1.0)
        a = samples(0.003)
        e[:a] *= np.linspace(0, 1, a)
        return x * e * vel * 0.3


class Bass:
    """Round plucked upright-ish bass."""
    name = "bass"

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + 0.3)
        t = tvec(n)
        ph = phase_of(f, n)
        x = np.sin(ph) + 0.35 * np.sin(2 * ph) * np.exp(-t / 0.3) + 0.12 * np.sin(3 * ph) * np.exp(-t / 0.15)
        e = env_perc(n, 0.008, 1.4)
        e *= np.where(t > dur, np.exp(-(t - dur) / 0.08), 1.0)
        thump = samples(0.02)
        x[:thump] += lowpass(noise(thump, rng), 600) * np.linspace(1, 0, thump) * 0.3
        return x * e * vel * 0.5


class Strings(Pad):
    """Gentle bowed strings ensemble (pad with vibrato and bow noise)."""
    name = "strings"

    def __init__(self):
        super().__init__(bright=1.35, attack=0.45)

    def render(self, m, dur, vel, rng):
        f = mtof(m)
        n = samples(dur + 0.9)
        t = tvec(n)
        out = np.zeros(n)
        for det in (-9, -2, 5, 11):
            vib = 1 + 0.003 * np.sin(2 * math.pi * (5.0 + det * 0.05) * t + rng.uniform(0, 6))
            ph = phase_of(f * 2 ** (det / 1200) * vib, n)
            for k in range(1, 16):
                if k * f > 6000:
                    break
                out += np.sin(ph * k + rng.uniform(0, 6)) / k ** 1.25
        out = spectral(out, lambda fr: lp_gain(5000, 2)(fr) * (1 + 0.5 * bp_gain(700, 1)(fr) + 0.3 * bp_gain(2500, 1)(fr)))
        e = env_adsr(n, 0.35, 0.3, 0.9, 0.9, hold=dur)
        return out / 4 * e * vel * 0.12


# --- percussion -------------------------------------------------------------

class Perc:
    name = "perc"

    def render(self, kind, vel, rng):
        if kind == "kick":       # soft felt kick
            n = samples(0.45)
            t = tvec(n)
            f = 48 + 70 * np.exp(-t / 0.035)
            x = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / 0.16)
            return x * vel * 0.6
        if kind == "frame":      # frame drum / bodhran
            n = samples(0.5)
            t = tvec(n)
            f = 85 + 40 * np.exp(-t / 0.03)
            x = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / 0.2)
            x += bandpass(noise(n, rng), 900, 0.8) * np.exp(-t / 0.03) * 0.4
            return x * vel * 0.45
        if kind == "shaker":
            n = samples(0.12)
            t = tvec(n)
            x = highpass(noise(n, rng), 5000, 2)
            e = np.sin(np.clip(t / 0.06, 0, 1) * math.pi / 2) * np.exp(-np.maximum(t - 0.05, 0) / 0.02)
            return x * e * vel * 0.12
        if kind == "wood":       # woodblock / rim
            n = samples(0.15)
            t = tvec(n)
            x = (np.sin(2 * math.pi * 820 * t) + 0.5 * np.sin(2 * math.pi * 1370 * t)) * np.exp(-t / 0.025)
            return x * vel * 0.18
        if kind == "brush":
            n = samples(0.3)
            t = tvec(n)
            x = bandpass(noise(n, rng), 3500, 0.6) * np.exp(-t / 0.08)
            return x * vel * 0.13
        if kind == "tri":        # tiny triangle / chime tick
            n = samples(1.2)
            t = tvec(n)
            x = sum(np.sin(2 * math.pi * fr * t) * a for fr, a in ((2637, 1), (6900, 0.3), (8800, 0.15)))
            return x * np.exp(-t / 0.35) * vel * 0.05
        if kind == "tamb":
            n = samples(0.25)
            t = tvec(n)
            x = bandpass(noise(n, rng), 7000, 1.5) * np.exp(-t / 0.07)
            return x * vel * 0.12
        raise ValueError(kind)


INSTRUMENTS = {
    "guitar": Guitar(),
    "harp": Harp(),
    "kalimba": Kalimba(),
    "marimba": Kalimba(marimba=True),
    "bell": Bell(),
    "glass": Bell(decay=3.5, glass=True),
    "pad": Pad(),
    "airpad": Pad(bright=1.6, attack=1.8, airy=True),
    "flute": Flute(),
    "whistle": Flute(breath=0.04, vib=0.006),
    "reed": Reed(),
    "epiano": EPiano(),
    "bass": Bass(),
    "strings": Strings(),
}
PERC = Perc()
