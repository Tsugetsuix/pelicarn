extends CanvasLayer
## Minimal on-screen info: clock, interaction prompt, where you are.

@onready var clock_label: Label = $Clock
@onready var prompt_label: Label = $Prompt
@onready var location_label: Label = $Location


func _ready() -> void:
	prompt_label.text = ""
	location_label.text = ""
	# Follow the first player; a co-op version would follow the local player.
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.prompt_changed.connect(func(t: String) -> void: prompt_label.text = t)
	var ship := get_tree().get_first_node_in_group("ship")
	if ship:
		ship.player_boarded.connect(func(_p: Node3D) -> void: location_label.text = "Aboard Pelicarn")
		ship.player_left.connect(func(_p: Node3D) -> void: location_label.text = "")


func _process(_delta: float) -> void:
	clock_label.text = GameClock.describe() + ("  (night)" if GameClock.is_night() else "")
