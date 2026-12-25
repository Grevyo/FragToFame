extends "res://tools/map_author_base.gd"
## Shared steps for maps drawn as a plan of open ground (Afterhours, Whiteout).
##
## A subclass lists the ground people can stand on: SLOPES and yards, each an outline at its own level,
## earlier ones winning where two overlap. What is left between them becomes solid blocks ([method fill]),
## so streets, buildings and cliffs always meet exactly, at any angle. Blocks that stand inside a yard are
## added with [method isle]. Every wall that looks onto open ground is then a face ([method faces]) the
## map dresses in its own style.
##
## All of it is done with [ShapeTools], as the Creation Studio's Shape, Cut and Fill tools do it.

const FLOOR_DEPTH: float = 0.4

## Open ground: {name, shape, level, floor, slope}; earlier entries win where two overlap.
var _areas: Array[Dictionary] = []
## Solid blocks: {shape, base, top, material, isle}.
var _blocks: Array[Dictionary] = []
var _batch: Array[Dictionary] = []
## Bridges and platforms over other ground: {shape, level}.
var _decks: Array[Dictionary] = []
## Room that must stay empty for people on stairs over other ground: {name, shape, low, high}.
var _kept: Array[Dictionary] = []


## Pieces are gathered and added in one edit per layer: a map like this has thousands.
func put(type: String, position: Vector3, size: Vector3 = Vector3.ZERO, rotation: float = 0.0,
		props: Dictionary = {}, material: String = "") -> String:
	var piece := MapDocument.make_piece(type, position, rotation, size)
	(piece["props"] as Dictionary).merge(props, true)
	_queue(piece, material)
	return ""


func _queue(piece: Dictionary, material: String) -> void:
	piece["layer"] = studio.get("active_layer")
	piece["material"] = material
	_batch.append(piece)


func layer(layer_name: String) -> void:
	flush()
	super.layer(layer_name)


## Adds everything gathered so far.
func flush() -> void:
	if not _batch.is_empty():
		controller.add_pieces(_batch, "Build")
		_batch = []


## An upright solid of any outline.
func solid(outline: PackedVector2Array, base: float, height: float, material: String) -> void:
	for piece: Dictionary in ShapeTools.solids(outline, base, height, material):
		_queue(piece, material)


func brush(vertices: Array, faces: Array, material: String) -> void:
	var piece := BrushGeometry.piece(vertices, faces, true)
	if piece.is_empty():
		printerr("Brush refused near ", vertices[0])
		return
	_queue(piece, material)


# --- ground ---------------------------------------------------------------------------------------

func open_ground(area_name: String, outline: PackedVector2Array, level: float, floor_material: String, slope: bool = false) -> void:
	_areas.append({"name": area_name, "shape": ShapeTools.facing_up(outline), "level": level, "floor": floor_material, "slope": slope})


