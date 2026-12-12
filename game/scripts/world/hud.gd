extends CanvasLayer
## Minimal on-screen info: clock and controls.

@onready var clock_label: Label = $Clock


func _process(_delta: float) -> void:
	clock_label.text = GameClock.describe() + ("  (night)" if GameClock.is_night() else "")
