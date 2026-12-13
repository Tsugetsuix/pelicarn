"""Pelicarn's music: track definitions for the sequencer.

Every looping track is rendered with its tails folded back to the start, so
it repeats without a seam. Change notes/progressions here and run
`python3 build.py music` again.
"""
from sequencer import Song

# Fingerpicking / accompaniment patterns: (beat, voice) where "b" is the bass
# (chord root, low) and 0..3 are chord tones from low to high.
PICK_68 = [(0, "b"), (1, "1"), (2, "2"), (3, "0"), (4, "2"), (5, "1")]
PICK_44 = [(0, "b"), (0.5, "1"), (1, "2"), (1.5, "3"), (2, "0"), (2.5, "2"), (3, "1"), (3.5, "3")]
PICK_44_SLOW = [(0, "b"), (1, "1"), (1.5, "2"), (2, "3"), (3, "1")]
WALTZ = [(0, "b"), (1, "1"), (1.5, "2"), (2, "1")]
ARP_UP = [(0, "0"), (0.5, "1"), (1, "2"), (1.5, "3"), (2, "2"), (2.5, "1"), (3, "0"), (3.5, "2")]

TRACKS = {}


def track(fn):
    TRACKS[fn.__name__] = fn
    return fn


@track
def title():
    """Pelicarn's theme: a gentle hymn-like tune on flute over harp and strings,
    the felt piano answering in the B section."""
    prog_a = ["1", "5", "6", "4", "1", "4", "2.7", "5.s4 5"]
    prog_b = ["6", "3", "4", "1", "6", "4", "5.s4", "5"]
    return dict(
        name="title", tempo=76, bpb=4, key=("G", "major"), seed=11,
        form=[("I", "intro"), ("A", "A"), ("B", "B"), ("A", "A2"), ("O", "out")],
        progressions={"I": ["1", "4.9", "1", "5.s4"], "A": prog_a, "B": prog_b, "O": ["4.9", "4", "1", "1"]},
        reverb=dict(seconds=3.2, damp=0.4, level=0.55),
        parts=[
            dict(type="pick", inst="harp", range=(55, 76), bass_lo=43, pattern=PICK_44, vel=0.55, gain=0.9, rev=0.45, spread=0.6),
            dict(type="pad", inst="strings", range=(50, 72), voices=3, vel=0.5, gain=0.9, rev=0.6),
            dict(type="melody", inst="flute", range=(67, 86), vel=0.75, gain=1.0, pan=0.1, rev=0.35, on=["A", "A2"], tune="A"),
            dict(type="melody", inst="whistle", range=(69, 88), vel=0.65, gain=0.85, pan=-0.15, rev=0.45, on=["B"]),
            dict(type="counter", inst="piano", range=(67, 81), per_bar=2, vel=0.5, gain=0.75, pan=0.25, rev=0.5, on=["B"]),
            dict(type="counter", inst="glass", range=(79, 91), per_bar=2, vel=0.4, gain=0.45, pan=0.4, rev=0.6, on=["A2"]),
            dict(type="bass", inst="bass", range=(36, 50), pattern=[(0, "r", 2.8), (3, "5", 0.9)], vel=0.55, gain=0.8, rev=0.1, on=["A", "B", "A2"]),
            dict(type="perc", pattern={"tri": "x..............."}, vel=0.5, gain=0.7, rev=0.5, on=["B"]),
        ],
    )


