class_name ShapeTools
extends RefCounted
## Building with outlines: upright solids of any footprint, cutting one shape out of others, stepping
## a shape up, filling the space round floors with rock, and growing plants along walls. The Creation
## Studio's Shapes tools and the official maps' authoring sessions both work through here, so what an
## official map is built from can be built by hand. Pure data: nothing here touches the scene.
##
## A "shape" is {"outline": PackedVector2Array (world x/z, counter-clockwise), "base": float, "top": float}.

## Outlines with more corners than this are split, to stay inside a brush's limits.
const MAX_CORNERS: int = 60
const MIN_AREA: float = 0.05
const MIN_HEIGHT: float = 0.05
## Shapes must share more height than this to cut each other (resting on a floor is not overlapping it).
const TOUCH: float = 0.01
## Rock narrower than this between two floors becomes floor: a sliver is never a wall.
const SEAM_WIDTH: float = 0.9
const MAX_ROCKS: int = 900
## Clipping can leave specks smaller than this (m²) that look like holes.
const MIN_HOLE: float = 0.0005
const MAX_SPLITS: int = 6
## The looks "Fill with rock" offers: name -> [rock, lip along its top].
const ROCK_STYLES: Dictionary[String, Array] = {
	"Jungle rock": ["jungle_cliff", "jungle_grass"],
	"Temple ruin": ["temple_blocks", "temple_glyphs"],
	"Limestone": ["limestone", "limestone"],
	"Sandstone": ["sandstone", "sandstone"],
}


# --- Shapes ---------------------------------------------------------------------------------------

## The upright shape a piece is: a block, floor or wall, a flat drawn surface or an upright solid.
## {} for anything else (slopes, crates and props, zones, free-form brushes).
static func shape_of(piece: Dictionary) -> Dictionary:
	var type := str(piece.get("type", ""))
	var position: Vector3 = piece["position"]
	var size: Vector3 = piece["size"]
	var props: Dictionary = piece.get("props", {})
	if PieceCatalog.kind(type) == "block" and str(PieceCatalog.info(type)["group"]) == "Structure":
		return _shape(footprint(piece), position.y, position.y + size.y)
	if type == "drawn_surface":
		for entry: Array in props.get("outline", []):
			if absf(float(entry[1]) - 1.0) * size.y > TOUCH:
				return {}
		return _shape(_surface_outline(piece), position.y, position.y + size.y)
	if type != "mesh_brush":
		return {}
	var points := BrushGeometry.local_points(size, props)
	var count := points.size() >> 1
	if points.size() < 6 or points.size() % 2 != 0:
		return {}
	var corners := PackedVector2Array()
	var transform := MapDocument.piece_transform(piece)
	for i: int in count:
		var low := points[i]
		var high := points[i + count]
		if absf(low.y) > TOUCH or absf(high.y - size.y) > TOUCH or Vector2(low.x - high.x, low.z - high.z).length() > TOUCH:
			return {}
		var at := transform * low
		corners.append(Vector2(at.x, at.z))
	return _shape(corners, position.y, position.y + size.y)


## The ground a floor-like piece covers, "top" being its highest point: slopes, ramps and stairs too.
static func _covered(piece: Dictionary) -> Dictionary:
	var shape := shape_of(piece)
	if not shape.is_empty():
		shape["flat"] = true
		return shape
	var at: Vector3 = piece["position"]
	var outline := _surface_outline(piece) if str(piece["type"]) == "drawn_surface" else footprint(piece)
	shape = _shape(outline, at.y, at.y + (piece["size"] as Vector3).y)
	if not shape.is_empty():
		shape["flat"] = false
	return shape


static func _surface_outline(piece: Dictionary) -> PackedVector2Array:
	var corners := PackedVector2Array()
	var transform := MapDocument.piece_transform(piece)
	var size: Vector3 = piece["size"]
	for entry: Array in (piece["props"] as Dictionary).get("outline", []):
		var at := transform * Vector3(float(entry[0]) * size.x, 0, float(entry[2]) * size.z)
		corners.append(Vector2(at.x, at.z))
	return corners


