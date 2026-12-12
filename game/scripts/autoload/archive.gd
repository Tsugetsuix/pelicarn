extends Node
## The ship's archive (autoload "Archive").
##
## For each species it remembers:
##   registered: the crew has looked it up at least once.
##   notes:   clues the player found in the habitat but has not yet seen work.
##   entries: confirmed, lasting knowledge (known at start, or a clue that
##            worked in care). Kept forever, even if a creature passes away.
##   rescues: how many were released.

signal changed(species_id: String)

var data: Dictionary = {}


func _species(id: String) -> Dictionary:
	if not data.has(id):
		var entries: Array = []
		for need_id in SpeciesDB.need_ids(id):
			if SpeciesDB.need(id, need_id).get("known_at_start", false):
				entries.append(need_id)
		data[id] = {"registered": false, "notes": [], "entries": entries, "rescues": 0}
	return data[id]


func register(id: String) -> bool:
	var s := _species(id)
	var first: bool = not s.registered
	s.registered = true
	changed.emit(id)
	return first


func is_registered(id: String) -> bool:
	return data.has(id) and data[id].registered


## Returns true if this was new information.
func add_note(id: String, need_id: String) -> bool:
	var s := _species(id)
	if need_id in s.notes or need_id in s.entries:
		return false
	s.notes.append(need_id)
	changed.emit(id)
	return true


## Returns true if this became a new lasting entry.
func confirm(id: String, need_id: String) -> bool:
	var s := _species(id)
	if need_id in s.entries:
		return false
	s.entries.append(need_id)
	s.notes.erase(need_id)
	changed.emit(id)
	return true


func add_rescue(id: String) -> void:
	_species(id).rescues += 1
	changed.emit(id)


func knows(id: String, need_id: String) -> bool:
	return need_id in _species(id).entries


func has_note(id: String, need_id: String) -> bool:
	return need_id in _species(id).notes


## Needs neither confirmed nor noted yet.
func unknown_needs(id: String) -> Array:
	var s := _species(id)
	return SpeciesDB.need_ids(id).filter(func(n): return n not in s.entries and n not in s.notes)


func species_seen() -> Array:
	return data.keys().filter(func(k): return data[k].registered)
