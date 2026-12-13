extends Node
## Shared messages and UI state (autoload "Events").
##
## Gameplay code calls Events.notify(...) or Events.say(...); the HUD shows them.

signal message(text: String)
signal dialogue_requested(speaker: String, lines: Array)
signal map_requested
signal workshop_requested
## A care station wants the player to pick a setting (food, nook, basin, lamp).
## Every creature found and every sea open.
signal ending_reached
signal options_requested(enclosure: Node, setting: String)

## True while a dialogue or the archive screen is open; players stop moving.
## Co-op: this is about the player on *this* machine only. Remote players never
## read it, so one player's menu never freezes anyone else.
var ui_open: bool = false


func notify(text: String) -> void:
	if _routed("notify", [text]):
		return
	message.emit(text)


func say(speaker: String, lines: Array) -> void:
	if lines.is_empty():
		return
	if _routed("say", [speaker, lines]):
		return
	dialogue_requested.emit(speaker, lines)


## Opens the world map (helm). Use these instead of emitting the signals
## directly, so in co-op the menu opens for the player who used the thing.
func request_map() -> void:
	if not _routed("map", []):
		map_requested.emit()


func request_workshop() -> void:
	if not _routed("workshop", []):
		workshop_requested.emit()


func request_options(enclosure: Node, setting: String) -> void:
	var net := get_node_or_null("/root/Net")
	if net == null or not net.route_ui("options", [net.path_of(enclosure), setting]):
		options_requested.emit(enclosure, setting)


## Co-op: when the host runs something for another player, Net sends the
## message or menu to that player instead (returns true). Offline: false.
func _routed(kind: String, args: Array) -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.route_ui(kind, args)
