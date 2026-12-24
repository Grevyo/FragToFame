extends "res://tools/map_author_base.gd"
## Authoring session for the official map "Jadewell": a jungle temple city round a great sinkhole,
## in the hour after a storm. The layout and every name are original.
##
## No other official map is shaped like it: nothing stands on a grid. The lanes are drawn as curved
## strips (STRIPS) and yards (YARDS) at their own level, and the rock and ruins between them are
## what is left of the ground when those are cut out of it ([method _rock]), in uneven chunks.
##
## - Mid is the Well, on two levels. Above, two fallen kapok trunks reach a shrine island from the
##   rims; below, 5 m down, a ring of shallow jade water runs round the island, with the Moss Steps
##   in from the attackers, the Bat Stair out towards A and the Sluice out towards B.
## - A, the Sun Terrace (east), stands 3 m up at the foot of a pyramid: attackers climb the Sun Stairs
##   at the end of the long Orchid Trail, the Idol Stairs off the Stela Path, or the West Gate.
## - B, the Drowned Court (west), is an old ball court sunk 2.5 m into the ground: attackers drop into it
##   from Fern Gully, the Overlook or the Sluice.
##
## Bots climb at most 0.1 m and walk slopes up to about 24 degrees, so stairs are long and floors flush.
##
## Run:  <godot> --headless --path <project> --script res://tools/author_jadewell.gd
## (add `-- --dry-run` to validate and print timings without publishing).

const POOL: float = -5.0
const TERRACE: float = 3.0
const COURT: float = -2.5
const DEPTH: float = -9.0
const WELL: Vector2 = Vector2(0, 4)
const WELL_RADIUS: float = 11.5
const SITE_A: Vector3 = Vector3(30.5, TERRACE, -21.5)
const SITE_B: Vector3 = Vector3(-32, COURT, -20.5)
const GRASS: String = "jungle_grass"
const PAVED: String = "temple_paving"

## Slopes: [name, low end (x, z), its level, high end, its level, width]. Their ground is cut first.
const SLOPES: Array = [
	["Moss Steps", Vector2(-7.2, 13.3), POOL, Vector2(-7.2, 26), 0.0, 4.4],
	["Bat Stair", Vector2(8.6, -5.4), POOL, Vector2(8.6, -18), 0.0, 4.6],
	["Sluice", Vector2(-15, 1.5), POOL, Vector2(-21, -1.6), COURT, 4.4],
	["West Gate", Vector2(12.0, -21.5), 0.0, Vector2(19.6, -21.5), TERRACE, 5.0],
	["Idol Stairs", Vector2(23.5, -5.4), 0.0, Vector2(23.5, -13.1), TERRACE, 5.0],
	["Sun Stairs", Vector2(36, -5.4), 0.0, Vector2(36, -13.1), TERRACE, 6.0],
	["Terrace Steps", Vector2(32, -39.2), 0.0, Vector2(32, -31.4), TERRACE, 6.0],
	["Court Steps", Vector2(-28.6, -31.0), COURT, Vector2(-28.6, -37.8), 0.0, 5.4],
	["Vine Ledge", Vector2(-21.2, -17.6), COURT, Vector2(-13.8, -14.9), 0.0, 4.4],
	["Overlook Ramp", Vector2(-32.5, -8.0), COURT, Vector2(-32.5, -0.8), 0.0, 5.0],
	["Gully Ramp", Vector2(-40.8, -20.4), COURT, Vector2(-47.6, -19.4), 0.0, 5.4],
]
## Yards: [name, outline, level, floor].
const YARDS: Array = [
	["Basecamp", [Vector2(-12, 43), Vector2(10, 42), Vector2(13, 47), Vector2(12, 53), Vector2(-11, 54)], 0.0, GRASS],
	["Howler Court", [Vector2(-11, 27), Vector2(-9.6, 25.9), Vector2(9, 25.5), Vector2(13, 28), Vector2(11, 34), Vector2(-9, 34.5)], 0.0, PAVED],
	["South Rim", [Vector2(0, 10), Vector2(8, 10), Vector2(9, 26), Vector2(0.5, 26)], 0.0, GRASS],
	["North Rim", [Vector2(-9.5, -4), Vector2(2, -5), Vector2(3, -15), Vector2(-9, -16)], 0.0, GRASS],
	["Observatory", [Vector2(-11, -31), Vector2(10, -30), Vector2(13, -36), Vector2(9, -45), Vector2(-9, -46), Vector2(-13, -39)], 0.0, PAVED],
	["Bat Landing", [Vector2(5.5, -17.8), Vector2(12.2, -17.8), Vector2(12.2, -24.5), Vector2(5, -25)], 0.0, PAVED],
	["Idol Room", [Vector2(15.5, -5.6), Vector2(27, -5.6), Vector2(27, 2), Vector2(16, 3)], 0.0, PAVED],
	["Sun Terrace", [Vector2(19.5, -28.5), Vector2(24, -31.5), Vector2(37, -31.5), Vector2(41, -24), Vector2(39.6, -13), Vector2(21, -13), Vector2(19.5, -15)], TERRACE, PAVED],
	["Drowned Court", [Vector2(-42, -31), Vector2(-25, -31.5), Vector2(-20.5, -27), Vector2(-20.5, -13), Vector2(-27, -10), Vector2(-39, -11), Vector2(-43.5, -18)], COURT, GRASS],
]
## Lanes: [name, centre line, width, level, floor].
const STRIPS: Array = [
	["Root Causeway", [Vector2(-2.5, 44), Vector2(-4.5, 33)], 6.4, 0.0, GRASS],
	["Orchid Trail", [Vector2(10, 48), Vector2(25, 45), Vector2(37, 37), Vector2(41, 23), Vector2(36, 9), Vector2(36, -5.6)], 6.2, 0.0, GRASS],
	["Stela Path", [Vector2(10, 30.5), Vector2(19, 27), Vector2(23.5, 16), Vector2(21, 2)], 5.0, 0.0, PAVED],
	["Fern Gully", [Vector2(-9, 48), Vector2(-24, 45), Vector2(-37.5, 38), Vector2(-46, 24), Vector2(-41.5, 9), Vector2(-48.5, -3), Vector2(-50.4, -22.5)], 6.0, 0.0, GRASS],
	["Overlook", [Vector2(-9, 30.5), Vector2(-20, 27), Vector2(-28, 17), Vector2(-32.5, 3), Vector2(-32.5, -1)], 5.0, 0.0, GRASS],
	["Quetzal Passage", [Vector2(-4, -13.5), Vector2(5.4, -22.6), Vector2(-1.5, -32)], 5.4, 0.0, PAVED],
	["Obsidian Lane", [Vector2(9, -34.4), Vector2(18.5, -36), Vector2(26, -42.4), Vector2(35.2, -42.4)], 6.0, 0.0, PAVED],
	["Priest's Walk", [Vector2(-9, -41.5), Vector2(-18, -42.4), Vector2(-24.5, -40.6), Vector2(-31.6, -40.6)], 6.0, 0.0, PAVED],
	["Vine Ledge Top", [Vector2(-7, -11.6), Vector2(-14.2, -15.05)], 4.4, 0.0, GRASS],
	["Moss Mouth", [Vector2(-7.2, 9.5), Vector2(-7.2, 13.6)], 4.4, POOL, "jade_water"],
	["Bat Mouth", [Vector2(8.4, -1), Vector2(8.6, -5.6)], 4.6, POOL, "jade_water"],
	["Sluice Mouth", [Vector2(-8, 3.2), Vector2(-15.2, 1.4)], 4.4, POOL, "jade_water"],
	["Sluice Gate", [Vector2(-20.8, -1.5), Vector2(-24.6, -6), Vector2(-24.4, -13)], 4.4, COURT, "jade_water"],
]
const BRIDGES: Array = [[Vector2(4.6, 16.4), Vector2(1.4, 7.0)], [Vector2(-1.4, 1.0), Vector2(-4.8, -9.0)]]
## Rock over the slopes: [slope, underside, from and to as shares of its length]. These make the caves; the
## one over the Moss Steps also ends the sightline from the attackers' lanes across the Well.
const CAVE_ROOFS: Array = [["Bat Stair", 3.0, 0.0, 1.0], ["Sluice", 0.4, 0.0, 1.0], ["Moss Steps", -0.3, -0.06, 0.4]]

