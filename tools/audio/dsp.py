"""Small DSP toolkit for Pelicarn's generated audio (numpy only).

Signals are float64 numpy arrays: mono shape (n,), stereo shape (n, 2).
Everything is deterministic: pass a numpy Generator (rng) for randomness.
"""
import math
import subprocess
import wave

import numpy as np

SR = 44100


def secs(n):
    return n / SR


def samples(seconds):
    return max(1, int(round(seconds * SR)))


def tvec(n):
    return np.arange(n) / SR


# --- envelopes ---------------------------------------------------------------

def env_ar(n, attack, release, curve=4.0):
    """Attack then exponential-ish release over the whole length."""
    t = tvec(n)
    a = max(attack, 1e-4)
    e = np.where(t < a, (t / a), 1.0)
    rel_start = a
    r = np.clip((t - rel_start) / max(release, 1e-4), 0.0, 1.0)
    e = e * np.exp(-curve * r) * (1.0 - r * 0.0)
    return e


def env_perc(n, attack, decay):
    """Short attack then exponential decay with time constant `decay` (s)."""
    t = tvec(n)
    a = max(attack, 1e-4)
    rise = np.clip(t / a, 0.0, 1.0)
    rise = np.sin(rise * math.pi / 2) ** 2
    return rise * np.exp(-np.maximum(t - a, 0.0) / max(decay, 1e-4))


def env_adsr(n, a, d, s, r, hold=None):
    """ADSR; the note is held for `hold` seconds (default: n - release)."""
    t = tvec(n)
    total = n / SR
    if hold is None:
        hold = max(total - r, a)
    e = np.empty(n)
    e[:] = s
    m = t < a
    e[m] = np.sin((t[m] / max(a, 1e-4)) * math.pi / 2) ** 2
    m = (t >= a) & (t < a + d)
    e[m] = 1.0 - (1.0 - s) * ((t[m] - a) / max(d, 1e-4))
    m = t >= hold
    level_at_hold = s if hold >= a + d else 1.0
    e[m] = level_at_hold * np.exp(-5.0 * (t[m] - hold) / max(r, 1e-4))
    return e


def fade(x, fin=0.005, fout=0.01):
    x = x.copy()
    n = x.shape[0]
    i = min(n, samples(fin))
    o = min(n, samples(fout))
    ramp_i = np.sin(np.linspace(0, math.pi / 2, i)) ** 2
    ramp_o = np.cos(np.linspace(0, math.pi / 2, o)) ** 2
    if x.ndim == 2:
        ramp_i = ramp_i[:, None]
        ramp_o = ramp_o[:, None]
    x[:i] *= ramp_i
    x[n - o:] *= ramp_o
    return x


# --- sources -----------------------------------------------------------------

def noise(n, rng):
    return rng.standard_normal(n)


def sine(freq, n, phase=0.0):
    """freq may be a scalar or an array (glides)."""
    if np.isscalar(freq):
        return np.sin(2 * math.pi * freq * tvec(n) + phase)
    ph = 2 * math.pi * np.cumsum(freq) / SR
    return np.sin(ph + phase)


def phase_of(freq, n):
    if np.isscalar(freq):
        return 2 * math.pi * freq * tvec(n)
    return 2 * math.pi * np.cumsum(freq) / SR


def glide(f0, f1, n, curve=1.0):
    r = np.linspace(0, 1, n) ** curve
    return f0 * (f1 / f0) ** r


def additive(freq, n, partials, phase_rng=None):
    """partials: list of (ratio, amp, decay_seconds or None)."""
    ph = phase_of(freq, n)
    t = tvec(n)
    out = np.zeros(n)
    for i, p in enumerate(partials):
        ratio, amp = p[0], p[1]
        dec = p[2] if len(p) > 2 else None
        off = phase_rng.uniform(0, 2 * math.pi) if phase_rng is not None else 0.0
        part = np.sin(ph * ratio + off) * amp
        if dec:
            part *= np.exp(-t / dec)
        out += part
    return out


# --- filters -----------------------------------------------------------------

def spectral(x, gain_fn):
    """Zero-phase filter by multiplying the spectrum by gain_fn(freqs)."""
    n = x.shape[0]
    nfft = 1 << int(math.ceil(math.log2(max(n, 2))))
    f = np.fft.rfftfreq(nfft, 1.0 / SR)
    g = gain_fn(f)
    X = np.fft.rfft(x, nfft, axis=0)
    if x.ndim == 2:
        g = g[:, None]
    return np.fft.irfft(X * g, nfft, axis=0)[:n]


def spectral_circular(x, gain_fn):
    """Like spectral(), but circular (no padding): keeps a loop seamless."""
    n = x.shape[0]
    f = np.fft.rfftfreq(n, 1.0 / SR)
    g = gain_fn(f)
    X = np.fft.rfft(x, axis=0)
    if x.ndim == 2:
        g = g[:, None]
    return np.fft.irfft(X * g, n, axis=0)


