"""Numeric checks for generated audio (we can't listen, so we measure)."""
import numpy as np

import dsp


def band_energy(x):
    """Share of energy in low (<250 Hz), mid (250-4k) and high (>4k) bands."""
    m = x.mean(axis=1) if x.ndim == 2 else x
    m = m[: 1 << 20]
    spec = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / dsp.SR)
    tot = spec.sum() + 1e-12
    return (spec[f < 250].sum() / tot, spec[(f >= 250) & (f < 4000)].sum() / tot, spec[f >= 4000].sum() / tot)


def seam(x):
    """Loop seam jump relative to typical sample-to-sample change."""
    d = np.abs(np.diff(x, axis=0)).mean() + 1e-9
    j = np.abs(x[0] - x[-1]).max()
    return j / d


def report(name, x, loop=False):
    problems = []
    if not np.all(np.isfinite(x)):
        problems.append("NaN")
    pk = dsp.db(dsp.peak(x))
    if pk > -1.0:
        problems.append("PEAK")
    dc = float(np.abs(np.mean(x, axis=0)).max())
    if dc > 0.002:
        problems.append("DC")
    lo, mid, hi = band_energy(x)
    s = f"peak {pk:5.1f} dB  loud {dsp.loudness(x):5.1f}  bands {lo:.2f}/{mid:.2f}/{hi:.2f}"
    if loop:
        sm = seam(x)
        s += f"  seam {sm:.1f}"
        if sm > 6:
            problems.append("SEAM")
    if problems:
        s += "  !! " + ",".join(problems)
    return s