@track
def day_hearthwater():
    """Northern coastal folk in 6/8: guitar, tin whistle, concertina, frame drum.
    A quiet break in the middle (guitar and harp) before the tune returns."""
    return dict(
        name="day_hearthwater", tempo=192, bpb=6, key=("D", "mixolydian"), seed=21,
        form=[("I", "intro"), ("A", "A"), ("A", "A2"), ("B", "B"), ("A", "A3"),
              ("C", "break"), ("B", "B2"), ("A", "A4"), ("I", "end")],
        progressions={"I": ["1", "7.b", "1", "1"],
                      "A": ["1", "1", "4", "1", "1", "7", "4", "5.m 1"],
                      "B": ["4", "1", "7", "1", "4", "1", "6.m", "5.m"],
                      "C": ["6", "4", "1", "7", "6", "4", "5.m", "5.m"]},
        reverb=dict(seconds=2.2, damp=0.5, level=0.45),
        parts=[
            dict(type="pick", inst="guitar", range=(50, 69), bass_lo=38, pattern=PICK_68, vel=0.6, gain=1.0, rev=0.3, pan=-0.2, ring=1.6),
            dict(type="melody", inst="whistle", range=(69, 88), vel=0.75, gain=0.8, pan=0.15, rev=0.35, on=["A", "A2", "A3", "A4"], tune="A"),
            dict(type="melody", inst="reed", range=(62, 79), vel=0.8, gain=1.0, pan=0.25, rev=0.3, on=["B", "B2"], tune="B"),
            dict(type="melody", inst="harp", range=(62, 81), vel=0.7, gain=0.9, pan=0.3, rev=0.45, on=["break"], density=0.8),
            dict(type="counter", inst="reed", range=(57, 67), per_bar=1, vel=0.5, gain=0.55, pan=-0.3, rev=0.4, on=["A2", "A3", "A4"]),
            dict(type="bass", inst="bass", range=(38, 50), pattern=[(0, "r", 2.6), (3, "5", 2.6)], vel=0.5, gain=0.6, rev=0.1,
                 on=["A", "A2", "B", "A3", "B2", "A4"]),
            dict(type="perc", steps_per_beat=1, pattern={"frame": "X..x..", "shaker": ".x.xx."}, vel=0.55, gain=0.8, rev=0.2,
                 on=["A2", "B", "A3", "B2", "A4"], drop=0.08),
        ],
    )


@track
def day_greenmantle():
    """Woodland pastoral waltz: guitar, wooden flute, kalimba, soft strings."""
    return dict(
        name="day_greenmantle", tempo=100, bpb=3, key=("F", "major"), seed=31,
        form=[("I", "intro"), ("A", "A"), ("B", "B"), ("A", "A2"), ("C", "C"), ("A", "A3"),
              ("A", "break"), ("B", "B2"), ("A", "A4"), ("I", "out")],
        progressions={"I": ["1", "4", "1", "5.s4"],
                      "A": ["1", "3.m", "4", "1", "6", "2", "5.s4", "5"],
                      "B": ["4", "5", "3.m", "6", "2", "5", "1", "1"],
                      "C": ["6", "6", "4", "4", "1", "1", "5", "5.s4"]},
        reverb=dict(seconds=2.6, damp=0.45, level=0.5),
        parts=[
            dict(type="pick", inst="guitar", range=(53, 70), bass_lo=41, pattern=WALTZ, vel=0.55, gain=1.0, rev=0.3, pan=-0.15, ring=1.2),
            dict(type="melody", inst="flute", range=(65, 84), vel=0.75, gain=0.95, pan=0.15, rev=0.4, on=["A", "A2", "A3", "A4"], tune="A"),
            dict(type="melody", inst="kalimba", range=(72, 89), vel=0.8, gain=1.0, pan=0.3, rev=0.4, on=["B", "B2"], density=0.9, tune="B"),
            dict(type="melody", inst="flute", range=(62, 79), vel=0.7, gain=0.9, pan=0.1, rev=0.45, on=["C"], density=0.7),
            dict(type="melody", inst="piano", range=(65, 84), vel=0.6, gain=0.9, pan=0.05, rev=0.45, on=["break"], density=0.75, tune="A"),
            dict(type="pad", inst="strings", range=(53, 72), voices=3, vel=0.45, gain=0.8, rev=0.6, on=["B", "A2", "C", "A3", "B2", "A4"], every=2),
            dict(type="counter", inst="harp", range=(70, 82), per_bar=1, vel=0.45, gain=0.6, pan=-0.35, rev=0.5, on=["A2", "C", "A4"]),
            dict(type="bass", inst="bass", range=(36, 50), pattern=[(0, "r", 2.7)], vel=0.55, gain=0.75, rev=0.1,
                 on=["A", "B", "A2", "C", "A3", "B2", "A4"]),
            dict(type="perc", steps_per_beat=2, pattern={"wood": "..x.x.", "shaker": ".x.x.x"}, vel=0.4, gain=0.6, rev=0.35,
                 on=["A2", "A3", "A4"], drop=0.15),
        ],
    )


