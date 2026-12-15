extends RefCounted
## Puts the hands-on care places aboard (called by pelicarn_ship.gd _ready,
## before upgrades switch rooms on and off). Positions are ship-local.
##
##   Pump        on deck between the two front pens (fill buckets)
##   BroomRack   on deck opposite the pump (brooms for sweeping pens)
##   NookStore   Nell's store of nook kits, by the workshop
##   Pantry      a food crate in the galley (each pen also has its own
##               pantry crate: the "food_type" station beside the gate,
##               outside the glass, round 6)
##   TreatTable  in the sick bay; TreatTableHead stands in near Wren until
##               the sick bay is built (treatment_table.gd)

const CareSourceScript := preload("res://scripts/care/care_source.gd")
const TableScript := preload("res://scripts/care/treatment_table.gd")

const PLACES := {
	"Pump": ["pump", Vector3(5.7, 8, 22.5), -PI / 2.0],
	"BroomRack": ["broom_rack", Vector3(-6.2, 8, 22.5), PI / 2.0],
	"NookStore": ["nook_store", Vector3(-1.6, 8, 40.6), PI],
}


static func build(ship: Node3D) -> void:
	for node_name in PLACES:
		if ship.has_node(node_name):
			continue
		var spec: Array = PLACES[node_name]
		var s: StaticBody3D = CareSourceScript.new()
		s.name = node_name
		s.kind = spec[0]
		ship.add_child(s)
		s.position = spec[1]
		s.rotation.y = spec[2]
	var galley := ship.get_node_or_null("Galley")
	if galley and not galley.has_node("Pantry"):
		var p: StaticBody3D = CareSourceScript.new()
		p.name = "Pantry"
		p.kind = "pantry"
		galley.add_child(p)
		p.position = Vector3(2.3, 0, -1.6)
	var bay := ship.get_node_or_null("SickBay")
	if bay and not bay.has_node("TreatTable"):
		var t: StaticBody3D = TableScript.new()
		t.name = "TreatTable"
		bay.add_child(t)
		t.position = Vector3(1.5, 0, 1.5)
	if not ship.has_node("TreatTableHead"):
		var f: StaticBody3D = TableScript.new()
		f.name = "TreatTableHead"
		f.fallback = true
		ship.add_child(f)
		f.position = Vector3(-3.0, 8, -13.0)
