# Pelicarn: ready-made tools trial (2026-12-14)

Romke asked us to check which ready-made add-ons, asset packs, AI model makers and
AI helper servers ("MCP servers") could speed up building, instead of making
everything from scratch. Each one was tried on a small real piece of Pelicarn in
Godot 4.8, not just read about. Pictures are in the project files under
`pelicarn/tools-trial/`.

## Verdicts at a glance

| Tool | Licence | Tried on | Verdict |
|---|---|---|---|
| **Phantom Camera** (Godot add-on, 0.12.1) | MIT, free for a paid game (licence kept in `addons/phantom_camera/LICENSE`) | Puffin in its pen: a close-up first-aid shot that eases in and back out | **Use.** Added to the game as `MomentCamera` (below) |
| **Terrain3D** (Godot terrain add-on, 1.1.0) | MIT | Gullrock's ground rebuilt from the same heights | **Not now.** Heights matched exactly, but Godot 4.8 crashed in the normal renderer (Terrain3D officially supports up to 4.6), and its strengths (huge terrains, painting by hand in the editor) don't fit small generated islands |
| **Poly Haven** models | CC0 (public domain) | Rocks, a tree stump and barrels on Puffin Isle's beach | **Not for models.** Photo scans: the rocks alone are 680,000 triangles, and they look realistic next to our chunky style. Its CC0 textures and HDR skies could still be handy for single jobs |
| **ambientCG** textures | CC0 | Grass and rock textures in the Terrain3D test | **OK for textures**, same caveat about the realistic look |
| **Kenney** packs | CC0 | Nature Kit | **Download blocked** from the build computer (Kenney's download button needs a browser). Low-poly and flat, would need restyling. Romke can download a pack by hand if a thread asks |
| **Quaternius** packs | CC0 | Already used for all people (round 7) | **Keep using.** Next candidates: *Stylized Nature MegaKit* (islands, push 2) and *Ultimate Animated Animals* (decorative flocks, push 3). Downloads go through itch.io, so Romke saves them to `D:\Projects\Pelicarn\_downloads` |
| **Meshy** (picture to 3D model) | Free plan: CC BY 4.0 (credit Meshy). Paid: you own the models | Not tried: needs Romke's account | **Maybe, for props only.** See "Needs Romke" |
| **Tripo** (picture to 3D model) | Free plan: no commercial use. Paid: commercial use allowed | Not tried: needs an account | Only on a paid plan |
| **Hunyuan3D** | Its licence excludes the EU and UK | Not tried | **Can't use** (Romke is in the Netherlands) |
| **Blender MCP** (lets an AI drive Blender) | GPL 3 for the add-on (a tool, doesn't affect the game) | Read the setup | **Low value for us.** Our build threads already run Blender scripts directly; it only helps if Romke wants an AI to click around in Blender on his PC |
| **Godot MCP servers** (let an AI run the game and take screenshots) | Mostly MIT | Read the setup | **Low value in the cloud.** Our threads already run the game headless and take screenshots. One could help on Romke's own PC to see true colours on his graphics card |

AI-made art and Steam: Steam's content survey asks about AI-generated content that
players see (rules updated January 2026). Models made with Meshy or Tripo would have
to be listed there. AI used only as a work tool (coding, these trials) does not.

## What was added to the game

**MomentCamera** (`game/scripts/player/moment_camera.gd`, built on Phantom Camera):
a short framed camera shot on this machine's camera that eases in, follows the
target, and eases back to normal play without a jump. Normal play never uses the
add-on: it is only switched on during a moment and removed afterwards. This is the
piece push 1 needs for Astra's fix 14 ("first aid and the table happen on the real
animal, with a close camera").

```
MomentCamera.show_on(player, animal, Vector3(0.9, 0.55, 1.1))   # ease in
MomentCamera.release(player)                                     # ease back
```

Test: `tests/smoke_moment_camera.gd` (11 checks; `-- shots <dir>` saves pictures).
The other main tests (full rescue, controller, menus, tutorial, co-op with a friend)
still pass with the add-on in.

## Needs Romke (only if we want these)

1. **Meshy account, for picture-to-3D props.** Make a free account at meshy.ai to try
   it. Free models are CC BY, so the credits would need "Some models made with Meshy".
   For a paid game, the paid plan is cleaner (you own the models). Then in Meshy:
   Settings, API, create an API key, and paste it into the thread that asks for it
   (never into a plan file).
2. **itch.io downloads.** When a thread needs a Quaternius or Kenney pack, open the
   pack page, click Download, choose "No thanks, just take me to the downloads", and
   save the zip into `D:\Projects\Pelicarn\_downloads`.
3. Nothing else is needed. Poly Haven and ambientCG now download directly (Romke
   allowed those sites for the build computer on 2026-12-14).
