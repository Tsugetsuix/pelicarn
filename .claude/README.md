# Pelicarn helper agents

The agents in `agents/` are picked up by Claude Code automatically when it works in this folder (or you
can ask for one by name, e.g. "use the pelicarn-netcode-reviewer agent on my
change"). They are Pelicarn-specific versions of the game-development agents
from github.com/msitarzewski/agency-agents (MIT licence, (c) 2025 AgentLand
Contributors), cut down to the parts that fit this project and rewritten
around its own rules in CLAUDE.md. Where the originals disagreed with how
Pelicarn works (for example "never put gameplay logic in an autoload", Unity
or FMOD advice, LOD chains for every mesh), Pelicarn's way wins.

- `pelicarn-godot-scripter`: writes and changes GDScript gameplay code.
- `pelicarn-netcode-reviewer`: reviews a change for co-op mistakes (read-only).
- `pelicarn-blender-pipeline`: changes the Blender Python model builders in tools/.
- `pelicarn-tech-art`: performance budgets, shaders and the look, with checks.

Left out on purpose: the Unity, Unreal and Roblox agents (other engines), the
audio-middleware agent (Pelicarn generates its sound in tools/audio), and the
designer agents (game design is decided with Romke in the plan files; their
"document every mechanic, mark numbers as placeholders until playtested" rule
is in CLAUDE.md instead).
