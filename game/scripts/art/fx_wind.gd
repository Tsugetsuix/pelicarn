extends Node
## Makes the plant props next to this node sway in the wind.
## Add a plain Node with this script as a child of the node that holds the props
## (e.g. Island/Dressing); on start every tree, bush, grass tuft, flower and reed
## placed under that parent (as .glb / scenes/art/small scenes) gets a wind material.
## See ArtKit.apply_wind / ArtKit.WIND_PROPS.

## Force one wind profile (a key of ArtKit.WIND) for everything; empty = by prop name.
@export var profile := ""


func _ready() -> void:
	ArtKit.apply_wind(get_parent(), profile)