@track
def day_sunspill():
    """Warm sunny marimba groove: kalimba tune, offbeat guitar, shaker, soft kick,
    with a drum-less break where the flute takes over."""
    return dict(
        name="day_sunspill", tempo=98, bpb=4, key=("G", "mixolydian"), seed=41, swing=0.12,
        form=[("I", "intro"), ("A", "A"), ("A", "A2"), ("B", "B"), ("A", "A3"),
              ("C", "break"), ("B", "B2"), ("A", "A4"), ("I", "end")],
        progressions={"I": ["1", "7.b", "4", "1"],
                      "A": ["1", "4", "1", "5.m", "1", "4", "7", "1"],
                      "B": ["4", "4", "1", "1", "2.m", "4", "5.s4", "5"],
                      "C": ["4", "7", "1", "1", "4", "7", "5.s4", "5"]},
        reverb=dict(seconds=2.0, damp=0.5, level=0.4),
        parts=[
            dict(type="arp", inst="marimba", range=(55, 74), pattern=[(0, "0"), (0.75, "2"), (1.5, "1"), (2, "3"), (2.75, "1"), (3.5, "2")], vel=0.55, gain=0.9, rev=0.25, pan=-0.25, ring=0.5),
            dict(type="pick", inst="guitar", range=(55, 72), bass_lo=43, pattern=[(0.5, "1"), (0.5, "2"), (1.5, "1"), (1.5, "2"), (2.5, "1"), (2.5, "2"), (3.5, "1"), (3.5, "3")], vel=0.4, gain=0.7, rev=0.2, pan=0.3, ring=0.35,
                 on=["A", "A2", "B", "A3", "B2", "A4"]),
            dict(type="melody", inst="kalimba", range=(67, 86), vel=0.85, gain=1.0, pan=0.1, rev=0.35, on=["A", "A2", "A3", "A4"], tune="A"),
            dict(type="melody", inst="flute", range=(67, 84), vel=0.7, gain=0.9, pan=0.0, rev=0.4, on=["B", "B2"], tune="B"),
            dict(type="melody", inst="flute", range=(62, 79), vel=0.65, gain=0.85, pan=-0.05, rev=0.5, on=["break"], density=0.7),
            dict(type="pad", inst="pad", range=(55, 71), voices=3, vel=0.4, gain=0.7, rev=0.6, on=["break"]),
            dict(type="bass", inst="bass", range=(36, 50), pattern=[(0, "r", 1.2), (1.5, "5", 0.4), (2, "o", 0.8), (3, "5", 0.5), (3.5, "r", 0.4)], vel=0.6, gain=0.8, rev=0.05,
                 on=["A", "A2", "B", "A3", "B2", "A4"]),
            dict(type="perc", pattern={"shaker": "x.xxx.xxx.xxx.xx", "kick": "X.........X.....", "wood": "......x.......x."}, vel=0.55, gain=0.75, rev=0.2,
                 on=["A", "A2", "B", "A3", "B2", "A4"], drop=0.06),
        ],
    )


