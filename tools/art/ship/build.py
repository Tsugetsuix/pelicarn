"""Build the Pelicarn airship art:  /opt/tools/venv/bin/python -I tools/art/ship/build.py [part ...]
Parts: ship (main model with animation), the small props (see props.py) and the
aft deck rooms (aft_deck, sick_bay, map_room; see aft.py) and the head room's
furnishing (head_room; see rooms.py, cosy.py).
Writes game/assets/ship/<part>.glb."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import shipkit  # noqa: E402  (adds tools/creature_art to the path)
import kit  # noqa: E402
import ship  # noqa: E402
import props  # noqa: E402
import aft  # noqa: E402
import rooms  # noqa: E402
import greenhouse  # noqa: E402

OUT = os.environ.get("SHIP_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "ship")

PARTS = {"pelicarn": ship.build}
PARTS.update(props.PARTS)
PARTS.update(aft.PARTS)
PARTS["head_room"] = rooms.head_room
PARTS.update(greenhouse.PARTS)


def main(names):
    if not names or names == ["all"]:
        names = list(PARTS)
    os.makedirs(OUT, exist_ok=True)
    for n in names:
        kit.reset()
        PARTS[n]()
        shipkit.bake_and_join()
        shipkit.linearize_actions()
        print(n, "triangles:", shipkit.tri_count())
        kit.export(os.path.join(OUT, n + ".glb"))
        print("built", n)


if __name__ == "__main__":
    main(sys.argv[1:])
