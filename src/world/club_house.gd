class_name ClubHouse
extends WorldPlace
## Where the human's club works ([AroundTown.club_house]): five practice computers, the tactics board, the plan of the day, the club's
## cups, somewhere to sit and the manager's desk. North (-Z) the computers, south the door and the cups, west the board, east the desk.

const HALF: Vector2 = Vector2(6.5, 4.5)
const HEIGHT: float = 3.2
const SHOWN_CUPS: int = 12

var _colour: Color
var _wood: Color


func _build() -> void:
	_colour = _facts["colour"] as Color
	# A small club makes do; better facilities look it.
	var level := int(_facts["level"])
	_wood = Color("a47e56") if level < 7 else (Color("6d5544") if level < 13 else Color("343a45"))
	start = {"at": Vector3(0.0, 0.0, HALF.y - 1.0), "look": Vector3(0.0, 1.3, -HALF.y)}
	_shell(level)
	_computers(level)
	_boards()
	_cabinet()
	_desk()
	_sofa()
	_lights()


func _shell(level: int) -> void:
	_surface(box(Vector3(HALF.x * 2.0, 0.2, HALF.y * 2.0), Vector3(0.0, -0.1, 0.0), Color.WHITE), "planks" if level < 7 else "wood_dark")
	box(Vector3(HALF.x * 2.0, 0.2, HALF.y * 2.0), Vector3(0.0, HEIGHT + 0.1, 0.0), Color("c4c9d1"))
	var wall := Color("a9b0ba") if level < 7 else Color("5d6c7e")
	for side: float in [-1.0, 1.0]:
		box(Vector3(HALF.x * 2.0 + 0.4, HEIGHT, 0.2), Vector3(0.0, HEIGHT / 2.0, side * (HALF.y + 0.1)), wall)
		box(Vector3(0.2, HEIGHT, HALF.y * 2.0), Vector3(side * (HALF.x + 0.1), HEIGHT / 2.0, 0.0), wall)
		box(Vector3(0.02, 0.22, HALF.y * 2.0), Vector3(side * (HALF.x - 0.01), 2.55, 0.0), _colour, false)
	box(Vector3(HALF.x * 2.0, 0.22, 0.02), Vector3(0.0, 2.55, -HALF.y + 0.01), _colour, false)
	box(Vector3(6.4, 0.62, 0.04), Vector3(0.0, 2.05, -HALF.y + 0.03), _colour.lerp(DARK, 0.35), false)
	_text(str(_facts["club"]).to_upper(), Vector3(0.0, 2.05, -HALF.y + 0.07), 0.0, 104, 6.2, Color.WHITE if _colour.lerp(DARK, 0.35).get_luminance() < 0.5 else DARK)
	for leaf: float in [-0.5, 0.5]:
		box(Vector3(0.97, 2.25, 0.05), Vector3(leaf, 1.12, HALF.y - 0.02), Color("38475a"), false)
		box(Vector3(0.04, 0.5, 0.05), Vector3(leaf * 0.2, 1.1, HALF.y - 0.07), Color("d5d8dc"), false)
	spots.append({"id": &"exit", "at": Vector3(0.0, 0.0, HALF.y - 1.0), "look": Vector3(0.0, 1.3, HALF.y), "label": "Go somewhere"})
	for door: Array in [[-1.0, 3.3, &"club_lounge", "Lounge"], [1.0, -2.7, &"club_office", "Office"]]:
		var side := float(door[0])
		var z := float(door[1])
		box(Vector3(0.05, 2.25, 1.05), Vector3(side * (HALF.x - 0.02), 1.12, z), Color("38475a"), false)
		_text(str(door[3]).to_upper(), Vector3(side * (HALF.x - 0.06), 1.75, z), -90.0 * side, 44, 1.0)
		spots.append({"id": door[2], "at": Vector3(side * (HALF.x - 0.95), 0.0, z), "look": Vector3(side * HALF.x, 1.3, z), "label": "Go into: " + str(door[3])})