@track
def day_frostcrown():
    """Sparse, glassy mountain air: glass bells, slow harp, breathing pad, and a
    felt piano that sings the tune once, quietly."""
    return dict(
        name="day_frostcrown", tempo=66, bpb=4, key=("E", "minor"), seed=51,
        form=[("A", "A"), ("B", "B"), ("A", "A2"), ("A", "break"), ("B", "B2")],
        progressions={"A": ["1", "6", "3", "7", "1", "6", "4.m", "5.s4"],
                      "B": ["6", "7", "3", "3", "6", "7", "1.9", "1"]},
        reverb=dict(seconds=4.0, damp=0.25, level=0.65, predelay=0.04),
        parts=[
            dict(type="pad", inst="airpad", range=(52, 71), voices=3, vel=0.6, gain=1.0, rev=0.7),
            dict(type="pick", inst="harp", range=(52, 76), bass_lo=40, pattern=[(0, "b"), (1.5, "2"), (2.5, "3"), (3, "1")], vel=0.45, gain=0.8, rev=0.6, spread=0.7,
                 on=["A", "B", "A2", "B2"]),
            dict(type="melody", inst="glass", range=(76, 93), vel=0.7, gain=0.8, pan=0.2, rev=0.7, density=0.55, on=["A", "A2"], tune="A"),
            dict(type="melody", inst="flute", range=(64, 81), vel=0.6, gain=0.7, pan=-0.1, rev=0.6, density=0.6, on=["B", "B2"], tune="B"),
            dict(type="melody", inst="piano", range=(64, 84), vel=0.55, gain=0.9, pan=0.0, rev=0.65, density=0.6, on=["break"], tune="A"),
            dict(type="counter", inst="glass", range=(79, 91), per_bar=1, vel=0.35, gain=0.4, pan=-0.4, rev=0.8, on=["B2"]),
            dict(type="perc", pattern={"tri": "x..............."}, vel=0.4, gain=0.6, rev=0.8, on=["B", "B2"], drop=0.4),
        ],
    )


@track
def day_skyreach():
    """Airy and dreamy, floating above the clouds: lydian harp arpeggios and a whistle."""
    return dict(
        name="day_skyreach", tempo=72, bpb=4, key=("Eb", "lydian"), seed=61,
        form=[("I", "intro"), ("A", "A"), ("B", "B"), ("A", "A2"), ("B", "break"), ("A", "A3")],
        progressions={"I": ["1", "2", "1", "2"],
                      "A": ["1", "2", "7.m", "3.m", "6", "2", "4.9", "5.s4"],
                      "B": ["4", "5", "3.m", "6", "4", "2", "1.9", "2"]},
        reverb=dict(seconds=4.2, damp=0.3, level=0.6, predelay=0.03),
        parts=[
            dict(type="pad", inst="airpad", range=(51, 70), voices=3, vel=0.55, gain=1.0, rev=0.7),
            dict(type="arp", inst="harp", range=(58, 82), pattern=ARP_UP, vel=0.45, gain=0.75, rev=0.55, spread=0.8, ring=1.0,
                 on=["intro", "A", "B", "A2", "A3"]),
            dict(type="melody", inst="whistle", range=(70, 89), vel=0.65, gain=0.8, pan=0.1, rev=0.55, on=["A", "A2", "A3"], tune="A"),
            dict(type="melody", inst="glass", range=(75, 94), vel=0.6, gain=0.7, pan=-0.2, rev=0.7, on=["B"], density=0.7, tune="B"),
            dict(type="melody", inst="piano", range=(67, 86), vel=0.55, gain=0.85, pan=0.0, rev=0.6, on=["break"], density=0.65, tune="B"),
            dict(type="counter", inst="bell", range=(82, 94), per_bar=1, vel=0.4, gain=0.45, pan=0.45, rev=0.7, on=["B", "A2"]),
            dict(type="bass", inst="bass", range=(34, 48), pattern=[(0, "r", 3.8)], vel=0.45, gain=0.7, rev=0.2, on=["A", "B", "A2", "A3"]),
        ],
    )


