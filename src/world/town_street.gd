class_name TownStreet
extends WorldPlace
## The street outside: home, the clothes shops, the internet café, the club house and the arena along one side ([AroundTown.room]).
## West to east is -X to +X; the buildings stand north, the road and the houses across it south.

const HALF_LENGTH: float = 23.0
const FRONT: float = -3.0
const ROAD: Vector2 = Vector2(0.6, 6.6)
const FAR_SIDE: float = 9.2
const BRICK: Color = Color("a5654d")
const PAVING: Color = Color("9aa0a8")

var passers: Array[Array] = []
var _day: bool = true


func _build() -> void:
	_day = is_day(int(_facts["minute"]))
	start = {"at": Vector3(-20.5, 0.0, -1.2), "look": Vector3(0.0, 1.4, -1.0)}
	_ground()
	var manager := bool(_facts["manager"])
	_house(-19.4, 7.2, 7.4, BRICK, "", &"home_living", "Go home", -17.2)
	_house(-10.6, 8.6, 5.2, Color("d8cbb2"), "THREADS & TRIMS", &"" if manager else &"mall_clothes", "Go shopping", -10.6, Color("b2517f"))
	_house(-1.6, 7.6, 6.2, Color("55707e"), "GAMING CENTRE", &"gaming", "Go into the gaming centre", -1.6, Color("57d9df"))
	var club := str(_facts["club"])
	_house(7.4, 8.8, 8.6, Color("dfe3e8"), club.to_upper() if not club.is_empty() else "TO LET", &"" if club.is_empty() else &"club", "Go into the club house", 7.4, _facts["colour"] as Color)
	_house(17.6, 9.8, 10.5, Color("2c3340"), "CITY ARENA", &"arena", "Go into the arena", 17.6, Color("ff8046"))
	_bus_stop()
	_kiosk()
	_across()
	_lamps()
	_light()
	stands = [{"at": Vector3(0.9, 0.0, -1.5), "look": Vector3(2.0, 1.5, 0.5), "kind": ""}, {"at": Vector3(2.0, 0.0, -0.9), "look": Vector3(0.9, 1.5, -1.5), "kind": ""},
		{"at": Vector3(-4.6, 0.0, -1.2), "look": Vector3(-4.0, 1.5, 3.0), "kind": ""}, {"at": Vector3(-7.0, 0.0, -0.9), "look": Vector3(-10.6, 1.5, -3.0), "kind": ""}]
	# People nobody knows, on their way somewhere: fewer of them at night.
	passers = [[Vector3(-22.0, 0.0, -0.1), Vector3(22.0, 0.0, -0.1)], [Vector3(20.0, 0.0, 7.9), Vector3(-21.0, 0.0, 7.9)], [Vector3(-12.0, 0.0, 8.4), Vector3(22.0, 0.0, 8.4)]]
	if not _day:
		passers.resize(1)


func air() -> Dictionary:
	return {"colour": Color("c3d2e6") if _day else Color("5a6ea5"), "energy": 0.75 if _day else 0.45, "sky": [Color("4f8fd0"), Color("d6e6f2")] if _day else [Color("060a17"), Color("26365a")]}


func _ground() -> void:
	var long := HALF_LENGTH * 2.0 + 8.0
	box(Vector3(long, 0.3, 40.0), Vector3(0.0, -0.27, 3.0), Color("3c4149"))
	box(Vector3(long, 0.12, ROAD.x - FRONT + 3.0), Vector3(0.0, -0.06, (FRONT - 3.0 + ROAD.x) / 2.0), PAVING)
	box(Vector3(long, 0.12, 6.0), Vector3(0.0, -0.06, ROAD.y + 3.0), PAVING)
	for edge: float in [ROAD.x, ROAD.y]:
		box(Vector3(long, 0.13, 0.16), Vector3(0.0, -0.06, edge), PAVING.lightened(0.25), false)
		# Nobody trips over the kerb.
		var ramp := _barrier(Vector3(long, 0.1, 0.6), Vector3(0.0, -0.11, edge + (0.27 if edge == ROAD.x else -0.27)))
		ramp.rotation.x = 0.22 if edge == ROAD.x else -0.22
	for slab: int in 34:
		box(Vector3(0.02, 0.002, ROAD.x - FRONT), Vector3(-HALF_LENGTH + slab * 1.4, 0.001, (FRONT + ROAD.x) / 2.0), PAVING.darkened(0.22), false)
	for dash: int in 13:
		box(Vector3(1.8, 0.01, 0.14), Vector3(-HALF_LENGTH + 1.0 + dash * 3.7, -0.115, (ROAD.x + ROAD.y) / 2.0), Color("d9dcdf"), false)
	# Between the buildings there are gates.
	box(Vector3(long, 2.4, 0.1), Vector3(0.0, 1.2, FRONT - 0.5), Color("4a525c"))
	# The street ends at building sites, and the far side is as far as it goes.
	for side: float in [-1.0, 1.0]:
		_barrier(Vector3(0.4, 4.0, 40.0), Vector3(side * HALF_LENGTH, 2.0, 3.0))
		for part: int in 8:
			box(Vector3(0.06, 2.0, 1.55), Vector3(side * (HALF_LENGTH + 0.3), 0.95, FRONT + 0.8 + part * 1.6), Color("5b7f93") if part % 2 == 0 else Color("6b90a4"), false)
	_barrier(Vector3(HALF_LENGTH * 2.0, 4.0, 0.4), Vector3(0.0, 2.0, FAR_SIDE))


