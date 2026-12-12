extends Node3D
## One FxKit effect (see scripts/art/fx_kit.gd). The scenes in res://scenes/fx/ are
## this node with `effect` set; drop one in a scene or use FxKit.spawn / FxKit.attach.
## One-shot effects (splash, ripple, dust) free themselves when done.

## Effect name (a key of FxKit.EFFECTS).
@export var effect := ""
## Options: "scale", "amount" (multiplier), "radius" (area effects), "color" (dust).
@export var opts := {}

var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	var life := FxKit.build(self, effect, opts)
	if effect in FxKit.ONE_SHOT:
		get_tree().create_timer(life + 0.3, false).timeout.connect(queue_free)
	_light = get_node_or_null("Light") as OmniLight3D
	set_process(_light != null)


## Starts or stops every particle system of this effect (looping ones fade out).
func set_emitting(on: bool) -> void:
	for c in get_children():
		if c is GPUParticles3D:
			(c as GPUParticles3D).emitting = on
	if _light:
		_light.visible = on


func _process(delta: float) -> void:
	# Campfire light flicker.
	_t += delta
	_light.light_energy = 1.05 + 0.2 * sin(_t * 13.0) + 0.14 * sin(_t * 7.3 + 1.0) + 0.1 * sin(_t * 23.0)
