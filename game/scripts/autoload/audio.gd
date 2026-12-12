extends Node
## Sound and music (autoload "Audio"). Being built by the audio work; API:
##   Audio.play_sfx(name, position = null, volume_db = 0.0)
##   Audio.play_ui(name)            # "click", "hover", "open", "close", ...
##   Audio.set_music_context(name)  # "title", "day", "night", "voyage", ...


func play_sfx(_name: String, _position: Variant = null, _volume_db: float = 0.0) -> void:
	pass


func play_ui(_name: String) -> void:
	pass


func set_music_context(_name: String) -> void:
	pass