## True when [param outline] can be built on: enough corners, some size, and it does not cross itself.
static func is_outline(outline: PackedVector2Array) -> bool:
	var flat := PackedVector3Array()
	for corner: Vector2 in outline:
		flat.append(Vector3(corner.x, 0, corner.y))
	return not PolygonSurface.piece(flat, 0.2).is_empty()


static func _shape(outline: PackedVector2Array, base: float, top: float) -> Dictionary:
	if outline.size() < 3 or absf(area(outline)) < MIN_AREA:
		return {}
	return {"outline": facing_up(outline), "base": base, "top": top}


## The four corners of a piece's box on the ground.
static func footprint(piece: Dictionary) -> PackedVector2Array:
	var half := (piece["size"] as Vector3) / 2.0
	var transform := MapDocument.piece_transform(piece)
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-half.x, -half.z), Vector2(half.x, -half.z), Vector2(half.x, half.z), Vector2(-half.x, half.z)]:
		var at := transform * Vector3(corner.x, 0, corner.y)
		corners.append(Vector2(at.x, at.z))
	return corners


static func facing_up(outline: PackedVector2Array) -> PackedVector2Array:
	var result := outline.duplicate()
	if Geometry2D.is_polygon_clockwise(result):
		result.reverse()
	return result


static func ring(centre: Vector2, radius: float, sides: int, turn: float = 0.0) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i: int in sides:
		outline.append(centre + Vector2.from_angle(TAU * (float(i) + turn) / float(sides)) * radius)
	return outline


## An upright solid as a brush row for the studio ({"vertices", "faces", "two_sided", "material"}).
## Its bottom is open: it always stands on something.
static func prism_row(outline: PackedVector2Array, base: float, height: float, material: String = "", closed: bool = false) -> Dictionary:
	var count := outline.size()
	var vertices: Array = []
	for level: float in [base, base + height]:
		for corner: Vector2 in outline:
			vertices.append([corner.x, level, corner.y])
	var faces: Array = []
	var triangles := Geometry2D.triangulate_polygon(outline)
	for index: int in triangles:
		faces.append(index + count)
	if closed:
		faces.append_array(Array(triangles))
	for i: int in count:
		var next := (i + 1) % count
		faces.append_array([i, next, next + count, i, next + count, i + count])
	return {"vertices": vertices, "faces": faces, "two_sided": true, "material": material}