@track
def night():
    """Night calm: a soft felt piano, kalimba lullaby, warm pad; in the middle
    the piano plays alone for a while."""
    return dict(
        name="night", tempo=64, bpb=4, key=("F", "major"), seed=71,
        form=[("A", "A"), ("B", "B"), ("A", "A2"), ("C", "break"), ("A", "A3")],
        progressions={"A": ["6", "4", "1", "5", "6", "4", "2.7", "5.s4"],
                      "B": ["4.9", "3.m", "6", "1", "2.7", "5", "4", "4"],
                      "C": ["4.9", "1", "6", "5.s4", "4.9", "1", "2.7", "5.s4"]},
        reverb=dict(seconds=3.4, damp=0.55, level=0.5),
        air=1.0,
        parts=[
            dict(type="pick", inst="piano", range=(53, 72), bass_lo=41, pattern=PICK_44_SLOW, vel=0.42, gain=0.9, rev=0.45, spread=0.35, ring=1.6),
            dict(type="pad", inst="pad", range=(53, 70), voices=3, vel=0.42, gain=0.75, rev=0.7, on=["A", "B", "A2", "A3"]),
            dict(type="melody", inst="kalimba", range=(69, 86), vel=0.65, gain=0.85, pan=0.2, rev=0.55, density=0.75, on=["A", "A2", "A3"], tune="A"),
            dict(type="melody", inst="flute", range=(64, 79), vel=0.55, gain=0.7, pan=-0.15, rev=0.6, density=0.6, on=["B"], tune="B"),
            dict(type="melody", inst="piano", range=(67, 84), vel=0.5, gain=0.85, pan=0.1, rev=0.55, density=0.6, on=["break"]),
            dict(type="bass", inst="bass", range=(33, 46), pattern=[(0, "r", 3.5)], vel=0.4, gain=0.7, rev=0.15, on=["A", "B", "A2", "A3"]),
            dict(type="perc", pattern={"tri": "x..............."}, vel=0.3, gain=0.5, rev=0.8, drop=0.5, on=["A", "B", "A2", "A3"]),
        ],
    )


@track
def voyage():
    """Flying: moving guitar, strings, flute tune, frame drum, a sense of wind and distance."""
    return dict(
        name="voyage", tempo=104, bpb=4, key=("D", "major"), seed=81,
        form=[("I", "intro"), ("A", "A"), ("A", "A2"), ("B", "B"), ("A", "A3"), ("B", "B2"), ("A", "A4")],
        progressions={"I": ["1", "5", "4", "4"],
                      "A": ["1", "5", "6", "4", "1", "5", "4", "4"],
                      "B": ["6", "4", "1", "5", "6", "4", "2", "5.s4"]},
        reverb=dict(seconds=2.6, damp=0.45, level=0.45),
        parts=[
            dict(type="pick", inst="guitar", range=(50, 71), bass_lo=38, pattern=PICK_44, vel=0.55, gain=0.95, rev=0.3, pan=-0.2, ring=0.9),
            dict(type="pad", inst="strings", range=(54, 74), voices=3, vel=0.5, gain=0.85, rev=0.55, on=["A2", "B", "A3", "B2", "A4"]),
            dict(type="melody", inst="flute", range=(67, 86), vel=0.8, gain=0.95, pan=0.15, rev=0.35, on=["A", "A2", "A3", "A4"], tune="A"),
            dict(type="melody", inst="whistle", range=(71, 90), vel=0.7, gain=0.8, pan=0.0, rev=0.4, on=["B"], tune="B"),
            dict(type="melody", inst="piano", range=(67, 86), vel=0.6, gain=0.85, pan=-0.05, rev=0.45, on=["B2"], tune="B"),
            dict(type="counter", inst="harp", range=(66, 78), per_bar=2, vel=0.45, gain=0.6, pan=0.4, rev=0.4, on=["A2", "A3", "A4"]),
            dict(type="bass", inst="bass", range=(38, 52), pattern=[(0, "r", 1.4), (1.5, "r", 0.4), (2, "5", 1.0), (3, "o", 0.8)], vel=0.6, gain=0.8, rev=0.05,
                 on=["A", "A2", "B", "A3", "B2", "A4"]),
            dict(type="perc", pattern={"frame": "X.....x.X.......", "shaker": "..x...x...x...x.", "tamb": "....x.......x..."}, vel=0.55, gain=0.75, rev=0.25,
                 on=["A", "A2", "B", "A3", "B2", "A4"], drop=0.05),
        ],
    )