## A building with its front on the pavement. [param id]: what its door is ("" = shut).
func _house(x: float, wide: float, tall: float, colour: Color, sign_text: String, id: StringName, label: String, door: float, sign_colour: Color = DARK) -> void:
	box(Vector3(wide, tall, 7.0), Vector3(x, tall / 2.0 - 0.1, FRONT - 3.5), colour)
	box(Vector3(wide + 0.2, 0.25, 7.2), Vector3(x, tall, FRONT - 3.5), colour.darkened(0.3), false)
	box(Vector3(wide, 0.45, 0.06), Vector3(x, 0.22, FRONT + 0.02), colour.darkened(0.35), false)
	# The door
	var open := id != &""
	box(Vector3(1.35, 2.45, 0.08), Vector3(door, 1.22, FRONT + 0.02), colour.darkened(0.5), false)
	box(Vector3(1.1, 2.25, 0.1), Vector3(door, 1.12, FRONT + 0.03), Color("7c5238") if id == &"home_living" else Color("38475a"), false, 0.0 if _day or not open else 0.35)
	box(Vector3(0.05, 0.3, 0.06), Vector3(door + 0.42, 1.05, FRONT + 0.1), Color("d5d8dc"), false)
	if open:
		spots.append({"id": id, "at": Vector3(door, 0.0, FRONT + 0.95), "look": Vector3(door, 1.4, FRONT), "label": label})
	# Windows: a shop front beside the door, ordinary ones above.
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(x * 10.0)
	if not sign_text.is_empty():
		for side: float in [-1.0, 1.0]:
			var pane := (wide - 1.9) / 2.0 - 0.5
			box(Vector3(pane, 1.9, 0.06), Vector3(x + side * (0.95 + pane / 2.0), 1.5, FRONT + 0.02), Color("9fc4d6") if _day else (Color("ffe2a6") if open else Color("1a2230")), false, 0.12 if _day else (0.9 if open else 0.0))
		box(Vector3(wide - 0.6, 0.72, 0.14), Vector3(x, 3.0, FRONT + 0.06), sign_colour.lerp(DARK, 0.15), false, 0.0 if _day or not open else 0.35)
		_text(sign_text, Vector3(x, 3.0, FRONT + 0.15), 0.0, 96, wide - 0.9, Color.WHITE if sign_colour.get_luminance() < 0.6 else DARK)
	var storey := 4.4 if not sign_text.is_empty() else 1.6
	while storey < tall - 0.9:
		var count := floori(wide / 1.7)
		for window: int in count:
			var at := Vector3(x - wide / 2.0 + (window + 0.5) * wide / count, storey, FRONT + 0.02)
			if absf(at.x - door) < 1.1 and storey < 2.6:
				continue
			_window(at, Vector2(0.95, 1.15), rng.randf() < 0.45)
		storey += 2.2


func _window(at: Vector3, size: Vector2, lit: bool) -> void:
	box(Vector3(size.x + 0.16, size.y + 0.16, 0.05), at, Color("e4e7eb"), false)
	box(Vector3(size.x, size.y, 0.07), at, Color("8fb6cc") if _day else (Color("ffd88a") if lit else Color("131b2a")), false, 0.0 if _day or not lit else 1.0)


func _bus_stop() -> void:
	var at := Vector3(-21.6, 0.0, -1.2)
	_cylinder(0.04, 0.04, 2.6, at + Vector3.UP * 1.3, Color("2f353d"))
	box(Vector3(0.06, 0.6, 0.6), at + Vector3(0.0, 2.4, 0.0), Color("2f7fd0"), false)
	_text("BUS", at + Vector3(0.05, 2.4, 0.0), 90.0, 56, 0.6)
	spots.append({"id": &"exit", "at": at + Vector3(1.1, 0.0, 0.0), "look": at + Vector3.UP * 1.4, "label": "Go somewhere"})


func _kiosk() -> void:
	var at := Vector3(12.45, 0.0, -1.95)
	box(Vector3(1.7, 1.0, 0.9), at + Vector3(0.0, 0.5, 0.0), Color("3f7f6b"))
	box(Vector3(1.7, 1.25, 0.08), at + Vector3(0.0, 1.6, -0.4), Color("35695a"))
	box(Vector3(2.0, 0.09, 1.35), at + Vector3(0.0, 2.25, 0.1), Color("d9593f"), false)
	for stack: int in 5:
		box(Vector3(0.24, 0.05 + 0.02 * (stack % 3), 0.32), at + Vector3(-0.62 + stack * 0.31, 1.03, 0.15), Color("f1ede2") if stack % 2 == 0 else Color("cfd6de"), false)
	_text("NEWS", at + Vector3(0.0, 1.75, -0.34), 0.0, 80, 1.5)
	spots.append({"id": &"kiosk", "at": at + Vector3(0.0, 0.0, 1.15), "look": at + Vector3(0.0, 1.2, 0.0), "label": "Read the news"})


