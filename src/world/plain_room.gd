class_name PlainRoom
extends WorldPlace
## A room that works but is not designed yet: walls, a door to each neighbour, and a stand with a sign for each thing there is to do
## ([TownMap]). A scene in [constant DesignedRoom.FOLDER] takes its place.

const HEIGHT: float = 3.1
const STEP: float = 2.7

var half: Vector2 = Vector2(4.0, 3.5)


func _build() -> void:
	half = (_facts["size"] as Vector2) / 2.0
	var colour := _facts["colour"] as Color
	var ground := box(Vector3(half.x * 2.0, 0.2, half.y * 2.0), Vector3(0.0, -0.1, 0.0), Color("9a7c5c"))
	# A template keeps the plain colour: the pattern would make its file huge.
	if not bool(_facts.get("template", false)):
		_surface(ground, "planks")
	box(Vector3(half.x * 2.0, 0.2, half.y * 2.0), Vector3(0.0, HEIGHT + 0.1, 0.0), Color("c4c9d1"))
	for side: float in [-1.0, 1.0]:
		box(Vector3(half.x * 2.0 + 0.4, HEIGHT, 0.2), Vector3(0.0, HEIGHT / 2.0, side * (half.y + 0.1)), Color("7d8998"))
		box(Vector3(0.2, HEIGHT, half.y * 2.0), Vector3(side * (half.x + 0.1), HEIGHT / 2.0, 0.0), Color("8b96a4"))
	_text(str(_facts["name"]).to_upper(), Vector3(0.0, 2.75, -half.y + 0.02), 0.0, 84, half.x * 2.0 - 0.6)
	_text("Simple room, not designed yet", Vector3(0.0, 2.45, -half.y + 0.02), 0.0, 32, half.x * 2.0 - 0.6, Color("c9d2dc"))
	_doors()
	_things(colour)
	_board()
	_stands()
	for lamp: float in ([0.0] if half.x < 5.0 else [-half.x / 2.0, half.x / 2.0]):
		box(Vector3(1.6, 0.05, 0.35), Vector3(lamp, HEIGHT - 0.03, 0.0), Color("fff6e6"), false, 1.2)
		var light := OmniLight3D.new()
		light.position = Vector3(lamp, HEIGHT - 0.4, 0.0)
		light.omni_range = maxf(half.x, half.y) + 4.0
		light.light_color = Color("fff0dc")
		light.light_energy = 1.4
		add_child(light)


## The way back in the south wall, the ways on in the north wall.
func _doors() -> void:
	var doors := _facts["doors"] as Array
	for index: int in doors.size():
		var door := doors[index] as Dictionary
		var south := index == 0
		var x := 0.0 if south else half.x * 2.0 * (float(index) / doors.size() - 0.5)
		var z := half.y if south else -half.y
		var inward := -1.0 if south else 1.0
		box(Vector3(1.25, 2.3, 0.05), Vector3(x, 1.15, z + inward * 0.02), DARK, false)
		box(Vector3(1.05, 2.18, 0.07), Vector3(x, 1.09, z + inward * 0.03), Color("a4673f") if door["id"] == TownMap.EXIT else Color("38475a"), false)
		box(Vector3(0.05, 0.25, 0.05), Vector3(x + 0.4, 1.05, z + inward * 0.09), Color("d5d8dc"), false)
		spots.append({"id": door["id"], "at": Vector3(x, 0.0, z + inward * 0.95), "look": Vector3(x, 1.3, z), "label": door["label"]})
		if south:
			start = {"at": Vector3(x, 0.0, z + inward * 0.95), "look": Vector3(0.0, 1.4, 0.0)}


func _things(colour: Color) -> void:
	var things := _facts["things"] as Array
	for index: int in things.size():
		var thing := things[index] as Dictionary
		var side := -1.0 if index % 2 == 0 else 1.0
		var at := Vector3(side * (half.x - 0.4), 0.0, -half.y + 1.9 + floorf(index / 2.0) * STEP)
		box(Vector3(0.7, 0.9, 1.5), at + Vector3.UP * 0.45, Color("8a6a4a"))
		box(Vector3(0.05, 0.75, 1.9), Vector3(side * (half.x - 0.03), 1.75, at.z), colour.lerp(DARK, 0.45), false)
		_text(str(thing["label"]), Vector3(side * (half.x - 0.07), 1.75, at.z), -90.0 * side, 46, 1.75)
		spots.append({"id": thing["id"], "at": at - Vector3(side * 0.95, 0.0, 0.0), "look": Vector3(side * half.x, 1.5, at.z), "label": thing["label"]})


## What is on today, next to the way out.
func _board() -> void:
	var lines := _facts.get("board", []) as Array
	if not lines.is_empty():
		var width := half.x - 1.2
		var at := Vector3(-half.x / 2.0 - 0.3, 1.65, half.y - 0.03)
		box(Vector3(width, 2.0, 0.05), at, DARK, false)
		_text("TODAY\n" + "\n".join(lines), at - Vector3(0.0, 0.0, 0.04), 180.0, 32, width - 0.3)


## People stand in twos in the middle, out of the way of doors and things.
func _stands() -> void:
	for index: int in int(_facts["room_for"]):
		var pair := floori(index / 2.0)
		var x := (pair - (ceilf(int(_facts["room_for"]) / 2.0) - 1.0) / 2.0) * 1.9
		var z := -0.45 if index % 2 == 0 else 0.55
		stands.append({"at": Vector3(x, 0.0, z), "look": Vector3(x + 0.2, 1.4, -z), "kind": ""})
