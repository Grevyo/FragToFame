class_name MapSpace
extends RefCounted
## How tight a map plays: the clear width and the longest line of sight at every spot bots can
## stand on, measured with rays at eye height against the map's own collision.
##
## Usage: [code]var space := await MapSpace.measure(doc, analysis, node_in_the_tree)[/code].
##
## "Width" is the narrowest clear span through a spot, so a corridor reads as its width and the
## middle of a square as the square's side. "Sight" is the distance to the furthest floor visible
## from a spot: skylines, scenery and sky seen over a wall do not count.

const SPACING: float = 1.0
const EYE: float = 1.5
## Rays per full turn (an even number: opposite rays pair up into widths).
const RAYS: int = 72
const REACH: float = 200.0
## A spot wider than this is open ground (a square or a site, not a lane).
const OPEN_WIDTH: float = 10.0
## Limits official maps are held to (metres; share of floor).
const MAX_MEDIAN_WIDTH: float = 7.5
const MAX_OPEN_SHARE: float = 0.25
const MAX_LONG_SIGHT: float = 45.0
const MAX_SIGHT: float = 62.0

var points: PackedVector3Array
var widths: PackedFloat32Array
var sights: PackedFloat32Array
## The end of each spot's longest line of sight.
var sight_ends: PackedVector3Array


static func measure(doc: MapDocument, analysis: MapAnalysis, host: Node) -> MapSpace:
	var space := MapSpace.new()
	space.points = analysis.floor_samples(SPACING)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	host.add_child(viewport)
	viewport.add_child(MapBuilder.build(doc, MapBuilder.Mode.RUNTIME))
	for i: int in 3:
		await host.get_tree().physics_frame
	space._cast(viewport.find_world_3d().direct_space_state)
	viewport.queue_free()
	return space


func median_width() -> float:
	return _share(widths, 0.5)


## Share of the floor that is open ground.
func open_share() -> float:
	var open := 0
	for width: float in widths:
		open += 1 if width > OPEN_WIDTH else 0
	return float(open) / maxf(widths.size(), 1.0)


## The sightline only one spot in ten beats.
func long_sight() -> float:
	return _share(sights, 0.9)


func max_sight() -> float:
	return _share(sights, 1.0)


func within_limits() -> bool:
	return not points.is_empty() and median_width() <= MAX_MEDIAN_WIDTH and open_share() <= MAX_OPEN_SHARE \
		and long_sight() <= MAX_LONG_SIGHT and max_sight() <= MAX_SIGHT


func summary() -> String:
	return "%d spots · width median %.1f m · open ground %.0f%% · sightlines median %.0f m, long %.0f m, longest %.0f m" % [
		points.size(), median_width(), open_share() * 100.0, _share(sights, 0.5), long_sight(), max_sight()]


## The longest sightlines, each from a different part of the map, as "81 m from (x, y, z) to (x, z)".
func longest_lines(count: int) -> Array[String]:
	var order := range(points.size())
	order.sort_custom(func(a: int, b: int) -> bool: return sights[a] > sights[b])
	var lines: Array[String] = []
	var used: Array[Vector3] = []
	for index: int in order:
		if used.any(func(at: Vector3) -> bool: return at.distance_to(points[index]) < 6.0):
			continue
		used.append(points[index])
		lines.append("%.0f m from (%.0f, %.0f, %.0f) to (%.0f, %.0f)" % [sights[index], points[index].x, points[index].y,
			points[index].z, sight_ends[index].x, sight_ends[index].z])
		if lines.size() >= count:
			break
	return lines


func _cast(space: PhysicsDirectSpaceState3D) -> void:
	var floor_at: Dictionary[Vector2i, PackedFloat32Array] = {}
	for point: Vector3 in points:
		var cell := _cell(point)
		if not floor_at.has(cell):
			floor_at[cell] = PackedFloat32Array()
		floor_at[cell].append(point.y)
	for point: Vector3 in points:
		var eye := point + Vector3(0, EYE, 0)
		var clear := PackedFloat32Array()
		var sight := 0.0
		var sight_end := point
		for ray: int in RAYS:
			var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * ray / RAYS)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + direction * REACH, Hitscan.LAYER_WORLD))
			var distance := REACH if hit.is_empty() else eye.distance_to(hit["position"] as Vector3)
			clear.append(distance)
			# The furthest floor under this ray that a player could stand on and be seen.
			var along := distance
			while along > sight:
				var spot := point + direction * along
				if _has_floor(floor_at, spot):
					sight = along
					sight_end = spot
					break
				along -= SPACING
		var width := INF
		@warning_ignore("integer_division")
		var half := RAYS / 2
		for ray: int in half:
			width = minf(width, clear[ray] + clear[ray + half])
		widths.append(width)
		sights.append(sight)
		sight_ends.append(sight_end)


## True when there is floor at [param spot] whose standing player crosses the eye line.
static func _has_floor(floor_at: Dictionary[Vector2i, PackedFloat32Array], spot: Vector3) -> bool:
	for height: float in floor_at.get(_cell(spot), PackedFloat32Array()):
		if absf(height - spot.y) < EYE:
			return true
	return false


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / SPACING), roundi(point.z / SPACING))


static func _share(values: PackedFloat32Array, share: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[clampi(int(share * sorted.size()), 0, sorted.size() - 1)]
