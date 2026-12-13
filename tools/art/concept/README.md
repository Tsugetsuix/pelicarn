# Concept art, logo and Steam art

Made with Blender (bpy, Cycles on the CPU) for the 3D and Python (numpy, scipy, Pillow, OpenEXR) for the paint pass.
Nothing here is loaded by the game except the finished logo in `game/assets/ui/title/pelicarn_logo.png`.

- `kit.py`: scene, camera, lights, materials, render (PNG plus an EXR with mist and material-index passes).
- `ship_concept.py`: **concept A airship** (the whole ship reads as one pelican). A proposal, not the game's ship.
- `env.py`: sea, heightmap islands (optionally floating), cumulus clouds, trees, houses.
- `keyart.py <key|tall|night> [w h samples]`: the golden-hour key art.
- `islands.py <puffin|saltmere|cloudreach|crags> [w h samples]`: island mood pieces.
- `ship_views.py`, `creature_shots.py`, `characters.py`: transparent studio renders for the sheets.
- `paint.py` / `finish_key.py`: the paint pass (depth haze, painted sky and cirrus, repainted clouds, light rays, bloom, Kuwahara brush filter, grading).
- `logo.py`: wordmark (Fraunces, SIL OFL, in `fonts/`), brass bevel, tagline ribbon. Variants: full, word only, word + tagline.
- `capsules.py`: every Steam store and library size, plus title cards.
- `sheets.py <ship|creatures|islands|crew|all>`: the concept sheets.

Typical run (renders go to `$CONCEPT_OUT`, default `/tmp/concept`):

```
PY=/opt/tools/venv/bin/python            # pip install bpy into a venv
$PY keyart.py key 3840 2160 32 && $PY keyart.py tall 1200 1800 32
$PY ship_views.py side three front back night emblem
python3 -c "import finish_key as F; F.finish_key('key_key', '/tmp/concept/key_final.png'); F.finish_key('key_tall', '/tmp/concept/tall_final.png', (0.92, 0.22))"
python3 logo.py && python3 capsules.py && python3 sheets.py all
```

Steam sizes used (Steamworks capsule update 2025): header 920x430, small 462x174, main 1232x706, vertical 748x896,
library capsule 600x900, library header 920x430, library hero 3840x1240 (no text), library logo 1280x720 (transparent),
page background 1438x810, community icon 184x184.
