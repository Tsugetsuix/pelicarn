"""Tiny composition + sequencing engine.

A track is a dict (see music.py): tempo, metre, key, a form made of
sections with chord progressions, and parts (melody, fingerpicking,
arpeggio, pad, bass, counter line, percussion). Melodies are composed by a
seeded phrase-based generator (motif, answer, contrast, cadence) that lands
chord tones on strong beats; everything else follows the chords.
"""
import math
import zlib

import numpy as np

import dsp
from dsp import SR, samples
from instruments import INSTRUMENTS, PERC

NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6,
        "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11],
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10],
    "lydian": [0, 2, 4, 6, 7, 9, 11],
}


class Key:
    def __init__(self, root, scale):
        self.root = NOTE[root]
        self.steps = SCALES[scale]

    def idx_to_midi(self, idx):
        o, d = divmod(idx, 7)
        return 12 * o + self.root + self.steps[d] + 12  # idx 0 = root in octave -1 + 12 => C0 region

    def midi_to_idx(self, m):
        """Nearest scale index at or below m."""
        best = None
        for idx in range((m - 24) * 7 // 12 - 8, (m * 7) // 12 + 8):
            if self.idx_to_midi(idx) <= m:
                best = idx
        return best

    def chord(self, token):
        """Chord token: degree 1..7, optional suffix .7 .9 .s2 .s4 .m (force
        minor 3rd) .M (force major 3rd) .b (flat root, e.g. 7.b = bVII).
        Returns (root_pc, [pitch classes]) with the root first."""
        parts = token.split(".")
        deg = int(parts[0]) - 1
        mods = parts[1:]
        idxs = [deg, deg + 2, deg + 4]
        if "s2" in mods:
            idxs[1] = deg + 1
        if "s4" in mods:
            idxs[1] = deg + 3
        if "7" in mods:
            idxs.append(deg + 6)
        if "9" in mods:
            idxs.append(deg + 8)
        pcs = [self.idx_to_midi(i) % 12 for i in idxs]
        shift = -1 if "b" in mods else 0
        pcs = [(p + shift) % 12 for p in pcs]
        if "m" in mods:
            pcs[1] = (pcs[0] + 3) % 12
        if "M" in mods:
            pcs[1] = (pcs[0] + 4) % 12
        return pcs[0], pcs


# --- rhythm library (onset, duration) in beats over a 2-bar phrase ----------

RHYTHMS = {
    4: [
        [(0, 1), (1, 0.5), (1.5, 0.5), (2, 1.5), (3.5, 0.5), (4, 1), (5, 1), (6, 2)],
        [(0, 1.5), (1.5, 0.5), (2, 1), (3, 1), (4, 0.5), (4.5, 0.5), (5, 1), (6, 2)],
        [(0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 1), (3, 1), (4, 3), (7, 1)],
        [(0, 2), (2, 0.5), (2.5, 0.5), (3, 1), (4, 1.5), (5.5, 0.5), (6, 2)],
        [(0, 1), (1, 1), (2, 1), (3, 0.5), (3.5, 0.5), (4, 2), (6, 1), (7, 1)],
        [(1, 0.5), (1.5, 0.5), (2, 1.5), (3.5, 0.5), (4, 0.5), (4.5, 0.5), (5, 1), (6, 2)],
    ],
    3: [
        [(0, 2), (2, 1), (3, 1), (4, 1), (5, 1)],
        [(0, 1), (1, 1), (2, 1), (3, 3)],
        [(0, 1.5), (1.5, 0.5), (2, 1), (3, 2), (5, 1)],
        [(0, 1), (1, 0.5), (1.5, 0.5), (2, 1), (3, 3)],
        [(1, 1), (2, 1), (3, 2), (5, 1)],
    ],
    6: [  # 6/8, beats are eighth notes
        [(0, 2), (2, 1), (3, 2), (5, 1), (6, 3), (9, 3)],
        [(0, 1), (1, 1), (2, 1), (3, 3), (6, 2), (8, 1), (9, 3)],
        [(0, 3), (3, 2), (5, 1), (6, 2), (8, 1), (9, 3)],
        [(0, 2), (2, 1), (3, 1), (4, 1), (5, 1), (6, 6)],
    ],
}
CADENCE = {
    4: [[(0, 1), (1, 1), (2, 1), (3, 1), (4, 4)], [(0, 1.5), (1.5, 0.5), (2, 2), (4, 4)]],
    3: [[(0, 2), (2, 1), (3, 3)], [(0, 1), (1, 1), (2, 1), (3, 3)]],
    6: [[(0, 2), (2, 1), (3, 3), (6, 6)], [(0, 3), (3, 3), (6, 6)]],
}


class Song:
    def __init__(self, spec):
        self.spec = spec
        self.key = Key(*spec["key"])
        self.bpb = spec.get("bpb", 4)
        self.beat = 60.0 / spec["tempo"] * spec.get("beat_unit", 1.0)
        self.rng = np.random.default_rng(spec.get("seed", 1))
        # flatten the form into bars
        self.bars = []  # list of (section_name, section_index, chord tokens in this bar)
        for si, (sec, label) in enumerate(spec["form"]):
            prog = spec["progressions"][sec]
            for bar in prog:
                self.bars.append((label, si, bar.split()))
        self.nbars = len(self.bars)
        self.length = self.nbars * self.bpb * self.beat
        self.events = []  # (time, part_index, kind, payload, dur, vel)

    def chord_at(self, bar, beat_in_bar):
        chords = self.bars[bar][2]
        per = self.bpb / len(chords)
        return self.key.chord(chords[min(int(beat_in_bar // per), len(chords) - 1)])

    def strong(self, beat_in_bar):
        b = beat_in_bar
        if self.bpb == 4:
            return b in (0, 2)
        if self.bpb == 3:
            return b == 0
        return b in (0, 3)

    # --- melody -------------------------------------------------------------
    def compose_melody(self, part, bar0, nbars, cache_key):
        lo, hi = part["range"]
        lo_i, hi_i = self.key.midi_to_idx(lo) + 1, self.key.midi_to_idx(hi)
        rng = np.random.default_rng(zlib.crc32(repr((self.spec["name"], cache_key)).encode()))
        rh = RHYTHMS[self.bpb]
        density = part.get("density", 1.0)
        notes = []
        phrase_beats = self.bpb * 2
        nphr = nbars // 2
        motif = None
        motif_rh = rh[rng.integers(len(rh))]
        cur = (lo_i + hi_i) // 2
        for ph in range(nphr):
            pb = bar0 + ph * 2
            last = ph == nphr - 1
            role = ["motif", "answer", "contrast", "cadence"][ph % 4] if nphr >= 4 else ["motif", "cadence"][min(ph, 1)]
            if role == "cadence":
                rhythm = CADENCE[self.bpb][rng.integers(len(CADENCE[self.bpb]))]
            elif role == "contrast":
                rhythm = rh[rng.integers(len(rh))]
            else:
                rhythm = motif_rh
            if density < 1.0 and role != "cadence":
                rhythm = [r for i, r in enumerate(rhythm) if i == 0 or rng.random() < density or r[1] >= 2]
            # contour target: arch up in the first half, settle down later
            peak = rng.integers(2, 5)
            steps = []
            for i, (on, du) in enumerate(rhythm):
                bar = pb + int(on // self.bpb)
                bib = on % self.bpb
                root, pcs = self.chord_at(bar, bib)
                frac = i / max(len(rhythm) - 1, 1)
                direction = 1 if frac < 0.5 else -1
                if role == "answer" and motif is not None and i < len(motif):
                    target = cur + motif[i] if i else cur
                else:
                    if i == 0:
                        target = cur + int(rng.integers(-2, 3))
                    else:
                        step = int(rng.choice([1, 1, 1, 2, 2, 3])) * direction
                        if rng.random() < 0.2:
                            step = -step
                        target = cur + step
                        if frac < 0.5 and target > (lo_i + hi_i) // 2 + peak:
                            target = cur - 1
                is_strong = self.strong(bib) or du >= self.bpb / 2 or i == len(rhythm) - 1
                final = i == len(rhythm) - 1 and role == "cadence"
                if target > hi_i:
                    target = max(lo_i, 2 * hi_i - target)
                if target < lo_i:
                    target = min(hi_i, 2 * lo_i - target)
                if not is_strong and target == cur:
                    target += -1 if target >= hi_i - 1 else (1 if target <= lo_i + 1 else direction)
                if final:
                    # land on the chord root (or its 3rd mid-section)
                    want = [pcs[0]] if last else [pcs[0], pcs[1]]
                    target = self._nearest_chord_tone(target, want)
                    if target > hi_i:
                        target -= 7
                    if target < lo_i:
                        target += 7
                elif is_strong:
                    target = self._nearest_chord_tone(target, pcs[:3])
                    if target > hi_i:
                        target = self._nearest_chord_tone(target - 4, pcs[:3])
                if abs(target - cur) > 5:  # no wild leaps
                    target = self._nearest_chord_tone(cur + (3 if target > cur else -3), pcs[:3])
                steps.append(target - cur)
                cur = target
                start = (pb * self.bpb + on)
                notes.append((start, du * part.get("legato", 0.95), self.key.idx_to_midi(cur), is_strong))
            if role == "motif":
                motif = steps
        return notes

    def _nearest_chord_tone(self, idx, pcs):
        best, bd = idx, 99
        for d in (0, -1, 1, -2, 2, -3, 3, -4, 4, -5, 5, -6, 6):
            if self.key.idx_to_midi(idx + d) % 12 in pcs:
                best = idx + d
                break
        return best

    # --- voicing -------------------------------------------------------------
    @staticmethod
    def voice(pcs, lo, hi, prev, nvoices):
        cands = [m for m in range(lo, hi + 1) if m % 12 in pcs]
        if not cands:
            return []
        chosen = []
        center = prev if prev else [lo + (hi - lo) * (i + 1) // (nvoices + 1) for i in range(nvoices)]
        used = set()
        for c in center[:nvoices]:
            opts = sorted(cands, key=lambda m: (m % 12 in used, abs(m - c)))
            m = opts[0]
            chosen.append(m)
            used.add(m % 12)
        return sorted(chosen)

    # --- building events ----------------------------------------------------
    def section_level(self, label):
        """Loudness of a section: intros and endings sit back, B sections lift.
        A track can set its own with spec["dynamics"] = {label: factor}."""
        dyn = self.spec.get("dynamics", {})
        if label in dyn:
            return dyn[label]
        low = label.lower()
        if low.startswith(("intro", "end", "out", "rest", "break")):
            return 0.82
        if low.startswith(("b", "c")):
            return 1.06
        return 1.0

    def build(self):
        sp = self.spec
        for pi, part in enumerate(sp["parts"]):
            sections = part.get("on")
            kind = part["type"]
            prev_voicing = None
            mel_cache = {}
            bar = 0
            for si, (sec, label) in enumerate(sp["form"]):
                nb = len(sp["progressions"][sec])
                # `on` lists the sections a part plays in, by index or by label
                active = sections is None or si in sections or label in sections
                self._sec_vel = self.section_level(label)
                if active:
                    if kind == "melody":
                        ck = part.get("tune", sec) + ":" + str(pi if part.get("own_tune") else "")
                        if ck not in mel_cache:
                            mel_cache[ck] = (bar, self.compose_melody(part, bar, nb, ck))
                        b0, notes = mel_cache[ck]
                        for (st, du, m, strong) in notes:
                            st2 = st - b0 * self.bpb + bar * self.bpb
                            # phrases swell to the middle and relax at the end
                            pos = ((st - b0 * self.bpb) % (2 * self.bpb)) / (2 * self.bpb)
                            arc = 0.9 + 0.16 * math.sin(math.pi * pos)
                            vel = part.get("vel", 0.8) * (1.0 if strong else 0.84) * arc
                            self.add(st2, pi, m + part.get("transpose", 0), du, vel)
                    elif kind == "notes":
                        # hand-written notes: (beat, midi or [midis], beats, vel)
                        for nt in part["notes"]:
                            ms = nt[1] if isinstance(nt[1], (list, tuple)) else [nt[1]]
                            for k, m in enumerate(ms):
                                vel = (nt[3] if len(nt) > 3 else 0.8) * part.get("vel", 1.0)
                                self.add(bar * self.bpb + nt[0] + k * part.get("strum", 0.0), pi, m, nt[2], vel, jitter=0.004)
                    else:
                        for b in range(bar, bar + nb):
                            prev_voicing = self.accomp(pi, part, b, prev_voicing)
                bar += nb
        return self

    def add(self, beat_pos, pi, pitch, dur_beats, vel, jitter=0.008):
        t = beat_pos * self.beat
        sw = self.spec.get("swing", 0.0)
        if sw and (beat_pos * 2) % 2 == 1:
            t += sw * self.beat * 0.5
        t += self.rng.normal(0, jitter)
        vel *= (1 + self.rng.normal(0, 0.07)) * getattr(self, "_sec_vel", 1.0)
        self.events.append((max(t, 0.0), pi, pitch, dur_beats * self.beat, float(np.clip(vel, 0.05, 1.2))))

    def accomp(self, pi, part, b, prev):
        kind = part["type"]
        bpb = self.bpb
        if kind == "pad":
            chords = self.bars[b][2]
            per = bpb / len(chords)
            every = part.get("every", 1)
            for ci in range(len(chords)):
                if b % every and ci == 0 and len(chords) == 1:
                    continue
                root, pcs = self.chord_at(b, ci * per)
                v = self.voice(pcs, *part["range"], prev, part.get("voices", 3))
                prev = v
                dur = per * (every if len(chords) == 1 else 1) * 0.98
                for m in v:
                    self.add(b * bpb + ci * per, pi, m, dur, part.get("vel", 0.6), jitter=0.0)
            return prev
        if kind == "bass":
            for (on, what, du) in part["pattern"]:
                root, pcs = self.chord_at(b, on)
                lo, hi = part["range"]
                r = lo + ((root - lo) % 12)
                m = {"r": r, "5": r + 7 if r + 7 <= hi else r - 5, "o": r + 12 if r + 12 <= hi + 5 else r,
                     "3": r + ((pcs[1] - root) % 12)}[what]
                self.add(b * bpb + on, pi, m, du, part.get("vel", 0.7), jitter=0.004)
            return prev
        if kind in ("pick", "arp"):
            pat = part["pattern"]
            for (on, voice) in pat:
                root, pcs = self.chord_at(b, on)
                lo, hi = part["range"]
                v = self.voice(pcs, lo, hi, prev, 4)
                prev = v
                if voice == "b":
                    m = part.get("bass_lo", lo - 12) + ((root - part.get("bass_lo", lo - 12)) % 12)
                else:
                    i = int(voice)
                    m = v[min(i, len(v) - 1)]
                du = part.get("ring", 1.0)
                vel = part.get("vel", 0.6) * (1.1 if voice == "b" else 1.0)
                self.add(b * bpb + on, pi, m, du, vel, jitter=0.006)
            return prev
        if kind == "counter":
            # slow line on chord 3rds/5ths, one or two notes per bar
            per = bpb / part.get("per_bar", 1)
            for k in range(part.get("per_bar", 1)):
                root, pcs = self.chord_at(b, k * per)
                lo, hi = part["range"]
                target = prev[0] if prev else (lo + hi) // 2
                cands = [m for m in range(lo, hi + 1) if m % 12 in (pcs[1], pcs[2] if len(pcs) > 2 else pcs[1])]
                m = min(cands, key=lambda c: abs(c - target)) if cands else target
                prev = [m]
                self.add(b * bpb + k * per, pi, m, per * 0.98, part.get("vel", 0.55), jitter=0.0)
            return prev
        if kind == "perc":
            steps_per_beat = part.get("steps_per_beat", 4)
            for inst, pat in part["pattern"].items():
                for s, ch in enumerate(pat):
                    if ch in "xX":
                        vel = part.get("vel", 0.7) * (1.0 if ch == "X" else 0.65)
                        if self.rng.random() < part.get("drop", 0.0):
                            continue
                        self.events.append((max(0.0, (b * bpb + s / steps_per_beat) * self.beat + self.rng.normal(0, 0.004)),
                                            pi, inst, 0.0, vel * (1 + self.rng.normal(0, 0.1)) * getattr(self, "_sec_vel", 1.0)))
            return prev
        raise ValueError(kind)

    # --- mixing -------------------------------------------------------------
    @staticmethod
    def part_eq(part):
        """Per-part EQ that keeps the low end clean: only the bass (and the
        bass strings of a fingerpicked part) own the bottom, pads and chord
        parts give way in the boxy 250-400 Hz region, leads get presence.
        A part can set hp= (Hz) to override the low cut."""
        kind = part["type"]
        inst = part.get("inst", "")
        if kind == "bass":
            hp, dip, pres, lp = 30, 0.0, 0.0, 3000
        elif kind == "pad" or inst in ("strings", "pad", "airpad"):
            hp, dip, pres, lp = 140, 0.3, 0.0, 16000
        elif kind == "melody" or kind == "notes":
            hp, dip, pres, lp = 170, 0.15, 0.25, 16000
        elif kind == "counter":
            hp, dip, pres, lp = 200, 0.2, 0.0, 16000
        else:  # pick / arp: keep the bass strings, thin the boxy mids
            hp, dip, pres, lp = 55, 0.22, 0.1, 16000
        hp = part.get("hp", hp)
        lp = part.get("lp", lp)

        def g(f):
            out = dsp.hp_gain(hp, 2)(f) * (1 - dip * dsp.bp_gain(320, 1.1)(f)) * (1 + pres * dsp.bp_gain(3200, 0.9)(f))
            if lp < 16000:
                out = out * dsp.lp_gain(lp, 2)(f)
            return out
        return g

    @staticmethod
    def glue(x, loop, ratio=2.0, max_gr_db=4.0, window=0.25):
        """Gentle mix-bus leveller: slow RMS detector, about 2:1 above the
        level that the loud quarter of the track reaches, at most a few dB.
        Circular for loops so the seam stays clean."""
        blk = 512
        n = x.shape[0]
        nb = int(math.ceil(n / blk))
        pad = np.zeros((nb * blk - n, 2))
        p = np.mean(np.concatenate([x, pad]) ** 2, axis=1).reshape(nb, blk).mean(axis=1)
        w = max(3, int(window * SR / blk))
        ker = np.hanning(2 * w + 1)
        ker /= ker.sum()
        if loop:
            P = np.fft.rfft(p)
            K = np.fft.rfft(np.roll(np.pad(ker, (0, nb - len(ker))), -w), nb) if nb > len(ker) else None
            sm = np.fft.irfft(P * K, nb) if K is not None else np.full(nb, p.mean())
        else:
            sm = np.convolve(np.pad(p, (w, w), mode="edge"), ker, mode="valid")
        lvl = 10 * np.log10(np.maximum(sm, 1e-12))
        active = lvl[lvl > lvl.max() - 40]
        thr = np.percentile(active, 70) if active.size else lvl.max()
        gr = np.clip((lvl - thr) * (1 - 1 / ratio), 0, max_gr_db)
        centers = (np.arange(nb) + 0.5) * blk
        gain = 10 ** (-np.interp(np.arange(n), centers, gr, period=n if loop else None) / 20)
        return x * gain[:, None]

    # --- render -------------------------------------------------------------
    def render(self, loop=True, tail=4.0):
        sp = self.spec
        total = samples(self.length + tail + 6.0)
        dry = np.zeros((total, 2))
        send = np.zeros((total, 2))
        cache = {}
        rng = np.random.default_rng(sp.get("seed", 1) + 99)
        for (t, pi, pitch, dur, vel) in self.events:
            part = sp["parts"][pi]
            if part["type"] == "perc":
                x = PERC.render(pitch, vel, rng)
            else:
                inst = INSTRUMENTS[part["inst"]]
                key = (part["inst"], pitch, round(dur, 2), int(rng.integers(3)), round(min(1.0, max(0.3, vel)) * 5) / 5)
                ekey = key + (pi,)
                if ekey not in cache:
                    # rendered at the (rounded) velocity so louder notes are brighter
                    x0 = inst.render(pitch, dur, key[4], np.random.default_rng(zlib.crc32(repr(key).encode())))
                    cache[ekey] = dsp.spectral(x0, self.part_eq(part))
                x = cache[ekey] * (vel / key[4])
            g = part.get("gain", 1.0)
            p = part.get("pan", 0.0)
            if part.get("spread"):
                p = float(np.clip(p + (pitch - 64) / 30.0 * part["spread"] if isinstance(pitch, int) else p + rng.uniform(-0.3, 0.3) * part["spread"], -0.9, 0.9))
            st = dsp.pan(x * g, p) if x.ndim == 1 else dsp.balance(x * g, p)
            i0 = samples(t)
            i1 = min(total, i0 + st.shape[0])
            dry[i0:i1] += st[:i1 - i0]
            send[i0:i1] += st[:i1 - i0] * part.get("rev", 0.3)
        rv = sp.get("reverb", {})
        ir = dsp.reverb_ir(rv.get("seconds", 2.6), rv.get("damp", 0.5), sp.get("seed", 1), rv.get("predelay", 0.02), rv.get("width", 1.0))
        wet = dsp.convolve(send, ir)[:total]
        mix = dry + wet * rv.get("level", 0.5)
        n = samples(self.length)
        if loop:
            out = dsp.fold_tail(mix, n)
        else:
            # trim trailing silence
            env = np.abs(mix).max(axis=1)
            last = np.nonzero(env > env.max() * dsp.from_db(-48))[0]
            end = min(total, (last[-1] + 1) if len(last) else n, samples(sp.get("max_len", 1e4)))
            out = dsp.fade(mix[:end], 0.002, min(1.2, end / SR * 0.3))
        # master: glue, then tone (low cut, a touch less box, gentle air shelf)
        out = self.glue(out, loop, max_gr_db=sp.get("glue_db", 3.5))
        # (measured: the old mixes were boxy round 500 Hz and fell off fast
        # above 4 kHz, about 8 dB darker than a typical acoustic mix at 8 kHz)
        air = sp.get("air", 1.4)
        tone = (lambda f: dsp.hp_gain(32, 2)(f) * (1 + 0.6 * dsp.hp_gain(2200, 1)(f)) * (1 + air * dsp.hp_gain(7000, 1)(f))
                * (1 - 0.3 * dsp.bp_gain(480, 0.9)(f)))
        out = dsp.spectral_circular(out, tone) if loop else dsp.spectral(out, tone)
        return dsp.dc_block(out)