static func strip(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * width / 2.0
	return ShapeTools.facing_up(PackedVector2Array([a - side, b - side, b + side, a + side]))


func area_at(point: Vector2) -> Dictionary:
	for entry: Dictionary in _areas:
		if Geometry2D.is_point_in_polygon(point, entry["shape"] as PackedVector2Array):
			return entry
	return {}


func is_blocked(point: Vector2, level: float) -> bool:
	return _blocks.any(func(block: Dictionary) -> bool:
		return float(block["top"]) > level + 0.3 and float(block["base"]) < level + 1.5 and Geometry2D.is_point_in_polygon(point, block["shape"] as PackedVector2Array))


func _without(parts: Array[PackedVector2Array], cutter: PackedVector2Array) -> Array[PackedVector2Array]:
	var rest: Array[PackedVector2Array] = []
	for part: PackedVector2Array in parts:
		if Geometry2D.intersect_polygons(part, cutter).is_empty():
			rest.append(part)
		else:
			rest.append_array(ShapeTools.minus(part, cutter).filter(func(p: PackedVector2Array) -> bool: return absf(ShapeTools.area(p)) > 0.06))
	return rest


## Lays every yard's floor, and the ground under it down to [param bottom] in [param under] (material by
## level, "" = the rest).
func lay_ground(bottom: float, under: Callable) -> void:
	for i: int in _areas.size():
		var entry := _areas[i]
		if entry["slope"]:
			continue
		var level := float(entry["level"])
		var parts: Array[PackedVector2Array] = [entry["shape"] as PackedVector2Array]
		for before: int in i:
			parts = _without(parts, _areas[before]["shape"] as PackedVector2Array)
		for part: PackedVector2Array in parts:
			_floor_surface(part, level, FLOOR_DEPTH, str(entry["floor"]))
			solid(part, bottom, level - FLOOR_DEPTH - bottom, str(under.call(entry)))


## A flight of steps or a ramp: [name, low end, its level, high end, its level, width].
func slope_piece(slope: Array, type: String, material: String) -> void:
	var low: Vector2 = slope[1]
	var high: Vector2 = slope[3]
	var middle := (low + high) / 2.0
	var along := (high - low).normalized()
	put(type, Vector3(middle.x, float(slope[2]), middle.y), Vector3(float(slope[5]), float(slope[4]) - float(slope[2]), low.distance_to(high)),
		rad_to_deg(atan2(-along.x, -along.y)), {}, material)


# --- blocks ---------------------------------------------------------------------------------------

## Fills what is left round the yards with blocks of about [param size] metres. [param look] is given the
## middle of a block and the highest floor beside it, and returns [height above that floor, material].
## Slivers thinner than a wall become floor of the level beside them, in [param seam].
func fill(size: float, bottom: float, look: Callable, seam: String) -> void:
	var bounds := Rect2((_areas[0]["shape"] as PackedVector2Array)[0], Vector2.ZERO)
	for entry: Dictionary in _areas:
		for corner: Vector2 in entry["shape"]:
			bounds = bounds.expand(corner)
	var frame := bounds.grow(size * 1.4)
	var seeds: Array[Vector2] = []
	for gx: int in ceili(frame.size.x / size):
		for gz: int in ceili(frame.size.y / size):
			var at := frame.position + Vector2(float(gx) + 0.5, float(gz) + 0.5) * size
			seeds.append(at + Vector2(ShapeTools.share(at, 1) - 0.5, ShapeTools.share(at, 2) - 0.5) * size * 0.6)
	for i: int in seeds.size():
		var cell := PackedVector2Array([frame.position, Vector2(frame.end.x, frame.position.y), frame.end, Vector2(frame.position.x, frame.end.y)])
		for j: int in seeds.size():
			if i != j and seeds[i].distance_to(seeds[j]) < size * 3.4:
				cell = ShapeTools._nearer(cell, seeds[i], seeds[j])
		if cell.size() < 3:
			continue
		var near := Geometry2D.offset_polygon(cell, 0.6)[0]
		var level := -INF
		var parts: Array[PackedVector2Array] = [cell]
		for entry: Dictionary in _areas:
			var shape := entry["shape"] as PackedVector2Array
			if Geometry2D.intersect_polygons(near, shape).is_empty():
				continue
			level = maxf(level, float(entry["high"] if entry.has("high") else entry["level"]))
			parts = _without(parts, shape)
		if is_inf(level):
			continue
		for part: PackedVector2Array in parts:
			var body := ShapeTools.clean(part)
			if body.size() < 3:
				continue
			if Geometry2D.offset_polygon(body, -0.3).is_empty():
				var beside := _level_beside(body)
				solid(body, bottom, beside - bottom, seam)
				continue
			var middle := centre_of(body)
			var style: Array = look.call(middle, level)
			block(body, bottom, level + float(style[0]), str(style[1]))


## The lowest floor touching [param body], so that a sliver between two levels is never a step up.
func _level_beside(body: PackedVector2Array) -> float:
	var level := INF
	for grown: PackedVector2Array in Geometry2D.offset_polygon(body, 0.1):
		for entry: Dictionary in _areas:
			if not Geometry2D.intersect_polygons(grown, entry["shape"] as PackedVector2Array).is_empty():
				level = minf(level, float(entry["level"]))
	return 0.0 if is_inf(level) else level


static func centre_of(shape: PackedVector2Array) -> Vector2:
	var middle := Vector2.ZERO
	for corner: Vector2 in shape:
		middle += corner / float(shape.size())
	return middle


func block(outline: PackedVector2Array, base: float, top: float, material: String, isle_block: bool = false) -> void:
	var body := ShapeTools.facing_up(outline)
	_blocks.append({"shape": body, "base": base, "top": top, "material": material, "isle": isle_block})
	solid(body, base, top - base, material)


## A block standing inside a yard.
func isle(corners: Array, base: float, height: float, material: String) -> void:
	block(PackedVector2Array(corners), base, base + height, material, true)


## Every stretch of wall that looks onto open ground: {a, b, out, level, top, base, area, material, block}.
func faces() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in _blocks.size():
		var entry := _blocks[index]
		var shape := entry["shape"] as PackedVector2Array
		for i: int in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			var length := a.distance_to(b)
			if length < 0.5:
				continue
			var along := (b - a) / length
			var out := Vector2(along.y, -along.x)
			var run: Dictionary = {}
			var steps := maxi(ceili(length / 0.5), 1)
			for k: int in steps:
				var at := a + along * length * (float(k) + 0.5) / float(steps)
				var found := area_at(at + out * 0.6)
				if not found.is_empty() and (area_at(at + out * 0.08) != found or is_blocked(at + out * 0.3, float(found["level"]))):
					found = {}
				if not run.is_empty() and (found.is_empty() or run["area"] != found["name"]):
					result.append(run)
					run = {}
				if not found.is_empty():
					if run.is_empty():
						run = {"a": a + along * length * float(k) / float(steps), "out": out, "along": along, "level": float(found["level"]), "slope": found["slope"],
							"top": float(entry["top"]), "base": float(entry["base"]), "area": found["name"], "material": entry["material"], "isle": entry["isle"]}
					run["b"] = a + along * length * float(k + 1) / float(steps)
			if not run.is_empty():
				result.append(run)
	return result


## Every edge where a yard stops above a lower one: {a, b, out, along, level, low, area, below}.
func ledges() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in _areas:
		if entry["slope"]:
			continue
		var shape := entry["shape"] as PackedVector2Array
		for i: int in shape.size():
			_ledge_runs(result, entry, shape[i], shape[(i + 1) % shape.size()], 1.0)
		# Where a lower yard is cut out of this one, the edge is the lower one's.
		for other: Dictionary in _areas:
			if not other["slope"] and float(other["level"]) < float(entry["level"]) - 0.5:
				var cut := other["shape"] as PackedVector2Array
				for i: int in cut.size():
					_ledge_runs(result, entry, cut[i], cut[(i + 1) % cut.size()], -1.0)
	return result


func _ledge_runs(result: Array[Dictionary], entry: Dictionary, a: Vector2, b: Vector2, sense: float) -> void:
	var length := a.distance_to(b)
	if length < 0.4:
		return
	var along := (b - a) / length
	var out := Vector2(along.y, -along.x) * sense
	var steps := maxi(ceili(length / 0.5), 1)
	var run: Dictionary = {}
	for k: int in steps + 1:
		var at := a + along * length * (float(k) + 0.5) / float(steps)
		var below := area_at(at + out * 0.15) if k < steps else {}
		var level := float(entry["level"])
		var open: bool = not below.is_empty() and not below["slope"] and float(below["level"]) < level - 0.5 \
			and area_at(at - out * 0.15) == entry and not is_blocked(at - out * 0.2, level) and not is_blocked(at + out * 0.2, level) \
			and not _on_deck(at + out * 0.3, level)
		if not run.is_empty() and (not open or run["below"] != below["name"]):
			result.append(run)
			run = {}
		if open:
			if run.is_empty():
				run = {"a": a + along * length * float(k) / float(steps), "out": out, "along": along, "level": level, "low": float(below["level"]), "area": entry["name"], "below": below["name"]}
			run["b"] = a + along * length * float(k + 1) / float(steps)


# --- bridges and dressing -------------------------------------------------------------------------

## A bridge or platform with open space under it.
func deck(outline: PackedVector2Array, top: float, material: String) -> void:
	var shape := ShapeTools.facing_up(outline)
	_decks.append({"shape": shape, "level": top})
	_floor_surface(shape, top, FLOOR_DEPTH, material)


func _on_deck(point: Vector2, level: float) -> bool:
	return _decks.any(func(entry: Dictionary) -> bool:
		return absf(float(entry["level"]) - level) < 0.3 and Geometry2D.is_point_in_polygon(point, entry["shape"] as PackedVector2Array))


## A straight wall, rail or beam standing on [param y] between two points.
func run(a: Vector2, b: Vector2, thick: float, height: float, y: float, material: String) -> void:
	var middle := (a + b) / 2.0
	put("block", Vector3(middle.x, y, middle.y), Vector3(a.distance_to(b), height, thick), -rad_to_deg((b - a).angle()), {}, material)


## A slab over a block, standing out over its walls.
func cap(outline: PackedVector2Array, y: float, thick: float, overhang: float, material: String) -> void:
	for grown: PackedVector2Array in Geometry2D.offset_polygon(outline, overhang, Geometry2D.JOIN_MITER):
		solid(grown, y, thick, material)


## A roof rising from every wall of a block to one point.
func peaked_roof(outline: PackedVector2Array, y: float, rise: float, overhang: float, material: String) -> void:
	for grown: PackedVector2Array in Geometry2D.offset_polygon(outline, overhang, Geometry2D.JOIN_MITER):
		var middle := centre_of(grown)
		var points: Array = [[middle.x, y + rise, middle.y]]
		var triangles: Array = []
		for i: int in grown.size():
			points.append([grown[i].x, y, grown[i].y])
			triangles.append_array([0, i + 1, (i + 1) % grown.size() + 1])
		brush(points, triangles, material)


## A taut rope or rail between two points in space.
func cable(a: Vector3, b: Vector3, thick: float, material: String) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * thick / 2.0
	var up := side.cross(b - a).normalized() * thick / 2.0
	var points: Array = []
	for end: Vector3 in [a, b]:
		for corner: Vector3 in [side + up, up - side, -side - up, side - up]:
			points.append([end.x + corner.x, end.y + corner.y, end.z + corner.z])
	var triangles: Array = []
	for i: int in 4:
		var j := (i + 1) % 4
		triangles.append_array([i, j, j + 4, i, j + 4, i + 4])
	brush(points, triangles, material)


## A callout box; on slopes it is tall enough to hold both ends.
func zone(area_name: String, x1: float, x2: float, z1: float, z2: float, base: float = 0.0, role: String = "", tall: float = 3.0) -> void:
	put("callout", Vector3((x1 + x2) / 2.0, base, (z1 + z2) / 2.0), Vector3(x2 - x1, tall, z2 - z1), 0.0, {"name": area_name, "role": role})


## Keeps [param outline] free of buildings between two heights; [method check_clear] reports what stands there.
func keep_clear(what: String, outline: PackedVector2Array, low: float, high: float) -> void:
	_kept.append({"name": what, "shape": ShapeTools.facing_up(outline), "low": low, "high": high})


## Reports every building that stands in a flight of steps, a bridge or room kept with [method keep_clear].
func check_clear() -> bool:
	var rooms := _kept.duplicate()
	for entry: Dictionary in _areas:
		if entry["slope"]:
			rooms.append({"name": entry["name"], "shape": entry["shape"], "low": float(entry["high"]), "high": float(entry["high"]) + 1.8})
	# Low stalls may stand on a bridge; buildings may not.
	for entry: Dictionary in _decks:
		rooms.append({"name": "bridge at %s" % centre_of(entry["shape"] as PackedVector2Array), "shape": entry["shape"], "low": float(entry["level"]) + 2.5, "high": float(entry["level"]) + 1.8})
	var clear := true
	for room: Dictionary in rooms:
		for entry: Dictionary in _blocks:
			if float(entry["top"]) <= float(room["low"]) or float(entry["base"]) >= float(room["high"]):
				continue
			for inner: PackedVector2Array in Geometry2D.offset_polygon(room["shape"] as PackedVector2Array, -0.25):
				for part: PackedVector2Array in Geometry2D.intersect_polygons(inner, entry["shape"] as PackedVector2Array):
					if absf(ShapeTools.area(part)) > 0.1:
						printerr("A building stands in %s, near %s" % [room["name"], centre_of(part)])
						clear = false
	return clear