@track
def aboard():
    """Cozy life aboard the ship: swung epiano and guitar, concertina tune, brushes;
    the felt piano takes a quiet chorus in the middle."""
    return dict(
        name="aboard", tempo=84, bpb=4, key=("Bb", "major"), seed=91, swing=0.33,
        form=[("A", "A"), ("A", "A2"), ("B", "B"), ("A", "A3"), ("A", "break"), ("B", "B2"), ("A", "A4")],
        progressions={"A": ["1", "6.7", "2.7", "5.7", "1", "4", "2.7", "5.7"],
                      "B": ["4", "4", "1", "6.7", "2.7", "5.7", "3.m", "5.7"]},
        reverb=dict(seconds=1.6, damp=0.55, level=0.35),
        parts=[
            dict(type="pick", inst="epiano", range=(55, 72), bass_lo=43, pattern=[(0, "1"), (0, "2"), (0, "3"), (1.5, "1"), (1.5, "2"), (2.5, "2"), (2.5, "3")], vel=0.4, gain=0.85, rev=0.3, pan=-0.2, ring=0.9),
            dict(type="pick", inst="guitar", range=(55, 70), bass_lo=43, pattern=[(1, "1"), (1, "2"), (3, "1"), (3, "2")], vel=0.4, gain=0.7, rev=0.25, pan=0.3, ring=0.4,
                 on=["A", "A2", "B", "A3", "B2", "A4"]),
            dict(type="melody", inst="reed", range=(65, 82), vel=0.8, gain=0.9, pan=0.1, rev=0.3, on=["A", "A2", "A3", "A4"], tune="A"),
            dict(type="melody", inst="kalimba", range=(70, 87), vel=0.75, gain=0.9, pan=0.25, rev=0.35, on=["B", "B2"], tune="B"),
            dict(type="melody", inst="piano", range=(65, 84), vel=0.55, gain=0.85, pan=0.05, rev=0.35, on=["break"], density=0.8, tune="A"),
            dict(type="bass", inst="bass", range=(34, 50), pattern=[(0, "r", 0.9), (1, "3", 0.9), (2, "5", 0.9), (3, "o", 0.9)], vel=0.5, gain=0.6, rev=0.05),
            dict(type="perc", pattern={"brush": "x...x.x.x...x.x.", "wood": "....x.......x..."}, vel=0.5, gain=0.7, rev=0.2, drop=0.08,
                 on=["A", "A2", "B", "A3", "B2", "A4"]),
        ],
    )


# --- one-shots --------------------------------------------------------------

@track
def release():
    """Release moment (about 24 s, plays once): rising harp, strings swell, flute melody, glass shimmer."""
    mel = [(0, 76, 1), (1, 79, 1), (2, 84, 2), (4, 83, 1.5), (5.5, 81, 0.5), (6, 79, 2),
           (8, 81, 1), (9, 84, 1), (10, 88, 2), (12, 86, 1), (13, 84, 1), (14, 81, 2),
           (16, 79, 1), (17, 76, 1), (18, 79, 1), (19, 84, 1), (20, 89, 2), (22, 88, 1), (23, 86, 1),
           (24, 86, 2), (26, 83, 1), (27, 86, 1), (28, 84, 4)]
    return dict(
        name="release", max_len=24.0, tempo=88, bpb=4, key=("C", "major"), seed=101,
        form=[("S", "S")],
        progressions={"S": ["1", "5", "6", "4", "1", "4", "5.s4 5", "1.9"]},
        reverb=dict(seconds=3.4, damp=0.45, level=0.55),
        parts=[
            dict(type="arp", inst="harp", range=(60, 84), pattern=ARP_UP, vel=0.5, gain=0.85, rev=0.5, spread=0.8, on=[0]),
            dict(type="pad", inst="strings", range=(52, 74), voices=4, vel=0.55, gain=0.95, rev=0.6),
            dict(type="notes", inst="flute", notes=[(b, m, d, 0.85) for b, m, d in mel], gain=1.0, pan=0.1, rev=0.4),
            dict(type="notes", inst="glass", notes=[(28, [84, 88, 91, 96], 4, 0.5)], strum=0.12, gain=0.7, rev=0.7, spread=0.8),
            dict(type="bass", inst="bass", range=(36, 50), pattern=[(0, "r", 3.8)], vel=0.5, gain=0.75, rev=0.1),
            dict(type="perc", pattern={"tri": "x.......x......."}, vel=0.4, gain=0.6, rev=0.6),
        ],
    )