## The playable ground: {name, shape, level, floor}, earlier entries win where two overlap.
var _areas: Array[Dictionary] = []
## The rock standing between the lanes: {shape, top, ruin}.
var _chunks: Array[Dictionary] = []


func _official_id() -> String:
	return "map_f2f_jadewell"


func _build() -> void:
	controller.set_metadata("Jadewell", "F2F official",
		"A jungle temple city round a great sinkhole, just after a storm. Mid is the Well: fallen trunks to a shrine island above, a ring of jade water and caves below. A, the Sun Terrace, stands at the foot of a pyramid; B, the Drowned Court, is an old ball court sunk into the grass.")
	controller.set_lighting({"sun_yaw": 137.0, "sun_pitch": 63.0, "sun_energy": 1.25, "sun_color": "fff0c8",
		"ambient_color": "eef0e0", "ambient_energy": 2.0, "haze": 0.4, "sky": "jungle_rainbow"})
	_plan()
	layer("Ground")
	_ground()
	layer("Slopes")
	for slope: Array in SLOPES:
		_slope(slope)
	layer("Rock and ruins")
	_rock()
	layer("Caves")
	_caves()
	layer("The Well")
	_well()
	layer("Sun Terrace")
	_sun_terrace()
	layer("Drowned Court")
	_drowned_court()
	layer("Lanes")
	_lanes()
	layer("Jungle")
	_edges()
	_jungle()
	layer("Lights")
	_lights()
	layer("Gameplay")
	_gameplay()
	layer("Tactics: callouts")
	_callouts()
	layer("Tactics")
	_tactical()


# --- plan -----------------------------------------------------------------------------------------

func _add(area_name: String, shape: PackedVector2Array, level: float, floor_material: String) -> void:
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	_areas.append({"name": area_name, "shape": shape, "level": level, "floor": floor_material})


static func ring(centre: Vector2, radius: float, corners: int, turn: float = 0.0) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i: int in corners:
		shape.append(centre + Vector2.from_angle(TAU * (float(i) + turn) / float(corners)) * radius)
	return shape


