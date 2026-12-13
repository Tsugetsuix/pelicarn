extends Node3D
## AmbientLife: makes the islands feel lived in. Put one in the world scene
## (scenes/art/ambient/ambient_life.tscn). It finds every island through the
## anchors (group "anchor"), and when a player comes within ACTIVATE metres of
## an island it builds that island's life (scripts/art/ambient_island.gd); when
## everyone is further than DEACTIVATE it frees it again, so only nearby
## islands cost anything. Also keeps the ship's cat (ambient_ship_pet.gd).
## Purely decorative: no collision, nothing interactable, no saved state.

const IslandLife := preload("res://scripts/art/ambient_island.gd")
const ShipPet := preload("res://scripts/art/ambient_ship_pet.gd")

const ACTIVATE := 230.0
const DEACTIVATE := 270.0

## Hand-built islands: node (from the world root) and look.
const HAND := {
	"puffin_isle": [".", "puffin"], "bramble_isle": ["BrambleIsle", "woodland"],
	"shell_cay": ["ShellCay", "reef"], "redrock": ["Redrock", "badlands"], "frostbell": ["Frostbell", "peaks"],
}

var _sites: Array = []
var _pet: Node3D
var _tick := 0.0
var _clock: Node


func _ready() -> void:
	_clock = get_node_or_null("/root/GameClock")
	# Islands build themselves in _ready; wait until they're all in place.
	await get_tree().process_frame
	await get_tree().process_frame
	_collect_sites()
	_pet = ShipPet.new()
	_pet.name = "ShipCat"
	add_child(_pet)


func _collect_sites() -> void:
	var islands: Dictionary = IslandsDB.ISLANDS
	var hand_species: Dictionary = IslandsDB.HAND_ISLANDS
	var world := get_parent()
	for a in get_tree().get_nodes_in_group("anchor"):
		var id := String(a.get("island_id"))
		if id == "" or _has_site(id):
			continue
		var anchor_pos: Vector3 = (a as Node3D).global_position
		var info := {"id": id, "anchor": anchor_pos, "center": anchor_pos - Vector3(0, 0, 80), "life": null}
		var island: Node3D = null
		if islands.has(id):
			island = a.get_parent() as Node3D
			info.theme = islands[id].theme
			info.species = islands[id].species
		elif HAND.has(id):
			island = world.get_node_or_null(HAND[id][0]) as Node3D
			info.theme = HAND[id][1]
			info.species = hand_species.get(id, [])
		else:
			info.theme = ""
			info.species = []
		info.island = island
		info.terrain = _find_terrain(island) if island != world else null
		_sites.append(info)


func _has_site(id: String) -> bool:
	for s in _sites:
		if s.id == id:
			return true
	return false


func _find_terrain(island: Node) -> Node3D:
	if island == null:
		return null
	for c in island.get_children():
		if c.has_method("_outline_r") and not (c.get("outline") as PackedFloat32Array).is_empty():
			return c as Node3D
	return null


func _process(delta: float) -> void:
	var hour: float = _clock.get("time_of_day") if _clock else 12.0
	var viewers := []
	for p in get_tree().get_nodes_in_group("player"):
		viewers.append((p as Node3D).global_position)
	if _pet and is_instance_valid(_pet):
		_pet.hour = hour
		_pet.viewers = viewers
	for s in _sites:
		if s.life and is_instance_valid(s.life):
			s.life.hour = hour
			s.life.viewers = viewers
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	for s in _sites:
		var near := INF
		for v in viewers:
			near = minf(near, (v as Vector3).distance_to(s.center))
		var alive: bool = s.life != null and is_instance_valid(s.life)
		if not alive and near < ACTIVATE:
			var life: Node3D = IslandLife.new()
			life.setup(s)
			life.position = s.center - global_position
			life.hour = hour
			life.viewers = viewers
			add_child(life)
			s.life = life
		elif alive and near > DEACTIVATE:
			s.life.queue_free()
			s.life = null


## Island ids whose life is built right now (for tests).
func active_islands() -> Array:
	var out := []
	for s in _sites:
		if s.life and is_instance_valid(s.life):
			out.append(s.id)
	return out