@track
def stinger_discovery():
    """New archive entry: a rising glass arpeggio over a soft chord."""
    return dict(
        name="stinger_discovery", max_len=3.8, tempo=110, bpb=4, key=("C", "major"), seed=111,
        form=[("S", "S")], progressions={"S": ["1.9"]},
        reverb=dict(seconds=2.6, damp=0.4, level=0.6),
        parts=[
            dict(type="notes", inst="glass", notes=[(0, 79, 1, 0.7), (0.5, 84, 1, 0.75), (1, 88, 1, 0.8), (1.5, 91, 3, 0.85), (2.25, 98, 2, 0.4)], gain=0.9, rev=0.6, spread=0.6),
            dict(type="notes", inst="pad", notes=[(0, [60, 64, 67, 74], 3, 0.6)], gain=0.9, rev=0.6),
            dict(type="notes", inst="harp", notes=[(0, [48, 55, 64], 3, 0.6)], strum=0.06, gain=0.8, rev=0.5),
        ],
    )


@track
def stinger_rankup():
    """Rank up: a proud little flourish on harp, flute and strings."""
    return dict(
        name="stinger_rankup", max_len=4.2, tempo=96, bpb=4, key=("D", "major"), seed=121,
        form=[("S", "S")], progressions={"S": ["4 1"]},
        reverb=dict(seconds=2.6, damp=0.45, level=0.5),
        parts=[
            dict(type="notes", inst="flute", notes=[(0, 74, 0.5, 0.8), (0.5, 79, 0.5, 0.85), (1, 83, 0.5, 0.9), (1.5, 86, 0.5, 0.9), (2, 90, 2.5, 1.0)], gain=1.0, rev=0.4),
            dict(type="notes", inst="strings", notes=[(0, [55, 62, 67, 71], 2, 0.6), (2, [50, 57, 66, 74], 2.6, 0.7)], gain=1.0, rev=0.5),
            dict(type="notes", inst="harp", notes=[(2, [50, 57, 62, 66, 69, 74, 78], 2.5, 0.7)], strum=0.05, gain=0.9, rev=0.5, spread=0.8),
            dict(type="notes", inst="bell", notes=[(2, 86, 2, 0.6)], gain=0.6, rev=0.6),
            dict(type="perc", pattern={"frame": "x.x.X..........."}, vel=0.6, gain=0.7, rev=0.3),
        ],
    )


@track
def stinger_rescue():
    """Rescue complete fanfare (about 3 s): bright and joyful."""
    return dict(
        name="stinger_rescue", max_len=4.5, tempo=120, bpb=4, key=("F", "major"), seed=131,
        form=[("S", "S")], progressions={"S": ["1 5", "1"]},
        reverb=dict(seconds=2.4, damp=0.45, level=0.5),
        parts=[
            dict(type="notes", inst="kalimba", notes=[(0, 72, 0.5, 0.8), (0.5, 77, 0.5, 0.8), (1, 81, 0.5, 0.85), (1.5, 84, 0.5, 0.85), (2, 79, 0.5, 0.8), (2.5, 84, 0.5, 0.85), (3, 89, 2, 0.95)], gain=1.0, rev=0.4, pan=0.15),
            dict(type="notes", inst="flute", notes=[(0, 77, 1, 0.7), (1, 81, 1, 0.75), (2, 84, 1, 0.8), (3, 89, 3, 0.9)], gain=0.85, rev=0.4, pan=-0.1),
            dict(type="notes", inst="strings", notes=[(0, [53, 60, 65, 69], 2, 0.6), (2, [52, 60, 67, 72], 1, 0.6), (3, [53, 60, 65, 69, 77], 3, 0.75)], gain=1.0, rev=0.5),
            dict(type="notes", inst="glass", notes=[(3, [89, 93, 96], 3, 0.5)], strum=0.07, gain=0.7, rev=0.7),
            dict(type="perc", pattern={"frame": "x.x.x.x.X.......", "tamb": "........x......."}, vel=0.6, gain=0.7, rev=0.3),
        ],
    )


LOOPING = ["title", "day_hearthwater", "day_greenmantle", "day_sunspill", "day_frostcrown",
           "day_skyreach", "night", "voyage", "aboard"]
ONE_SHOTS = ["release", "stinger_discovery", "stinger_rankup", "stinger_rescue"]
