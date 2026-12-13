# Pelicarn audio generator

All of Pelicarn's sound is made by these scripts (Python 3 + numpy, plus
`ffmpeg` with libvorbis for encoding). No samples or outside sounds are used,
so everything is owned by the project.

```
python3 tools/audio/build.py                 # everything (about 4 minutes)
python3 tools/audio/build.py sfx             # one group: sfx, ambient or music
python3 tools/audio/build.py sfx footstep    # only sounds whose names start with...
python3 tools/audio/build.py music night     # only these tracks
```

Output goes to `game/assets/audio/{sfx,ambient,music}/*.ogg`. Each file gets
a numeric check printed (peak dB, rough loudness, low/mid/high energy share,
loop-seam jump; `!!` marks a problem). Then open Godot (or run
`godot --headless --path game --import`) so it imports the new files, and run
`godot --headless --path game --script res://tests/smoke_audio.gd`.

## Files

- `dsp.py`: envelopes, oscillators, zero-phase and time-varying filters,
  convolution reverb with a generated impulse response, panning, loudness,
  soft limiter, loop folding, WAV/OGG output.
- `instruments.py`: rendered instruments: nylon guitar and harp (modal
  plucked strings, a tuning-exact Karplus-Strong), kalimba, marimba, bells
  and glass, warm and airy pads, bowed strings, wooden flute and tin
  whistle, concertina reed, soft felt piano, FM electric piano, upright
  bass, soft percussion. Since the sound pass (2026-12-13) every acoustic
  voice has its noise part (breath, bow, hammer, pick, mallet), pitch that
  drifts and scoops, brightness that follows velocity, and pads, strings and
  both pianos render in stereo.
- `sequencer.py`: keys, modes and chord tokens; a seeded melody composer
  (motif, answer, contrast, cadence; chord tones on strong beats); fingerpick,
  arpeggio, pad, bass and counter-line parts; humanised timing and velocity;
  section dynamics (intros/breaks softer, B sections lift) and phrase swells;
  per-part EQ (`Song.part_eq`: only the bass owns the low end, pads give way
  round 300 Hz, leads get presence); mixing with a reverb send; a gentle
  mix-bus leveller (`Song.glue`) and a master tone curve; loops rendered with
  their tails folded to the start so they repeat without a seam. Parts' `on`
  lists name sections by label ("A2", "break") or index.
- `music.py`: the tracks (form, chords, parts). Chord tokens: `1`..`7` are
  scale degrees; `.7` `.9` add notes, `.s2` `.s4` suspend, `.m`/`.M` force
  minor/major, `.b` flattens the root. Two chords in one bar: `"5.s4 5"`.
- `sfx.py`: sound effects. `@sound(name)` for one, `@variations(base, n)`
  for `base_1..n` (the game picks one at random). `level=` normalises
  short-term loudness so families sit together.
- `ambient.py`: seamless ambient loops (beds made over exactly one loop in
  the frequency domain, events folded round).
- `analyze.py`: the numeric checks.

## In the game

`game/scripts/autoload/audio.gd` (autoload `Audio`) plays all of it. Buses
(`game/default_bus_layout.tres`): Master (with a safety limiter), Music, SFX,
Ambient, UI; the `Settings` autoload sets their volumes.

| Sound | When |
| - | - |
| music `title` | title screen |
| music `day_<sea>` | daytime on an island of that sea |
| music `night` / `aboard` / `voyage` | night, on the ship, flying |
| music `release` | after a creature is released (one-off, ~24 s) |
| `stinger_discovery/rankup/rescue` | new archive entry / new rank or sea charted / rescue complete |
| ambient by island theme | shore, harbour, woodland, marsh, reef, badlands, peaks, sky; plus `night` and `ship_interior` layers; `open_sea` while flying |
| creature calls | 9 families x 4 (songbird, seabird, duck, owl, squeak, grunt, reptile, insect, magic); `Audio.call_family(id)` maps species |

## Mix notes (sound pass, 2026-12-13)

- Measured before the pass: music was about 8 dB darker at 8 kHz than a
  typical acoustic mix and boxy round 500 Hz; loops were 75-100 s and
  ambient loops 40-56 s. Now day/night/aboard pieces are 2-2.7 min with a
  quiet "break" section, ambient loops about 1.5 min (`STRETCH` in
  ambient.py), footsteps have 8 heel-toe variations.
- In the game the music breathes: day, night and aboard pieces play through
  once, fade, and leave 35-90 s of ambience before coming back
  (`REST_CONTEXTS`, `REST_SECONDS` in audio.gd). `play_sfx` never repeats the
  same variation twice in a row.
- To compare by ear: `tools/audio` has no player; render a track and open the
  .ogg, or use the before/after reels made for the pass.
