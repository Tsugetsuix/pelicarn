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
var ui_open: bool = false


func notify(text: String) -> void:
	message.emit(text)


func say(speaker: String, lines: Array) -> void:
	if lines.is_empty():
		return
	dialogue_requested.emit(speaker, lines)
