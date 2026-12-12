#!/usr/bin/env python3
"""Build all of Pelicarn's audio.

    python3 tools/audio/build.py            # everything
    python3 tools/audio/build.py sfx        # one group: sfx, ambient, music
    python3 tools/audio/build.py music night voyage   # only these names

Writes OGG Vorbis files to game/assets/audio/{sfx,ambient,music}/ and prints a
numeric check of each file (peak, loudness, DC, loop seam).
"""
import os
import sys
import tempfile
import time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import analyze  # noqa: E402
import dsp  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game" / "assets" / "audio"

# Loudness targets (dsp.loudness, roughly LUFS-like) per group.
TARGET = {"music": -19.0, "stinger": -18.0, "ambient": -27.0}
QUALITY = {"music": 4, "ambient": 3, "sfx": 4}


def write(group, name, x, loop=False, quality=None):
    x = np.nan_to_num(np.asarray(x, dtype=float))
    folder = OUT / group
    folder.mkdir(parents=True, exist_ok=True)
    ogg = folder / (name + ".ogg")
    with tempfile.TemporaryDirectory() as td:
        wav = Path(td) / (name + ".wav")
        dsp.write_wav(wav, x)
        dsp.encode_ogg(wav, ogg, quality or QUALITY.get(group, 4))
    rep = analyze.report(name, x, loop)
    print(f"  {group}/{name}.ogg  {rep}  {ogg.stat().st_size // 1024} KB", flush=True)
    return rep


def build_music(only):
    import music
    from sequencer import Song
    for name in music.LOOPING + music.ONE_SHOTS:
        if only and name not in only:
            continue
        t = time.time()
        song = Song(music.TRACKS[name]()).build()
        loop = name in music.LOOPING
        x = song.render(loop=loop)
        x = dsp.match_loudness(x, TARGET["music"] if name != "release" and loop else TARGET["stinger"])
        if not loop:
            x = dsp.fade(x, 0.001, 0.3)
        write("music", name, x, loop)
        print(f"    ({time.time() - t:.1f} s, {x.shape[0] / dsp.SR:.1f} s long)")


def build_sfx(only):
    import sfx
    for name, fn in sfx.SOUNDS.items():
        if only and not any(name.startswith(o) for o in only):
            continue
        x = fn()
        write("sfx", name, x, loop=name.endswith("_loop"))


def build_ambient(only):
    import ambient
    for name, fn in ambient.LOOPS.items():
        if only and name not in only:
            continue
        x = fn()
        x = dsp.match_loudness(x, TARGET["ambient"] + ambient.LEVEL.get(name, 0.0))
        write("ambient", name, x, loop=True)


def main():
    args = sys.argv[1:]
    groups = ["sfx", "ambient", "music"]
    if args and args[0] in groups:
        groups = [args[0]]
        args = args[1:]
    for g in groups:
        print(f"== {g}")
        {"sfx": build_sfx, "ambient": build_ambient, "music": build_music}[g](args)
    total = sum(f.stat().st_size for f in OUT.rglob("*.ogg"))
    print(f"Total audio: {total / 1e6:.1f} MB in {len(list(OUT.rglob('*.ogg')))} files")


if __name__ == "__main__":
    main()