func _computers(level: int) -> void:
	var z := -HALF.y + 0.45
	var on := not str(_facts["practice"]).is_empty()
	for place: int in 5:
		var x := -3.6 + place * 1.8
		box(Vector3(1.6, 0.05, 0.8), Vector3(x, 0.74, z), _wood)
		for side: float in [-0.76, 0.76]:
			box(Vector3(0.05, 0.72, 0.72), Vector3(x + side, 0.36, z), _wood.darkened(0.3))
		_monitor(Vector3(x, 1.09, z - 0.15), 0.0, (_colour.lerp(Color("8fd6ff"), 0.5) if on else DARK.lightened(0.05)))
		box(Vector3(0.62, 0.008, 0.32), Vector3(x + 0.05, 0.769, z + 0.2), DARK, false)
		box(Vector3(0.4, 0.02, 0.13), Vector3(x - 0.04, 0.783, z + 0.2), Color("343b48"), false)
		box(Vector3(0.2, 0.42, 0.42), Vector3(x + 0.6, 0.21, z), DARK, false)
		if level >= 7:
			box(Vector3(0.02, 0.36, 0.02), Vector3(x + 0.51, 0.22, z + 0.22), _colour, false, 2.0)
		_chair(Vector3(x + 0.62, 0.0, z + 0.95), 0.0, _colour)
	# The human's own place is the last one.
	for place: int in 4:
		stands.append({"at": Vector3(-3.6 + place * 1.8 - 0.1, 0.0, z + 0.92), "look": Vector3(-3.6 + place * 1.8, 1.1, z), "kind": "player"})
	var mine := 3.6
	if bool(_facts["manager"]):
		stands.append({"at": Vector3(mine - 0.1, 0.0, z + 0.92), "look": Vector3(mine, 1.1, z), "kind": "player"})
	else:
		spots.append({"id": &"practice", "at": Vector3(mine - 0.1, 0.0, z + 0.95), "look": Vector3(mine, 1.1, z - 0.15), "label": "Train at your place"})


func _boards() -> void:
	# The tactics board: a map with routes, as every team has one.
	var at := Vector3(-HALF.x + 0.04, 1.55, -1.3)
	box(Vector3(0.05, 1.3, 2.1), at, Color("e9ecef"), false)
	for wall: Array in [[0.5, -0.4, 0.05, 0.7], [0.1, 0.35, 0.6, 0.05], [-0.25, -0.1, 0.05, 0.6], [-0.4, 0.6, 0.4, 0.05]]:
		box(Vector3(0.01, float(wall[2]), float(wall[3])), at + Vector3(0.03, float(wall[0]) * 0.8, float(wall[1])), Color("4b5563"), false)
	for route: Array in [[-0.45, -0.7, _colour], [-0.1, -0.45, _colour], [0.2, 0.0, _colour], [0.35, 0.65, Color("d9593f")], [0.05, 0.8, Color("d9593f")]]:
		box(Vector3(0.012, 0.09, 0.09), at + Vector3(0.032, float(route[0]), float(route[1])), route[2] as Color, false)
	spots.append({"id": &"tactics", "at": Vector3(-HALF.x + 1.05, 0.0, -1.3), "look": at, "label": "Look at the team"})
	stands.append({"at": Vector3(-HALF.x + 1.0, 0.0, 0.1), "look": at + Vector3(0.0, 0.0, 1.0), "kind": "manager"})
	# Today's plan.
	var plan := Vector3(-HALF.x + 0.04, 1.6, 1.75)
	box(Vector3(0.05, 1.1, 1.35), plan, Color("26303c"), false)
	var lines := PackedStringArray(_facts["plan"] as Array)
	_text("TODAY\n" + ("\n".join(lines) if not lines.is_empty() else "Nothing planned"), plan + Vector3(0.035, 0.0, 0.0), 90.0, 30, 1.25)
	spots.append({"id": &"plan", "at": Vector3(-HALF.x + 1.0, 0.0, 1.75), "look": plan, "label": "Read the week's plan"})


func _cabinet() -> void:
	var at := Vector3(-3.6, 0.0, HALF.y - 0.22)
	box(Vector3(2.4, 0.5, 0.42), at + Vector3(0.0, 0.25, 0.0), _wood)
	box(Vector3(2.4, 1.6, 0.03), at + Vector3(0.0, 1.3, 0.18), _wood.darkened(0.4), false)
	for side: float in [-1.18, 1.18]:
		box(Vector3(0.05, 1.6, 0.42), at + Vector3(side, 1.3, 0.0), _wood)
	for shelf: int in 3:
		box(Vector3(2.32, 0.03, 0.38), at + Vector3(0.0, 0.52 + shelf * 0.5, 0.0), _wood.lightened(0.1), false)
	box(Vector3(2.4, 0.05, 0.42), at + Vector3(0.0, 2.1, 0.0), _wood)
	for index: int in mini(int(_facts["cups"]), SHOWN_CUPS):
		_cup(at + Vector3(-0.84 + (index % 4) * 0.56, 1.54 - floorf(index / 4.0) * 0.5, 0.0), Vector3.RIGHT)
	spots.append({"id": &"cups", "at": at + Vector3(0.0, 0.0, -1.0), "look": at + Vector3(0.0, 1.2, 0.0), "label": "%s in the cabinet" % (["No cup yet", "One cup"][int(_facts["cups"])] if int(_facts["cups"]) < 2 else "%d cups" % int(_facts["cups"]))})