def lp_gain(fc, order=2):
    return lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def hp_gain(fc, order=2):
    return lambda f: 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** (2 * order))


def bp_gain(fc, q=1.0):
    def g(f):
        f = np.maximum(f, 1e-3)
        return 1.0 / np.sqrt(1.0 + q * q * (f / fc - fc / f) ** 2)
    return g


def lowpass(x, fc, order=2):
    return spectral(x, lp_gain(fc, order))


def highpass(x, fc, order=2):
    return spectral(x, hp_gain(fc, order))


def bandpass(x, fc, q=1.0):
    return spectral(x, bp_gain(fc, q))


def svf(x, cutoff, q=0.7, mode="lp"):
    """Time-varying state-variable filter (Chamberlin, 2x oversampled).
    cutoff: scalar or array (Hz). For short sounds (python loop)."""
    n = len(x)
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), (n,))
    fcoef = 2.0 * np.sin(np.pi * np.minimum(c, SR / 6.0) / (2 * SR))
    damp = 1.0 / q
    lp = bp = 0.0
    out = np.empty(n)
    xs = x.tolist()
    fs = fcoef.tolist()
    m = {"lp": 0, "bp": 1, "hp": 2}[mode]
    for i in range(n):
        f = fs[i]
        v = xs[i]
        for _ in range(2):
            lp += f * bp
            hp = v - lp - damp * bp
            bp += f * hp
        out[i] = lp if m == 0 else (bp if m == 1 else hp)
    return out


def onepole_lp(x, fc):
    a = math.exp(-2 * math.pi * fc / SR)
    y = np.empty_like(x)
    s = 0.0
    for i, v in enumerate(x.tolist()):
        s = (1 - a) * v + a * s
        y[i] = s
    return y


# --- space -------------------------------------------------------------------

def pan(mono, p=0.0):
    """Equal-power pan, p in [-1, 1]."""
    ang = (p + 1) * math.pi / 4
    return np.stack([mono * math.cos(ang), mono * math.sin(ang)], axis=1)


def balance(st, p=0.0):
    """Equal-power balance for a stereo signal, p in [-1, 1]; at the centre
    each side gets the same 0.707 gain that pan() gives a mono signal."""
    ang = (p + 1) * math.pi / 4
    return st * np.array([math.cos(ang), math.sin(ang)])


def to_stereo(x):
    return x if x.ndim == 2 else np.stack([x, x], axis=1) * math.sqrt(0.5)


_IR_CACHE = {}


def reverb_ir(seconds=2.2, damp=0.5, seed=7, predelay=0.012, width=1.0):
    """Stereo impulse response: decorrelated noise with frequency-dependent
    decay (highs die faster) and a few early reflections."""
    key = (round(seconds, 3), round(damp, 3), seed, round(predelay, 4), width)
    if key in _IR_CACHE:
        return _IR_CACHE[key]
    rng = np.random.default_rng(seed)
    n = samples(seconds * 1.3)
    t = tvec(n)
    ir = np.zeros((n, 2))
    bands = [(150, 0.6, 1.0), (600, 1.0, 1.0), (2500, 1.0, 0.75 - 0.35 * damp), (7000, 0.7, 0.5 - 0.3 * damp)]
    edges = [0, 300, 1200, 4500, 20000]
    for bi, (fc, amp, tfac) in enumerate(bands):
        lo, hi = edges[bi], edges[bi + 1]
        g = (lambda lo, hi: (lambda f: ((f >= lo) & (f < hi)).astype(float)))(lo, hi)
        for ch in range(2):
            nz = spectral(rng.standard_normal(n), g)
            t60 = seconds * max(tfac, 0.08)
            ir[:, ch] += amp * nz * np.exp(-6.9 * t / t60)
    # mid/side width
    mid = (ir[:, 0] + ir[:, 1]) * 0.5
    side = (ir[:, 0] - ir[:, 1]) * 0.5 * width
    ir = np.stack([mid + side, mid - side], axis=1)
    # soft onset
    onset = np.clip(t / 0.02, 0, 1)
    ir *= onset[:, None]
    # early reflections
    for k in range(6):
        d = samples(predelay + rng.uniform(0.003, 0.045))
        if d < n:
            ir[d, 0] += rng.uniform(0.2, 0.5) * (1 if rng.random() > 0.5 else -1)
            ir[d + samples(0.0011) if d + samples(0.0011) < n else d, 1] += rng.uniform(0.2, 0.5)
    pd = samples(predelay)
    ir = np.concatenate([np.zeros((pd, 2)), ir])
    ir /= np.sqrt(np.sum(ir ** 2) / 2)
    _IR_CACHE[key] = ir
    return ir


