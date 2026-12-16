extends RefCounted
## Shared day and closest sea choose a family. Each cloud has its own seed.
## Widths, layers, density and lighting are visual guesses.
const NAMES := ["fair","tower","veil","broken"]
# sky coverage, scale, cirrus, horizon cumulus
const SKY := [Vector4(0.39,0.84,0.25,0.28),Vector4(0.49,0.39,0.22,0.95),
	Vector4(0.31,0.46,1.0,0.12),Vector4(0.55,0.86,0.4,0.42)]

static func family(day: int, sea: String) -> int:
	return posmod(day-1+UpgradesDB.SEAS.keys().find(sea),4)

static func sea_at(at: Vector3, islands: Array) -> String:
	var sea := "hearthwater"
	var near := INF
	for island: Dictionary in islands:
		var d := at.distance_squared_to(island.centre)
		if d < near:
			near = d
			sea = island.sea
	return sea

static func build(at: Vector3, day: int, sea: String, scenery: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([day,sea,at])
	var kind := family(day,sea)
	var big := 1.15 if scenery else 1.0
	var rx := rng.randf_range(34.0,47.0) * big
	var rz := rx * rng.randf_range(0.65,0.95)
	var ry: float = [9.0,28.0,5.0,8.0][kind] * big
	at.y += [7,20,76,-17][kind] + rng.randf_range(-5,5)
	var pos := PackedVector3Array()
	var size := PackedVector2Array()
	var custom: Array[Color] = []
	var count: int = [10,16,8,13][kind]
	for i in count:
		var a := rng.randf()*TAU
		var r := sqrt(rng.randf())
		var h := rng.randf_range(-0.45,0.9)
		var width := rng.randf_range(18,28)*big
		var aspect := 0.78
		var alpha := 0.8
		match kind:
			0: # Little clustered crowns with clear air between them.
				r = 0.6
				a = (i%3)*TAU/3 + 0.25*h
				width *= 1.12 - absf(h)*0.45
			1: # A common base and a tapering column of sunlit lobes.
				h = -0.75 + i*1.9/count
				r *= 0.95 - 0.61*(h+0.75)
				width *= 1.68
				aspect = 0.98
				alpha = 0.94
			2: # High overlapping filaments.
				width *= 2.45
				aspect = 0.15
				alpha = 0.42
			3: # A low, gapped deck with dark undersides.
				width *= 1.5
				aspect = 0.52
				h -= 0.18
		pos.append(Vector3(sin(a)*rx*r,h*ry,cos(a)*rz*r))
		size.append(Vector2(width,width*aspect))
		custom.append(Color(rng.randf(),clampf(0.55-h*0.55,0,1),alpha,0))
	return {"centre":at,"radii":Vector3(rx,ry,rz),"pos":pos,"size":size,"custom":custom,
		"kind":NAMES[kind],"sea":sea}