static func strip(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * width / 2.0
	var shape := PackedVector2Array([a - side, b - side, b + side, a + side])
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	return shape


func _plan() -> void:
	for slope: Array in SLOPES:
		_add(str(slope[0]), strip(slope[1], slope[3], float(slope[5])), float(slope[2]), "temple_paving")
	_add("Shrine Island", ring(WELL, 4.4, 8, 0.5), 0.0, PAVED)
	_add("Pool", ring(WELL, WELL_RADIUS, 12, 0.5), POOL, "jade_water")
	for yard: Array in YARDS:
		_add(str(yard[0]), PackedVector2Array(yard[1] as Array), float(yard[2]), str(yard[3]))
	for lane: Array in STRIPS:
		var line := PackedVector2Array(lane[1] as Array)
		for shape: PackedVector2Array in Geometry2D.offset_polyline(line, float(lane[2]) / 2.0, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
			_add(str(lane[0]), shape, float(lane[3]), str(lane[4]))


## What is left of [param shapes] once [param cutter] is cut out.
func _minus(shapes: Array[PackedVector2Array], cutter: PackedVector2Array) -> Array[PackedVector2Array]:
	var rest: Array[PackedVector2Array] = []
	for shape: PackedVector2Array in shapes:
		if Geometry2D.intersect_polygons(shape, cutter).is_empty():
			rest.append(shape)
		else:
			for part: PackedVector2Array in _cut(shape, cutter):
				if absf(_area(part)) > 0.06:
					rest.append(part)
	return rest


func area_at(point: Vector2) -> Dictionary:
	for entry: Dictionary in _areas:
		if Geometry2D.is_point_in_polygon(point, entry["shape"] as PackedVector2Array):
			return entry
	return {}


static func hash01(point: Vector2, salt: int = 0) -> float:
	return float(pick_at(point, salt) % 1000) / 1000.0


# --- ground ---------------------------------------------------------------------------------------

func _ground() -> void:
	for i: int in _areas.size():
		var entry := _areas[i]
		var level := float(entry["level"])
		var parts: Array[PackedVector2Array] = [entry["shape"] as PackedVector2Array]
		for before: int in i:
			parts = _minus(parts, _areas[before]["shape"] as PackedVector2Array)
		for part: PackedVector2Array in parts:
			_floor_surface(part, level, 0.4, str(entry["floor"]))
			var body := _clean(part)
			if body.size() >= 3 and level > DEPTH + 1.0:
				prism(Array(body), DEPTH, level - 0.4 - DEPTH, "temple_blocks" if str(entry["name"]) == "Shrine Island" or level == TERRACE else "jungle_cliff")


func _slope(slope: Array) -> void:
	var low: Vector2 = slope[1]
	var high: Vector2 = slope[3]
	var middle := (low + high) / 2.0
	var along := (high - low).normalized()
	var grassy := str(slope[0]) in ["Overlook Ramp", "Gully Ramp", "Vine Ledge"]
	put("ramp_earth" if grassy else "stairs_stone", Vector3(middle.x, float(slope[2]), middle.y),
		Vector3(float(slope[5]), float(slope[4]) - float(slope[2]), low.distance_to(high)),
		rad_to_deg(atan2(-along.x, -along.y)), {}, GRASS if grassy else "temple_blocks")


# --- rock -----------------------------------------------------------------------------------------

## Everything within reach of the lanes that is not open ground, in uneven chunks: cliffs with a lip of
## grass, and overgrown temple walls near the sites and the defenders.
func _rock() -> void:
	var seeds: Array[Vector2] = []
	for gx: int in range(-7, 7):
		for gz: int in range(-7, 7):
			var base := Vector2(float(gx) * 10.0 + 5.0, float(gz) * 10.0 + 9.0)
			seeds.append(base + Vector2(hash01(base, 1) - 0.5, hash01(base, 2) - 0.5) * 7.0)
	for i: int in seeds.size():
		var cell := PackedVector2Array([Vector2(-64, -60), Vector2(64, -60), Vector2(64, 68), Vector2(-64, 68)])
		for j: int in seeds.size():
			if i != j and seeds[i].distance_to(seeds[j]) < 34.0:
				cell = _nearer(cell, seeds[i], seeds[j])
		var level := -INF
		var ruin := false
		var parts: Array[PackedVector2Array] = [cell]
		var near := Geometry2D.offset_polygon(cell, 0.6)
		for entry: Dictionary in _areas:
			var shape := entry["shape"] as PackedVector2Array
			if not Geometry2D.intersect_polygons(near[0], shape).is_empty():
				level = maxf(level, float(entry["level"]))
				ruin = ruin or str(entry["name"]) in ["Sun Terrace", "Observatory", "Idol Room", "West Gate", "Idol Stairs", "Terrace Steps", "Drowned Court"]
			parts = _minus(parts, shape)
		if is_inf(level):
			continue
		for slope: Array in SLOPES:
			if not Geometry2D.intersect_polygons(near[0], strip(slope[1], slope[3], float(slope[5]))).is_empty():
				level = maxf(level, float(slope[4]))
		var pick := hash01(seeds[i], 3)
		var top := maxf(level, 0.0) + 4.4 + pick * 2.8
		for part: PackedVector2Array in parts:
			_chunk(part, top, ruin and pick > 0.25)


static func _nearer(cell: PackedVector2Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var normal := (b - a).normalized()
	var limit := normal.dot((a + b) / 2.0)
	var kept := PackedVector2Array()
	for i: int in cell.size():
		var p := cell[i]
		var q := cell[(i + 1) % cell.size()]
		var dp := normal.dot(p) - limit
		var dq := normal.dot(q) - limit
		if dp <= 0.0:
			kept.append(p)
		if (dp < 0.0 and dq > 0.0) or (dp > 0.0 and dq < 0.0):
			kept.append(p.lerp(q, dp / (dp - dq)))
	return kept


func _chunk(part: PackedVector2Array, top: float, ruin: bool) -> void:
	var body := _clean(part)
	if body.size() < 3 or absf(_area(body)) < 0.1:
		return
	if body.size() > 28:
		var middle := Vector2.ZERO
		for corner: Vector2 in body:
			middle += corner / float(body.size())
		for half: PackedVector2Array in _halves(body, middle.x):
			_chunk(half, top, ruin)
		return
	_chunks.append({"shape": body, "top": top, "ruin": ruin})
	prism(Array(body), DEPTH, top - 0.7 - DEPTH, "temple_blocks" if ruin else "jungle_cliff")
	for lip: PackedVector2Array in Geometry2D.offset_polygon(body, 0.16, Geometry2D.JOIN_MITER):
		var cap := _clean(lip)
		if cap.size() >= 3 and not Geometry2D.is_polygon_clockwise(cap):
			prism(Array(cap), top - 0.7, 0.7, "temple_glyphs" if ruin else GRASS)


func _caves() -> void:
	for roof: Array in CAVE_ROOFS:
		for slope: Array in SLOPES:
			if slope[0] == roof[0]:
				var low: Vector2 = slope[1]
				var high: Vector2 = slope[3]
				var shape := strip(low.lerp(high, float(roof[2])), low.lerp(high, float(roof[3])), float(slope[5]) + 0.4)
				var thick := maxf(2.0, 3.6 - float(roof[1]))
				prism(Array(shape), float(roof[1]), thick, "jungle_cliff")
				prism(Array(shape), float(roof[1]) + thick, 0.6, GRASS)


# --- the Well --------------------------------------------------------------------------------------

## A fallen trunk: a round log with a trodden, mossy path along its top.
func _log(a: Vector2, b: Vector2, radius: float) -> void:
	var along := (b - a).normalized()
	var side := along.orthogonal()
	var vertices: Array = []
	for end: Vector2 in [a, b]:
		for i: int in 8:
			var angle := TAU * (float(i) + 0.5) / 8.0
			var at := end + side * cos(angle) * radius
			vertices.append([at.x, -0.12 - radius * cos(TAU / 16.0) + sin(angle) * radius, at.y])
	var faces: Array = []
	for i: int in 8:
		var next := (i + 1) % 8
		faces.append_array([i, next, next + 8, i, next + 8, i + 8])
	for i: int in range(1, 7):
		faces.append_array([0, i, i + 1, 8, i + 9, i + 8])
	studio.call("draw_brushes", [{"vertices": vertices, "faces": faces, "two_sided": true, "material": "kapok_bark"}])


func _well() -> void:
	for bridge: Array in BRIDGES:
		var a: Vector2 = bridge[0]
		var b: Vector2 = bridge[1]
		_log(a, b, 1.3)
		var path: Array[PackedVector2Array] = [strip(a, b, 2.3)]
		# Only over the open Well: the rims and the island are floor already.
		path.assign(Geometry2D.intersect_polygons(path[0], ring(WELL, WELL_RADIUS, 12, 0.5)))
		path = _minus(path, ring(WELL, 4.4, 8, 0.5))
		for part: PackedVector2Array in path:
			_floor_surface(part, 0.0, 0.3, "kapok_bark")
	# The shrine: a stela to fight round, two broken walls and four posts.
	put("stela", Vector3(0, 0, 4), Vector3(2.0, 3.2, 0.9), 24)
	put("block", Vector3(-2.7, 0, 5.4), Vector3(0.5, 1.15, 1.9), 28, {}, "temple_blocks")
	put("block", Vector3(2.7, 0, 2.6), Vector3(0.5, 1.15, 1.9), 28, {}, "temple_blocks")
	for corner: Vector2 in [Vector2(-3.3, 3.2), Vector2(3.3, 5.0)]:
		put("column", Vector3(corner.x, 0, corner.y), Vector3(0.5, 2.6, 0.5), 0, {}, "temple_glyphs")
	# Steps round the island's foot, under water.
	for k: int in 2:
		prism(Array(ring(WELL, 4.7 + 0.3 * k, 8, 0.5)), POOL, 0.75 - 0.35 * k, "temple_glyphs" if k == 0 else "temple_blocks")
	# Two falls from the rim, with stones where they land.
	for fall: Array in [[0.12, 2.6], [2.75, 3.0]]:
		var out := Vector2.from_angle(float(fall[0]))
		var at := WELL + out * (WELL_RADIUS * 0.966 - 0.12)
		var yaw := rad_to_deg(atan2(-out.x, -out.y))
		put("block", Vector3(at.x, POOL, at.y), Vector3(float(fall[1]), 9.3, 0.3), yaw, {}, "falling_water")
		put("block", Vector3(at.x, POOL, at.y) - Vector3(out.x, 0, out.y) * 0.35, Vector3(float(fall[1]) + 0.8, 0.28, 0.8), yaw, {}, "falling_water")
	put("stone_head", Vector3(7.6, POOL, 10.8), Vector3(2.2, 2.6, 1.9), 225)
	put("block", Vector3(3.4, POOL, 12.6), Vector3(1.6, 1.2, 1.2), 340, {}, "temple_glyphs")
	put("block", Vector3(1.6, POOL, -4.6), Vector3(1.8, 1.25, 1.2), 12, {}, "temple_blocks")


# --- the sites ------------------------------------------------------------------------------------

func _sun_terrace() -> void:
	var y := TERRACE
	# The high altar the bomb goes round, under a sun stone.
	put("block", Vector3(30.5, y, -25.6), Vector3(5.4, 0.9, 2.6), 0, {}, "temple_blocks")
	put("block", Vector3(30.5, y + 0.9, -26.2), Vector3(4.2, 0.5, 1.2), 0, {}, "temple_red")
	put("sun_stone", Vector3(30.5, y + 1.4, -26.3), Vector3(3.4, 3.4, 0.5), 0)
	# Cover: pillars along the terrace, a toppled column, blocks and offerings.
	for at: Vector2 in [Vector2(25.2, -17.6), Vector2(25.2, -24.2), Vector2(36.6, -26.4), Vector2(36.2, -18.4)]:
		put("block", Vector3(at.x, y, at.y), Vector3(1.4, 0.4, 1.4), 0, {}, "temple_blocks")
		put("column", Vector3(at.x, y + 0.4, at.y), Vector3(1.05, 3.4, 1.05), 0, {}, "temple_red")
		put("block", Vector3(at.x, y + 3.8, at.y), Vector3(1.5, 0.4, 1.5), 0, {}, "temple_glyphs")
	put("block", Vector3(31.2, y, -17.2), Vector3(3.4, 1.15, 1.2), 14, {}, "temple_glyphs")
	put("block", Vector3(22.4, y, -27.6), Vector3(1.6, 1.4, 1.6), 20, {}, "temple_blocks")
	put("block", Vector3(38.2, y, -22.4), Vector3(1.5, 1.9, 1.5), 8, {}, "temple_blocks")
	put("pottery_jar", Vector3(33.9, y, -25.4), Vector3(0.7, 0.9, 0.7), 0, {}, "temple_turquoise")
	put("pottery_jar", Vector3(27.2, y, -25.2), Vector3(0.7, 0.9, 0.7), 0, {}, "brass")
	# Serpents guard the Sun Stairs.
	put("serpent_head", Vector3(32.2, y, -13.9), Vector3(1.3, 1.3, 2.0), 0)
	put("serpent_head", Vector3(39.0, y, -14.2), Vector3(1.0, 1.2, 1.6), 0)
	# The pyramid behind the terrace, seen from all over the map.
	var foot := Vector2(56, -25)
	for step: int in 8:
		var half := 14.5 - 1.6 * float(step)
		put("block", Vector3(foot.x, 7.0 + 2.6 * float(step), foot.y), Vector3(half * 2.0, 2.6, half * 2.0), 0, {}, "temple_blocks")
		put("block", Vector3(foot.x, 9.3 + 2.6 * float(step), foot.y), Vector3(half * 2.0 + 0.3, 0.34, half * 2.0 + 0.3), 0, {}, GRASS if step % 3 == 1 else "temple_glyphs")
	put("block", Vector3(foot.x, 27.8, foot.y), Vector3(5.6, 3.6, 5.6), 0, {}, "temple_red")
	put("block", Vector3(foot.x, 31.4, foot.y), Vector3(6.4, 0.7, 6.4), 0, {}, "temple_glyphs")
	put("block", Vector3(foot.x, 32.1, foot.y), Vector3(4.2, 2.4, 1.0), 90, {}, "temple_turquoise")
	put("sun_stone", Vector3(foot.x - 3.0, 28.1, foot.y), Vector3(3.0, 3.0, 0.4), 270)


func _drowned_court() -> void:
	var y := COURT
	# The two sloping benches of the ball court, a ring on each, and water standing between them.
	for side: float in [-1.0, 1.0]:
		var z := -20.5 + side * 5.6
		put("block", Vector3(-32, y, z), Vector3(8.6, 1.2, 1.5), 0, {}, "temple_blocks")
		put("block", Vector3(-32, y + 1.2, z + side * 0.35), Vector3(8.6, 1.5, 0.8), 0, {}, "temple_turquoise")
		put("court_ring", Vector3(-32, y + 1.45, z - side * 0.25), Vector3(1.7, 1.7, 0.55), 0.0 if side < 0.0 else 180.0)
	put("floor_paved", Vector3(-32, y - 0.18, -20.5), Vector3(8.6, 0.2, 5.0), 0, {}, "jade_water")
	put("stone_head", Vector3(-24.0, y, -24.6), Vector3(2.5, 2.8, 2.2), 300)
	put("block", Vector3(-38.6, y, -15.2), Vector3(1.6, 1.5, 1.6), 24, {}, "temple_blocks")
	put("block", Vector3(-39.0, y, -26.6), Vector3(2.6, 1.15, 1.1), 62, {}, "temple_glyphs")
	put("block", Vector3(-25.8, y, -16.6), Vector3(2.4, 1.2, 1.1), 338, {}, "temple_glyphs")
	put("column", Vector3(-24.6, y, -29.4), Vector3(0.9, 3.2, 0.9), 0, {}, "temple_turquoise")
	put("column", Vector3(-36.8, y, -29.0), Vector3(0.9, 1.9, 0.9), 0, {}, "temple_turquoise")
	put("stela", Vector3(-22.2, y, -21.6), Vector3(1.4, 3.0, 0.6), 270)


# --- lanes ----------------------------------------------------------------------------------------

## A gate across a lane: two posts and a lintel, [param clear] metres wide inside.
func _gate(at: Vector2, facing: float, clear: float, base: float, frieze: String, height: float = 3.4) -> void:
	var across := Vector2(cos(deg_to_rad(facing)), -sin(deg_to_rad(facing)))
	for side: float in [-1.0, 1.0]:
		var post := at + across * side * (clear / 2.0 + 0.7)
		put("block", Vector3(post.x, base, post.y), Vector3(1.4, height, 1.2), facing, {}, "temple_blocks")
	put("block", Vector3(at.x, base + height, at.y), Vector3(clear + 3.4, 0.9, 1.4), facing, {}, frieze)
	put("block", Vector3(at.x, base + height + 0.9, at.y), Vector3(clear + 2.2, 0.5, 1.1), facing, {}, GRASS)


func _lanes() -> void:
	_gate(Vector2(-4.0, 35.6), 10, 3.6, 0.0, "temple_glyphs")
	_gate(Vector2(16.4, 46.7), 101, 3.4, 0.0, "temple_red")
	_gate(Vector2(-14.8, 46.85), 79, 3.4, 0.0, "temple_turquoise")
	_gate(Vector2(39.6, 28.2), 16, 3.4, 0.0, "temple_red")
	_gate(Vector2(36.0, -4.2), 0, 3.8, 0.0, "temple_red")
	_gate(Vector2(-43.6, 16.0), 343, 3.4, 0.0, "temple_turquoise")
	_gate(Vector2(-32.5, 1.2), 0, 3.0, 0.0, "temple_turquoise")
	_gate(Vector2(21.6, 4.6), 350, 3.0, 0.0, "temple_red")
	# Cover: carved stones, fallen drums and stelae, off the middle of each lane.
	for stone: Array in [
			["block", 20.6, 47.6, 1.6, 1.25, 1.3, 20, "temple_glyphs"], ["block", 32.6, 37.6, 1.3, 1.9, 1.3, 40, "temple_blocks"],
			["stela", 42.0, 20.4, 1.4, 3.0, 0.6, 290, ""], ["block", 37.8, 10.6, 1.5, 1.2, 1.3, 70, "temple_glyphs"],
			["block", 34.2, 1.4, 1.3, 1.2, 1.6, 0, "temple_blocks"],
			["block", -19.0, 48.0, 1.6, 1.25, 1.3, 340, "temple_glyphs"], ["block", -36.4, 35.2, 1.3, 2.0, 1.4, 50, "temple_blocks"],
			["block", -47.6, 25.0, 1.2, 1.25, 1.9, 0, "temple_glyphs"], ["stela", -40.2, 7.6, 1.4, 3.0, 0.6, 60, ""],
			["block", -50.6, -6.2, 1.5, 1.2, 1.4, 12, "temple_blocks"],
			["block", -18.4, 28.8, 1.3, 1.2, 1.3, 25, "temple_glyphs"], ["block", -27.6, 14.2, 1.3, 1.9, 1.2, 20, "temple_blocks"],
			["block", 18.0, 28.4, 1.2, 1.9, 1.2, 25, "temple_blocks"], ["block", 24.4, 13.2, 1.2, 1.2, 1.5, 10, "temple_glyphs"],
			["stone_head", 24.8, -0.6, 2.4, 2.8, 2.1, 235, ""], ["block", 17.6, -3.4, 1.4, 1.2, 1.4, 15, "temple_glyphs"],
			["stela", 6.2, 28.6, 1.6, 3.2, 0.7, 160, ""], ["stela", -6.4, 29.4, 1.6, 3.2, 0.7, 75, ""], ["block", 1.4, 31.6, 1.8, 1.2, 1.3, 10, "temple_glyphs"],
			["block", 7.2, 19.6, 1.3, 1.25, 1.5, 0, "temple_blocks"], ["block", -6.8, -11.0, 1.4, 1.25, 1.4, 20, "temple_blocks"],
			["block", 1.0, -10.8, 1.2, 1.9, 1.4, 0, "temple_glyphs"], ["block", 2.6, -20.4, 1.1, 1.2, 1.3, 30, "temple_glyphs"],
			["block", 10.8, -23.4, 1.3, 1.9, 1.3, 0, "temple_blocks"], ["block", 24.4, -43.4, 1.5, 1.2, 1.2, 8, "temple_glyphs"],
			["block", -20.6, -40.6, 1.5, 1.2, 1.2, 350, "temple_glyphs"], ["block", -23.2, -9.2, 1.1, 1.2, 1.3, 0, "temple_glyphs"]]:
		put(str(stone[0]), Vector3(float(stone[1]), COURT if float(stone[2]) == -9.2 else 0.0, float(stone[2])),
			Vector3(float(stone[3]), float(stone[4]), float(stone[5])), float(stone[6]), {}, str(stone[7]))
	# The defenders' observatory: a stepped drum with a jade sphere's stand.
	put("block", Vector3(-7.8, 0, -35.0), Vector3(3.2, 1.0, 3.2), 45, {}, "temple_blocks")
	put("column", Vector3(-7.8, 1.0, -35.0), Vector3(2.0, 1.6, 2.0), 0, {}, "temple_glyphs")
	put("block", Vector3(-7.8, 2.6, -35.0), Vector3(1.3, 1.3, 1.3), 45, {}, "jade_polished")
	# The expedition's camp where the attackers start.
	put("market_stall", Vector3(8.6, 0, 50.4), Vector3(3.0, 2.6, 1.6), 250, {}, "weathered_wood")
	put("braced_crate", Vector3(-9.6, 0, 46.0), Vector3(1.45, 1.1, 1.15), 15)
	put("braced_crate", Vector3(-9.8, 0, 47.6), Vector3(1.2, 0.9, 1.0), 70)
	put("sack_pile", Vector3(9.6, 0, 45.0), Vector3(1.6, 0.8, 1.1), 80)


# --- jungle ---------------------------------------------------------------------------------------

## Vines, ferns and flowers along the foot and the lip of every rock face that looks onto a lane.
func _edges() -> void:
	for chunk: Dictionary in _chunks:
		var shape := chunk["shape"] as PackedVector2Array
		var top := float(chunk["top"])
		for i: int in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			var length := a.distance_to(b)
			var along := (b - a) / maxf(length, 0.01)
			var out := Vector2(along.y, -along.x)
			var t := 1.3
			while t < length - 1.0:
				var at := a + along * t
				var found := area_at(at + out * 0.7)
				var pick := hash01(at, 5)
				var step := roundi((t - 1.3) / 1.15)
				if step % 2 == 1:
					_grow(at, out, found, hash01(at, 7))
				elif not found.is_empty() and area_at(at + out * 0.06).get("name", "") == found["name"]:
					_dress_edge(at, out, float(found["level"]), top, pick, bool(chunk["ruin"]), str(found["name"]))
				t += 1.15
	

## Undergrowth along the foot of the walls; nothing collides with it.
func _grow(at: Vector2, out: Vector2, found: Dictionary, pick: float) -> void:
	if found.is_empty() or float(found["level"]) == POOL or pick > 0.8:
		return
	if SLOPES.any(func(slope: Array) -> bool: return slope[0] == found["name"]):
		return
	var spot := Vector3(at.x + out.x * 0.28, float(found["level"]), at.y + out.y * 0.28)
	if pick < 0.24:
		put("fern", spot, Vector3(1.3, 0.75, 1.3), pick * 900.0, {}, "jungle_leaves")
	else:
		put("grass_tuft", spot, Vector3(0.9 + pick * 0.7, 0.35 + pick * 0.35, 0.9 + pick * 0.7), pick * 900.0, {}, "jungle_grass" if pick < 0.6 else "jungle_leaves")


func _dress_edge(at: Vector2, out: Vector2, level: float, top: float, pick: float, ruin: bool, where: String) -> void:
	var yaw := rad_to_deg(atan2(out.x, out.y))
	var sloped := SLOPES.any(func(slope: Array) -> bool: return slope[0] == where)
	if pick < 0.42:
		var drop := minf(top - level - 1.2, 1.8 + pick * 6.0)
		put("vine_curtain", Vector3(at.x + out.x * 0.09, top - 0.3 - drop, at.y + out.y * 0.09), Vector3(1.5 + pick * 2.4, drop, 0.16), yaw, {},
			"jungle_leaves" if pick < 0.2 else "jungle_leaves_deep")
	if pick > 0.3 and pick < 0.62 and not sloped and level != POOL:
		put("fern", Vector3(at.x + out.x * 0.2, level, at.y + out.y * 0.2), Vector3(1.4, 0.55 + pick * 0.4, 1.4), pick * 900.0, {},
			"jungle_leaves" if pick < 0.48 else "jungle_leaves_deep")
	elif pick > 0.9:
		# A spray of blossom tumbling over the lip.
		var side := Vector2(out.y, -out.x)
		for k: int in 5:
			var spot := at + side * (float(k) - 2.0) * 0.34 + out * 0.12
			var size := 0.26 + 0.2 * hash01(spot, 11)
			put("block", Vector3(spot.x, top - 0.55 - 0.7 * hash01(spot, 12), spot.y), Vector3(size, size, size * 0.8), yaw + 45.0 * hash01(spot, 13), {},
				"petal_magenta" if pick < 0.96 else "petal_gold")
	if ruin and pick > 0.62 and pick < 0.8 and not sloped:
		put("block", Vector3(at.x + out.x * 0.05, level + 1.5, at.y + out.y * 0.05), Vector3(1.7, 0.9, 0.16), yaw, {},
			"temple_turquoise" if at.x < -8.0 else "temple_red" if at.x > 14.0 else "temple_glyphs")


## Trees on the rock, clear of the lanes, and the great kapok over the ball court.
func _jungle() -> void:
	for chunk: Dictionary in _chunks:
		var shape := chunk["shape"] as PackedVector2Array
		if absf(_area(shape)) < 7.0:
			continue
		var middle := Vector2.ZERO
		for corner: Vector2 in shape:
			middle += corner / float(shape.size())
		if not Geometry2D.is_point_in_polygon(middle, shape) or middle.distance_to(Vector2(56, -25)) < 17.0:
			continue
		var pick := hash01(middle, 7)
		var base := Vector3(middle.x, float(chunk["top"]) - 0.05, middle.y)
		var far := area_at(middle).is_empty() and _clearance(middle) > 3.0
		if far and pick < 0.62:
			put("kapok_tree", base, Vector3(9.0 + pick * 6.0, 9.0 + pick * 9.0, 9.0 + pick * 6.0), pick * 720.0, {}, "jungle_leaves" if pick < 0.34 else "jungle_leaves_deep")
		elif _clearance(middle) > 1.2:
			if pick < 0.5:
				put("jungle_palm", base, Vector3(4.2, 4.6 + pick * 4.0, 4.2), pick * 720.0)
			else:
				put("fern", base, Vector3(2.6, 1.5, 2.6), pick * 720.0, {}, "jungle_leaves")
	put("kapok_tree", Vector3(-47.5, 2.0, -33.0), Vector3(22, 27, 22), 15)


## Metres from [param point] to the nearest lane.
func _clearance(point: Vector2) -> float:
	var nearest := INF
	for entry: Dictionary in _areas:
		var shape := entry["shape"] as PackedVector2Array
		for i: int in shape.size():
			nearest = minf(nearest, point.distance_to(Geometry2D.get_closest_point_to_segment(point, shape[i], shape[(i + 1) % shape.size()])))
	return nearest


func _lights() -> void:
	# Glowing jade in the caves and round the pool, fire at the sites.
	for glow: Array in [[Vector3(6.7, -2.4, -9.5), 90], [Vector3(10.5, -0.2, -14.5), 270], [Vector3(-17.2, -2.6, -1.9), 25], [Vector3(-19.4, -2.0, 1.6), 205],
			[Vector3(-9.2, -2.0, 18.5), 90], [Vector3(-5.2, -1.0, 22.0), 270]]:
		var at: Vector3 = glow[0]
		put("block", at, Vector3(0.5, 0.7, 0.3), float(glow[1]), {}, "glow_jade")
		lamp(at + Vector3(0, 0.3, 0) + Vector3(sin(deg_to_rad(float(glow[1]))), 0, cos(deg_to_rad(float(glow[1])))) * 0.7, 1.9, 9.0, "6ff0c0")
	lamp(Vector3(0, POOL + 1.6, -3.5), 1.0, 9.0, "7fe8cc")
	lamp(Vector3(4.5, POOL + 1.6, 10.5), 1.0, 9.0, "7fe8cc")
	for fire: Vector3 in [Vector3(28.0, TERRACE, -30.4), Vector3(35.8, TERRACE, -30.4), Vector3(-33.4, COURT, -30.4), Vector3(-22.0, COURT, -14.2),
			Vector3(-3.4, 0, -44.6), Vector3(4.2, 0, -44.4), Vector3(17.0, 0, 1.6)]:
		put("brazier", fire, Vector3(0.7, 1.0, 0.7))


# --- match ----------------------------------------------------------------------------------------

## Both trunks can be crossed, rim to rim.
func _check(analysis: MapAnalysis) -> bool:
	var across := analysis.path_length(Vector3(-4, 0, -14), Vector3(5, 0, 18))
	print("over the Well: %.1f m" % across)
	return across > 0.0 and across < 42.0


func _gameplay() -> void:
	spawns("attack", Vector3(0, 0, 49.5), 0, Vector3(20, 3, 9))
	spawns("defence", Vector3(0, 0, -41.0), 180, Vector3(18, 3, 9))
	put("bombsite", SITE_A, Vector3(10, 3, 9), 0, {"site": "A"})
	put("bombsite", SITE_B, Vector3(10, 3, 8.5), 0, {"site": "B"})


func _callouts() -> void:
	area("Basecamp", -11, 12, 43.5, 53.5)
	area("Root Causeway", -7.5, 0, 35, 42.5)
	area("Howler Court", -9, 11.5, 26.5, 34)
	area("South Rim", 0.5, 8.5, 15.5, 25.5)
	area("Moss Steps", -9.4, -5, 14, 25.5, "", POOL)
	area("Shrine Island", -4, 0.4, 3.6, 7.8, "mid")
	area("The Pool", -11, 11, -7, 15, "", POOL)
	area("North Rim", -9, 2.5, -15.5, -7.5)
	area("Quetzal Passage", -1, 5.4, -29, -17)
	area("Observatory", -12, 12, -45.5, -31)
	area("Orchid Trail", 26, 44, 12, 46)
	area("Sun Stairs", 33, 39, -6, -1.6, "entrance_a")
	area("Stela Path", 14, 26, 6, 31)
	area("Idol Room", 16, 26.5, -5.4, 2.4, "entrance_a")
	area("Bat Stair", 6.3, 10.9, -17.8, -5.6, "", POOL)
	area("West Gate", 12.2, 19.4, -24, -19, "entrance_a")
	area("Sun Terrace", 20, 40, -31, -13.4, "", TERRACE)
	area("Obsidian Lane", 13, 35, -45, -36)
	area("Fern Gully", -49, -26, 5, 46)
	area("Crocodile Bend", -53.4, -45, -16.4, -4)
	area("Gully Ramp", -52.6, -47.6, -22.4, -16.6, "entrance_b")
	area("Overlook", -35, -16, 2.4, 30)
	area("Overlook Ramp", -35, -30, -2.4, 1.6, "entrance_b")
	area("Sluice", -26.8, -20.8, -10, -1, "entrance_b", COURT)
	area("Vine Ledge", -20.6, -11, -19.5, -11)
	area("Drowned Court", -43, -21, -31, -11, "", COURT)
	area("Priest's Walk", -35, -14, -44, -37)


func _tactical() -> void:
	anchor("Altar", "plant", Vector3(30.5, TERRACE, -23.2))
	anchor("Fallen Stone", "plant", Vector3(28.4, TERRACE, -19.0))
	anchor("Terrace Edge", "plant", Vector3(34.2, TERRACE, -20.4))
	anchor("Centre Court", "plant", Vector3(-32, COURT, -20.5))
	anchor("Ring End", "plant", Vector3(-28.4, COURT, -19.4))
	anchor("West End", "plant", Vector3(-35.8, COURT, -21.6))
	anchor("Shrine", "default", Vector3(-1.6, 0, 6.2))
	anchor("Rim Watch", "default", Vector3(3.4, 0, 22.0))
	anchor("Idol Shadow", "default", Vector3(20.6, 0, -1.6))
	anchor("Gully Stone", "default", Vector3(-48.0, 0, -7.6))
	anchor("Terrace smoke", "utility", Vector3(35.0, 0, 5.0))
	anchor("Court smoke", "utility", Vector3(-33.2, 0, 4.0))
	anchor("Rim flash", "utility", Vector3(5.6, 0, 23.6))
	anchor("Sluice flash", "utility", Vector3(-24.6, COURT, -5.2))
	hint("ai_hold", Vector3(35.4, TERRACE, -28.6), 180, "A")
	hint("ai_hold", Vector3(23.4, TERRACE, -25.6), 200, "A")
	hint("ai_hold", Vector3(28.8, TERRACE, -29.6), 180, "A")
	hint("ai_hold", Vector3(-32.2, COURT, -29.2), 180, "B")
	hint("ai_hold", Vector3(-23.4, COURT, -18.4), 90, "B")
	hint("ai_hold", Vector3(-40.0, COURT, -29.2), 200, "B")
	hint("ai_angle", Vector3(-4.0, 0, -12.4), 180, "")
	hint("ai_cover", Vector3(1.0, 0, -13.0), 180, "")