func _desk() -> void:
	var at := Vector3(HALF.x - 1.35, 0.0, 0.2)
	box(Vector3(0.8, 0.05, 1.8), at + Vector3(0.0, 0.75, 0.0), _wood.darkened(0.15))
	for side: float in [-0.84, 0.84]:
		box(Vector3(0.74, 0.73, 0.05), at + Vector3(0.0, 0.365, side), _wood.darkened(0.3))
	_monitor(at + Vector3(0.1, 1.09, -0.4), 90.0, _colour.lerp(DARK, 0.6))
	box(Vector3(0.22, 0.03, 0.3), at + Vector3(-0.12, 0.79, 0.4), Color("f1f2f4"), false)
	_chair(at + Vector3(0.85, 0.0, 0.0), 90.0, _colour)


func _sofa() -> void:
	var at := Vector3(3.5, 0.0, HALF.y - 0.55)
	box(Vector3(2.3, 0.42, 0.85), at + Vector3(0.0, 0.21, 0.0), _colour.lerp(DARK, 0.55))
	box(Vector3(2.3, 0.5, 0.22), at + Vector3(0.0, 0.62, 0.32), _colour.lerp(DARK, 0.45))
	for side: float in [-1.15, 1.15]:
		box(Vector3(0.2, 0.62, 0.85), at + Vector3(side, 0.31, 0.0), _colour.lerp(DARK, 0.45))
	box(Vector3(1.1, 0.05, 0.6), at + Vector3(0.0, 0.4, -1.25), _wood)
	for corner: Vector2 in [Vector2(-0.48, -0.24), Vector2(0.48, -0.24), Vector2(-0.48, 0.24), Vector2(0.48, 0.24)]:
		box(Vector3(0.05, 0.38, 0.05), at + Vector3(corner.x, 0.19, -1.25 + corner.y), _wood.darkened(0.2), false)
	# Where people stand about when nothing is on, and staff at any time.
	for place: Array in [[Vector3(1.75, 0.0, 2.7), Vector3(3.5, 1.4, 2.2), "staff"], [Vector3(5.3, 0.0, 2.4), Vector3(3.5, 1.4, 2.6), "staff"], [Vector3(-1.6, 0.0, 0.6), Vector3(0.0, 1.4, 0.2), "staff"],
			[Vector3(0.2, 0.0, 0.3), Vector3(-1.6, 1.4, 0.6), "rest"], [Vector3(3.2, 0.0, 1.6), Vector3(1.7, 1.4, 2.7), "rest"], [Vector3(-1.0, 0.0, 1.9), Vector3(0.2, 1.4, 0.3), "rest"],
			[Vector3(1.9, 0.0, -0.9), Vector3(0.2, 1.4, 0.3), "rest"], [Vector3(-3.6, 0.0, 1.0), Vector3(-1.6, 1.4, 0.6), "rest"], [Vector3(4.1, 0.0, -1.4), Vector3(1.9, 1.4, -0.9), "rest"], [Vector3(-2.7, 0.0, -0.8), Vector3(-6.4, 1.4, -1.3), "rest"]]:
		stands.append({"at": place[0], "look": place[1], "kind": place[2]})


func _lights() -> void:
	for lamp: Vector2 in [Vector2(-3.4, -1.6), Vector2(3.4, -1.6), Vector2(0.0, 1.9)]:
		box(Vector3(1.6, 0.05, 0.35), Vector3(lamp.x, HEIGHT - 0.03, lamp.y), Color("fff6e6"), false, 1.2)
		var light := OmniLight3D.new()
		light.position = Vector3(lamp.x, HEIGHT - 0.4, lamp.y)
		light.omni_range = 7.5
		light.light_color = Color("fff0dc")
		light.light_energy = 1.1
		light.shadow_enabled = lamp.y > 0.0
		add_child(light)