## Houses, trees and parked cars on the other side.
func _across() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var x := -HALF_LENGTH - 1.0
	while x < HALF_LENGTH + 1.0:
		var wide := rng.randf_range(5.0, 7.5)
		var tall := rng.randf_range(5.5, 9.5)
		var colour: Color = [Color("b98d6b"), Color("8d9aa5"), Color("c7b79a"), Color("9a6a5a")][rng.randi() % 4]
		box(Vector3(wide - 0.15, tall, 5.0), Vector3(x + wide / 2.0, tall / 2.0, FAR_SIDE + 3.2), colour, false)
		var storey := 1.6
		while storey < tall - 0.8:
			for window: int in 3:
				_window(Vector3(x + wide * (window + 0.5) / 3.0, storey, FAR_SIDE + 0.68), Vector2(0.95, 1.15), rng.randf() < 0.4)
			storey += 2.2
		x += wide
	for tree: int in 6:
		var at := Vector3(-18.0 + tree * 7.4, 0.0, 7.25)
		_cylinder(0.09, 0.13, 2.2, at + Vector3(0.0, 1.1, 0.0), Color("6b4e37"))
		_barrier(Vector3(0.24, 2.2, 0.24), at + Vector3.UP * 1.1)
		for tuft: int in 4:
			var ball := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = rng.randf_range(0.65, 0.95)
			sphere.height = sphere.radius * 1.8
			sphere.radial_segments = 14
			sphere.rings = 8
			ball.mesh = sphere
			ball.material_override = _material(Color("4f8a4d").lightened(rng.randf_range(-0.1, 0.14)), 0.95)
			ball.position = at + Vector3(rng.randf_range(-0.5, 0.5), 2.6 + rng.randf_range(-0.2, 0.7), rng.randf_range(-0.4, 0.4))
			add_child(ball)
	for car: Array in [[-7.5, Color("b8433c")], [5.0, Color("3c5f9c")], [15.5, Color("d9dce0")]]:
		_car(Vector3(float(car[0]), -0.1, 5.5), car[1] as Color)


func _car(at: Vector3, colour: Color) -> void:
	box(Vector3(4.1, 0.6, 1.7), at + Vector3(0.0, 0.62, 0.0), colour)
	box(Vector3(2.2, 0.55, 1.5), at + Vector3(-0.15, 1.18, 0.0), Color("22303e"), false)
	box(Vector3(2.0, 0.06, 1.45), at + Vector3(-0.15, 1.47, 0.0), colour, false)
	for wheel: Vector2 in [Vector2(-1.3, 0.8), Vector2(1.3, 0.8), Vector2(-1.3, -0.8), Vector2(1.3, -0.8)]:
		box(Vector3(0.62, 0.62, 0.2), at + Vector3(wheel.x, 0.32, wheel.y), DARK, false)
	for lamp: float in [-0.6, 0.6]:
		box(Vector3(0.05, 0.14, 0.3), at + Vector3(2.05, 0.68, lamp), Color("fff3cf"), false)


func _lamps() -> void:
	for lamp: int in 5:
		var at := Vector3(-18.0 + lamp * 9.0, 0.0, 0.25)
		_cylinder(0.05, 0.08, 4.2, at + Vector3(0.0, 2.1, 0.0), Color("2f353d"))
		box(Vector3(0.12, 0.08, 0.9), at + Vector3(0.0, 4.2, -0.4), Color("2f353d"), false)
		box(Vector3(0.2, 0.05, 0.4), at + Vector3(0.0, 4.14, -0.7), Color("fff0cc"), false, 0.0 if _day else 2.5)
		_barrier(Vector3(0.2, 3.0, 0.2), at + Vector3(0.0, 1.5, 0.0))
		if not _day:
			var light := OmniLight3D.new()
			light.position = at + Vector3(0.0, 3.9, -0.8)
			light.omni_range = 8.0
			light.light_color = Color("ffd9a0")
			light.light_energy = 2.2
			add_child(light)


func _light() -> void:
	var sun := DirectionalLight3D.new()
	var share := inverse_lerp(float(DAWN), float(DUSK), float(int(_facts["minute"]))) if _day else 0.4
	sun.rotation_degrees = Vector3(-18.0 - 38.0 * sin(PI * share) if _day else -50.0, lerpf(60.0, -60.0, share), 0.0)
	sun.light_color = Color("fff2dd").lerp(Color("ffb27a"), pow(absf(share - 0.5) * 2.0, 3.0)) if _day else Color("7f98d8")
	sun.light_energy = 1.25 if _day else 0.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 50.0
	add_child(sun)