def convolve(x, ir):
    """FFT convolution; x mono or stereo, ir stereo. Returns stereo, length
    len(x) + len(ir) - 1."""
    xs = to_stereo(x) if x.ndim == 1 else x
    n = xs.shape[0] + ir.shape[0] - 1
    nfft = 1 << int(math.ceil(math.log2(n)))
    X = np.fft.rfft(xs, nfft, axis=0)
    H = np.fft.rfft(ir, nfft, axis=0)
    return np.fft.irfft(X * H, nfft, axis=0)[:n]


def reverb(x, wet=0.25, seconds=2.0, damp=0.5, seed=7, predelay=0.015, width=1.0, tail=True):
    """Return dry + wet in stereo; with tail=True the output is longer."""
    ir = reverb_ir(seconds, damp, seed, predelay, width)
    w = convolve(x, ir)
    dry = to_stereo(x) if x.ndim == 1 else x
    out = w * wet
    out[:dry.shape[0]] += dry * (1.0 - wet * 0.5)
    if not tail:
        out = out[:dry.shape[0]]
    return out


def reverb_circular(x, wet=0.25, seconds=2.0, damp=0.5, seed=7, predelay=0.015, width=1.0):
    """Reverb for a seamless loop: the tail wraps round to the start."""
    out = reverb(x, wet, seconds, damp, seed, predelay, width, tail=True)
    return fold_tail(out, x.shape[0])


def fold_tail(x, length):
    """Cut to `length` and add whatever is past the end back onto the start,
    so a loop that was rendered with ringing tails repeats seamlessly."""
    out = x[:length].copy()
    pos = length
    while pos < x.shape[0]:
        seg = x[pos:pos + length]
        out[:seg.shape[0]] += seg
        pos += length
    return out


def delay(x, time, feedback=0.3, mix=0.25, lp=4000.0):
    """Simple feedback echo (stereo ping-pong if stereo)."""
    xs = to_stereo(x) if x.ndim == 1 else x
    d = samples(time)
    taps = []
    out = xs.copy()
    cur = xs
    g = mix
    pad = np.zeros_like(xs)
    for k in range(1, 7):
        cur = lowpass(cur, lp, 1)
        shifted = np.concatenate([np.zeros((d * k, 2)), cur])[:xs.shape[0] + d * 6]
        if k % 2:
            shifted = shifted[:, ::-1]
        if out.shape[0] < shifted.shape[0]:
            out = np.concatenate([out, np.zeros((shifted.shape[0] - out.shape[0], 2))])
        out[:shifted.shape[0]] += shifted * g
        g *= feedback
        if g < 0.005:
            break
    return out


# --- dynamics / level --------------------------------------------------------

def db(x):
    return 20 * math.log10(max(x, 1e-12))


def from_db(d):
    return 10 ** (d / 20.0)


def peak(x):
    return float(np.max(np.abs(x))) if x.size else 0.0


def rms(x):
    return float(np.sqrt(np.mean(x ** 2))) if x.size else 0.0


def loudness(x):
    """Rough loudness proxy: RMS (dBFS) after a 100 Hz high-pass and a gentle
    presence lift, gated to ignore near-silence (like LUFS, but simpler)."""
    y = spectral(x, lambda f: hp_gain(100, 2)(f) * (1 + 0.5 * bp_gain(3000, 0.7)(f)))
    if y.ndim == 2:
        y = y.mean(axis=1) * math.sqrt(2)
    blk = samples(0.4)
    vals = []
    for i in range(0, len(y) - blk, blk // 2):
        r = rms(y[i:i + blk])
        if r > from_db(-60):
            vals.append(r * r)
    if not vals:
        return -120.0
    return db(math.sqrt(sum(vals) / len(vals)))


def soft_limit(x, ceiling_db=-1.2):
    """Gentle soft clipper; transparent below ~-6 dB of the ceiling."""
    c = from_db(ceiling_db)
    knee = c * 0.6
    a = np.abs(x)
    over = a > knee
    y = x.copy()
    y[over] = np.sign(x[over]) * (knee + (c - knee) * np.tanh((a[over] - knee) / (c - knee)))
    return y


def normalize(x, peak_db=-1.5):
    p = peak(x)
    if p <= 0:
        return x
    return x * (from_db(peak_db) / p)


def match_loudness(x, target, ceiling_db=-1.2):
    cur = loudness(x)
    y = x * from_db(target - cur)
    return soft_limit(y, ceiling_db)


def dc_block(x):
    return x - np.mean(x, axis=0)


# --- output ------------------------------------------------------------------

def write_wav(path, x):
    x = np.asarray(x)
    if x.ndim == 1:
        ch = 1
        data = x
    else:
        ch = 2
        data = x.reshape(-1)
    rng = np.random.default_rng(1)
    dither = (rng.random(data.shape) - rng.random(data.shape)) / 32768.0
    pcm = np.clip(np.round((data + dither) * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def encode_ogg(wav_path, ogg_path, quality=4):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path),
                    "-c:a", "libvorbis", "-q:a", str(quality), str(ogg_path)], check=True)