## Solid pieces standing on [param outline] (more than one when it has very many corners).
static func solids(outline: PackedVector2Array, base: float, height: float, material: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var body := clean(outline)
	if body.size() < 3 or absf(area(body)) < MIN_AREA or height < MIN_HEIGHT:
		return result
	if body.size() > MAX_CORNERS:
		var middle := Vector2.ZERO
		for corner: Vector2 in body:
			middle += corner / float(body.size())
		for half: PackedVector2Array in halves(body, middle.x):
			if half.size() < body.size():
				result.append_array(solids(half, base, height, material))
		return result
	if Geometry2D.triangulate_polygon(body).is_empty():
		return result
	var row := prism_row(body, base, height, material, true)
	var piece := BrushGeometry.piece(row["vertices"], row["faces"], true)
	if not piece.is_empty():
		piece["material"] = material
		result.append(piece)
	return result


## A lane [param width] wide along [param points], each at its own height: one surface per leg, with the
## corners mitred. Two points at different heights make a slope.
static func path(points: PackedVector3Array, width: float, thickness: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i: int in points.size():
		var before := _direction(points[maxi(i - 1, 0)], points[mini(maxi(i, 1), points.size() - 1)])
		var after := _direction(points[mini(i, points.size() - 2)], points[mini(i + 1, points.size() - 1)]) if points.size() > 1 else Vector2.ZERO
		if before == Vector2.ZERO or after == Vector2.ZERO:
			return []
		var side := (before + after).normalized().orthogonal()
		var stretch := side.dot(before.orthogonal())
		if stretch < 0.35:
			return []  # The lane doubles back on itself.
		side *= width / 2.0 / stretch
		left.append(points[i] + Vector3(side.x, 0, side.y))
		right.append(points[i] - Vector3(side.x, 0, side.y))
	for i: int in points.size() - 1:
		var leg := PolygonSurface.piece(PackedVector3Array([left[i], left[i + 1], right[i + 1], right[i]]), thickness)
		if leg.is_empty():
			return []
		leg["group"] = "path" if points.size() > 2 else ""
		result.append(leg)
	return result


static func _direction(from: Vector3, to: Vector3) -> Vector2:
	return Vector2(to.x - from.x, to.z - from.z).normalized()


# --- Cutting --------------------------------------------------------------------------------------

## [param target] with [param cutter]'s shape taken out of it, as new pieces; null when they do not
## overlap. A cutter shorter than the target leaves what is above and below it: a tunnel or a window.
static func cut(target: Dictionary, cutter: Dictionary) -> Variant:
	var shape := shape_of(target)
	if shape.is_empty() or cutter.is_empty():
		return null
	var outline: PackedVector2Array = shape["outline"]
	var hole: PackedVector2Array = cutter["outline"]
	var base := float(shape["base"])
	var top := float(shape["top"])
	var low := maxf(base, float(cutter["base"]))
	var high := minf(top, float(cutter["top"]))
	if high - low <= TOUCH:
		return null
	var inside: Array[PackedVector2Array] = []
	for part: PackedVector2Array in Geometry2D.intersect_polygons(outline, hole):
		if absf(area(part)) >= MIN_AREA:
			inside.append(part)
	if inside.is_empty():
		return null
	var result: Array[Dictionary] = []
	for part: PackedVector2Array in minus(outline, hole):
		result.append_array(_remade(target, part, base, top))
	for part: PackedVector2Array in inside:
		if low - base >= MIN_HEIGHT:
			result.append_array(_remade(target, part, base, low))
		if top - high >= MIN_HEIGHT:
			result.append_array(_remade(target, part, high, top))
	return result


## Part of [param source] as a piece of the same kind, finish, layer and group.
static func _remade(source: Dictionary, outline: PackedVector2Array, base: float, top: float) -> Array[Dictionary]:
	var type := str(source["type"])
	var body := clean(outline)
	var result: Array[Dictionary] = []
	if body.size() < 3 or absf(area(body)) < MIN_AREA:
		return result
	if PieceCatalog.is_walkable(type) and body.size() <= PolygonSurface.MAX_POINTS:
		var corners := PackedVector3Array()
		for corner: Vector2 in body:
			corners.append(Vector3(corner.x, top, corner.y))
		var flat := PolygonSurface.piece(corners, top - base)
		if not flat.is_empty():
			result.append(flat)
	if result.is_empty():
		result = solids(body, base, top - base)
	var material := str(source.get("material", ""))
	for piece: Dictionary in result:
		piece["material"] = material if not material.is_empty() else PieceCatalog.default_material(type)
		piece["layer"] = source.get("layer", MapDocument.DEFAULT_LAYER)
		piece["group"] = source.get("group", "")
		var props: Dictionary = source.get("props", {})
		if props.has("relief"):
			(piece["props"] as Dictionary)["relief"] = props["relief"]
	return result


## [param part] minus [param cutter] as simple polygons. Where the cutter would leave a hole (it
## sits wholly inside the part), the part is first split in two through that hole. Specks that
## clipping leaves behind do not count as holes, and [param depth] bounds the splitting.
static func minus(part: PackedVector2Array, cutter: PackedVector2Array, depth: int = 0) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var hole := PackedVector2Array()
	for piece: PackedVector2Array in Geometry2D.clip_polygons(part, cutter):
		if not Geometry2D.is_polygon_clockwise(piece):
			result.append(piece)
		elif absf(area(piece)) > MIN_HOLE:
			hole = piece
	if hole.is_empty() or depth >= MAX_SPLITS:
		return result
	result.clear()
	var middle := 0.0
	var through := cutter if depth == 0 else hole
	for corner: Vector2 in through:
		middle += corner.x / through.size()
	for half: PackedVector2Array in halves(part, middle):
		result.append_array(minus(half, cutter, depth + 1))
	return result


## [param polygon] cut by the vertical line x = [param at].
static func halves(polygon: PackedVector2Array, at: float) -> Array[PackedVector2Array]:
	var low := INF
	var high := -INF
	for corner: Vector2 in polygon:
		low = minf(low, corner.y)
		high = maxf(high, corner.y)
	var left := PackedVector2Array([Vector2(-1e4, low - 1), Vector2(at, low - 1), Vector2(at, high + 1), Vector2(-1e4, high + 1)])
	var right := PackedVector2Array([Vector2(at, low - 1), Vector2(1e4, low - 1), Vector2(1e4, high + 1), Vector2(at, high + 1)])
	var result: Array[PackedVector2Array] = []
	result.append_array(Geometry2D.intersect_polygons(polygon, left))
	result.append_array(Geometry2D.intersect_polygons(polygon, right))
	return result


## [param polygon] without corners closer than 2 cm to the previous one or lying on a straight
## run (clipping leaves both).
static func clean(polygon: PackedVector2Array) -> PackedVector2Array:
	var kept := PackedVector2Array()
	for corner: Vector2 in polygon:
		if kept.is_empty() or kept[-1].distance_to(corner) > 0.02:
			kept.append(corner)
	if kept.size() > 1 and kept[0].distance_to(kept[-1]) <= 0.02:
		kept.remove_at(kept.size() - 1)
	var result := PackedVector2Array()
	for i: int in kept.size():
		var before := kept[posmod(i - 1, kept.size())]
		var after := kept[(i + 1) % kept.size()]
		if absf((kept[i] - before).cross(after - kept[i])) > 0.0004:
			result.append(kept[i])
	return result


static func area(shape: PackedVector2Array) -> float:
	var total := 0.0
	for i: int in shape.size():
		var next := shape[(i + 1) % shape.size()]
		total += shape[i].x * next.y - next.x * shape[i].y
	return total / 2.0


# --- Stepping up ----------------------------------------------------------------------------------

## A layer on top of [param shape], [param inset] metres in from its edge all round (negative: a lip
## that hangs over it). Empty when nothing is left of it.
static func step_up(shape: Dictionary, inset: float, height: float, material: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if shape.is_empty():
		return result
	var outline: PackedVector2Array = shape["outline"]
	var tiers: Array[PackedVector2Array] = [outline]
	if absf(inset) > 0.001:
		tiers = Geometry2D.offset_polygon(outline, -inset, Geometry2D.JOIN_MITER)
	for tier: PackedVector2Array in tiers:
		if not Geometry2D.is_polygon_clockwise(tier):
			result.append_array(solids(tier, float(shape["top"]), height, material))
	return result


# --- Rock round floors ----------------------------------------------------------------------------

## Uneven rock filling the space round [param floors]: cells of about [param stone] metres, standing
## [param height] to [param height] + [param variation] above the floor beside them, with a lip along
## the top. [param others] are the rest of the map; rock never covers their floors, ramps or stairs.
## Slivers between two floors that almost meet become floor. Empty when there is nothing to fill round
## or the area is too big for the stone size.
static func fill_rock(floors: Array[Dictionary], others: Array[Dictionary], stone: float, height: float, variation: float,
		style: String, seed_value: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var open: Array[Dictionary] = []
	var bounds := Rect2()
	var lowest := INF
	for chosen: bool in [true, false]:
		for piece: Dictionary in (floors if chosen else others):
			if not PieceCatalog.is_walkable(str(piece["type"])):
				continue
			var shape := _covered(piece)
			if shape.is_empty():
				continue
			if chosen:
				for corner: Vector2 in shape["outline"]:
					bounds = Rect2(corner, Vector2.ZERO) if is_inf(lowest) else bounds.expand(corner)
					lowest = minf(lowest, float(shape["base"]))
			shape["chosen"] = chosen
			open.append(shape)
	stone = maxf(stone, 2.0)
	if is_inf(lowest) or (bounds.size.x / stone + 3.0) * (bounds.size.y / stone + 3.0) > MAX_ROCKS:
		return result
	var materials: Array = ROCK_STYLES.get(style, ROCK_STYLES.values()[0])
	var frame := bounds.grow(stone * 1.5)
	var seeds: Array[Vector2] = []
	for gx: int in ceili(frame.size.x / stone):
		for gz: int in ceili(frame.size.y / stone):
			var at := frame.position + Vector2(float(gx) + 0.5, float(gz) + 0.5) * stone
			seeds.append(at + Vector2(share(at, seed_value + 1) - 0.5, share(at, seed_value + 2) - 0.5) * stone * 0.7)
	for i: int in seeds.size():
		var cell := PackedVector2Array([frame.position, Vector2(frame.end.x, frame.position.y), frame.end, Vector2(frame.position.x, frame.end.y)])
		for j: int in seeds.size():
			if i != j and seeds[i].distance_to(seeds[j]) < stone * 3.4:
				cell = _nearer(cell, seeds[i], seeds[j])
		_fill_cell(result, cell, open, lowest - 1.0, height + share(seeds[i], seed_value + 3) * variation, materials)
	return result


static func _fill_cell(result: Array[Dictionary], cell: PackedVector2Array, open: Array[Dictionary], base: float, rise: float, materials: Array) -> void:
	if cell.size() < 3:
		return
	var grown := Geometry2D.offset_polygon(cell, 0.6)
	if grown.is_empty():
		return
	var level := -INF
	var chosen := false
	var parts: Array[PackedVector2Array] = [cell]
	for shape: Dictionary in open:
		var hole: PackedVector2Array = shape["outline"]
		if Geometry2D.intersect_polygons(grown[0], hole).is_empty():
			continue
		chosen = chosen or shape["chosen"]
		level = maxf(level, float(shape["top"]))
		var rest: Array[PackedVector2Array] = []
		for part: PackedVector2Array in parts:
			rest.append_array(minus(part, hole))
		parts = rest
	if not chosen:
		return
	for part: PackedVector2Array in parts:
		if absf(area(part)) < MIN_AREA:
			continue
		if Geometry2D.offset_polygon(part, -SEAM_WIDTH / 2.0).is_empty():
			result.append_array(solids(part, base, _level_beside(part, open) - base, str(materials[0])))
			continue
		var top := level + rise
		var lip := minf(0.7, rise / 2.0)
		result.append_array(solids(part, base, top - lip - base, str(materials[0])))
		for edge: PackedVector2Array in Geometry2D.offset_polygon(part, 0.16, Geometry2D.JOIN_MITER):
			if not Geometry2D.is_polygon_clockwise(edge):
				result.append_array(solids(edge, top - lip, lip, str(materials[1])))


## The level of the floor touching [param part]: flat floors count before the top of a slope.
static func _level_beside(part: PackedVector2Array, open: Array[Dictionary]) -> float:
	var level := -INF
	var slope := -INF
	for grown: PackedVector2Array in Geometry2D.offset_polygon(part, 0.1):
		for shape: Dictionary in open:
			if Geometry2D.intersect_polygons(grown, shape["outline"] as PackedVector2Array).is_empty():
				continue
			if shape["flat"]:
				level = maxf(level, float(shape["top"]))
			else:
				slope = maxf(slope, float(shape["top"]))
	return slope if is_inf(level) else level


## The half of [param cell] nearer to [param a] than to [param b].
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


## A steady number from 0 to 1 for a spot: the same place always looks the same.
static func share(point: Vector2, salt: int = 0) -> float:
	var h := (roundi(point.x * 10.0) * 73856093) ^ (roundi(point.y * 10.0) * 19349663) ^ (salt * 83492791)
	return float((absi(h) % 100003) % 1000) / 1000.0


# --- Plants ---------------------------------------------------------------------------------------

## Undergrowth along [param walls]: ferns and grass at their foot and vines from their lip, wherever
## they look onto a floor in [param pieces]. [param amount] is 0 (none) to 1 (thick).
static func grow_plants(walls: Array[Dictionary], pieces: Array[Dictionary], amount: float, seed_value: int = 0) -> Array[Dictionary]:
	var ground := _boxed(pieces)
	var faces := _boxed(walls)
	var result: Array[Dictionary] = []
	for wall: Dictionary in faces:
		var outline: PackedVector2Array = wall["outline"]
		for i: int in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			var length := a.distance_to(b)
			var along := (b - a) / maxf(length, 0.01)
			var out := Vector2(along.y, -along.x)
			var t := 0.7
			while t < length - 0.6:
				var at := a + along * t
				if share(at, seed_value + 5) < amount and not _is_covered(at + out * 0.01, wall, faces):
					_grow_at(result, at, out, float(wall["top"]), ground, share(at, seed_value + 7))
				t += 1.15
	return result


## Trees, palms and ferns standing on the open tops of [param rocks].
static func plant_tops(rocks: Array[Dictionary], amount: float, seed_value: int = 0) -> Array[Dictionary]:
	var tops := _boxed(rocks)
	var result: Array[Dictionary] = []
	for rock: Dictionary in tops:
		var outline: PackedVector2Array = rock["outline"]
		var middle := Vector2.ZERO
		for corner: Vector2 in outline:
			middle += corner / float(outline.size())
		var room := INF
		for i: int in outline.size():
			room = minf(room, middle.distance_to(Geometry2D.get_closest_point_to_segment(middle, outline[i], outline[(i + 1) % outline.size()])))
		if room < 1.0 or not Geometry2D.is_point_in_polygon(middle, outline) or _is_covered(middle, rock, tops) or share(middle, seed_value + 8) >= amount:
			continue
		var pick := share(middle, seed_value + 9)
		var at := Vector3(middle.x, float(rock["top"]) - 0.05, middle.y)
		if room > 3.0 and pick < 0.5:
			result.append(_plant("kapok_tree", at, Vector3(9.0 + pick * 6.0, 10.0 + pick * 9.0, 9.0 + pick * 6.0), pick * 720.0))
		elif pick < 0.75:
			result.append(_plant("jungle_palm", at, Vector3(4.2, 4.6 + pick * 3.0, 4.2), pick * 720.0))
		else:
			result.append(_plant("fern", at, Vector3(2.4, 1.4, 2.4), pick * 720.0))
	return result


## The upright shapes among [param pieces], each with its bounds as "box".
static func _boxed(pieces: Array[Dictionary]) -> Array[Dictionary]:
	var shapes: Array[Dictionary] = []
	for piece: Dictionary in pieces:
		var shape := shape_of(piece)
		if shape.is_empty():
			continue
		var outline: PackedVector2Array = shape["outline"]
		var box := Rect2(outline[0], Vector2.ZERO)
		for corner: Vector2 in outline:
			box = box.expand(corner)
		shape["box"] = box
		shapes.append(shape)
	return shapes


## True when another of [param shapes] sits on top of [param shape] at [param point].
static func _is_covered(point: Vector2, shape: Dictionary, shapes: Array[Dictionary]) -> bool:
	var top := float(shape["top"])
	return shapes.any(func(other: Dictionary) -> bool:
		return float(other["top"]) > top + TOUCH and float(other["base"]) <= top + TOUCH and _over(point, other))


static func _over(point: Vector2, shape: Dictionary) -> bool:
	return (shape["box"] as Rect2).has_point(point) and Geometry2D.is_point_in_polygon(point, shape["outline"] as PackedVector2Array)


static func _grow_at(result: Array[Dictionary], at: Vector2, out: Vector2, top: float, ground: Array[Dictionary], pick: float) -> void:
	# The floor in front of the wall; anything about as high as the wall means there is no open face.
	var level := -INF
	for shape: Dictionary in ground:
		if float(shape["base"]) < top and _over(at + out * 0.7, shape):
			level = maxf(level, float(shape["top"]))
	if is_inf(level) or top - level < 0.8:
		return
	var yaw := rad_to_deg(atan2(out.x, out.y))
	if pick < 0.36 and top - level > 2.2:
		var drop := minf(top - level - 1.2, 1.4 + pick * 5.0)
		result.append(_plant("vine_curtain", Vector3(at.x + out.x * 0.09, top - 0.1 - drop, at.y + out.y * 0.09), Vector3(1.5 + pick * 2.4, drop, 0.16), yaw))
	elif pick < 0.6:
		result.append(_plant("fern", Vector3(at.x + out.x * 0.26, level, at.y + out.y * 0.26), Vector3(1.35, 0.5 + pick * 0.5, 1.35), pick * 900.0))
	else:
		result.append(_plant("grass_tuft", Vector3(at.x + out.x * 0.28, level, at.y + out.y * 0.28), Vector3(1.0 + pick * 0.4, 0.3 + pick * 0.35, 1.0 + pick * 0.4), pick * 900.0))


static func _plant(type: String, at: Vector3, size: Vector3, yaw: float) -> Dictionary:
	return MapDocument.make_piece(type, at, MapDocument.normalise_rotation(yaw), size)
