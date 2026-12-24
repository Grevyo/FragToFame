class_name HomeRoom
extends Node3D
## The human's room, built from plain facts about their career (HomeLife): furniture, light by the time of day, cups on the shelf,
## the club's colours on the wall. North (-Z) has the desk and the window, west the bed, south the wardrobe, east the shelf and the door.

const HALF: Vector2 = Vector2(3.2, 2.7)
const HEIGHT: float = 2.75
const WALLS: Array[Color] = [Color("8d97a5"), Color("6f8396"), Color("39485c")]
const FLOORS: Array[String] = ["planks", "wood_dark", "wood_dark"]
const WOOD: Array[Color] = [Color("a47e56"), Color("7a5638"), Color("33363d")]
const DARK: Color = Color("1b1f27")
const CLOTH: Color = Color("3b5878")
const GOLD: Color = Color("e6b452")
const DAWN: int = 6 * 60
const DUSK: int = 20 * 60

## Things that can be used: {id, at (where to stand), look (what to look at), label}.
var spots: Array[Dictionary] = []
var screen: MeshInstance3D
var _facts: Dictionary = {}
var _wood: Color


## Whether it is light outside. Pure.
static func is_day(minute: int) -> bool:
	return minute >= DAWN and minute < DUSK


func build(facts: Dictionary) -> void:
	_facts = facts
	var comfort := int(facts["comfort"])
	_wood = WOOD[comfort]
	_shell(comfort)
	_desk(comfort)
	_window()
	_bed()
	_wardrobe()
	_shelf()
	_wall_signs()
	_lights()


func spot(id: StringName) -> Dictionary:
	for found: Dictionary in spots:
		if found["id"] == id:
			return found
	return {}


func _shell(comfort: int) -> void:
	var wall := WALLS[comfort]
	var ground := box(Vector3(HALF.x * 2.0, 0.2, HALF.y * 2.0), Vector3(0.0, -0.1, 0.0), Color.WHITE)
	(ground.get_child(0) as MeshInstance3D).material_override = MapMaterials.material(FLOORS[comfort])
	box(Vector3(HALF.x * 2.0, 0.2, HALF.y * 2.0), Vector3(0.0, HEIGHT + 0.1, 0.0), Color("c9ced6"))
	for side: float in [-1.0, 1.0]:
		box(Vector3(HALF.x * 2.0 + 0.4, HEIGHT, 0.2), Vector3(0.0, HEIGHT / 2.0, side * (HALF.y + 0.1)), wall)
		box(Vector3(0.2, HEIGHT, HALF.y * 2.0), Vector3(side * (HALF.x + 0.1), HEIGHT / 2.0, 0.0), wall)
		box(Vector3(HALF.x * 2.0, 0.09, 0.03), Vector3(0.0, 0.045, side * (HALF.y - 0.015)), _wood, false)
		box(Vector3(0.03, 0.09, HALF.y * 2.0), Vector3(side * (HALF.x - 0.015), 0.045, 0.0), _wood, false)
	box(Vector3(2.5, 0.015, 1.9), Vector3(0.1, 0.008, 0.25), (_facts["colour"] as Color).lerp(DARK, 0.45), false)
	box(Vector3(2.3, 0.016, 1.7), Vector3(0.1, 0.009, 0.25), Color("4a5160"), false)
	# The door, which leads nowhere yet.
	box(Vector3(0.05, 2.1, 0.95), Vector3(HALF.x - 0.02, 1.05, 1.75), _wood.lightened(0.1), false)
	for edge: float in [-0.52, 0.52]:
		box(Vector3(0.07, 2.18, 0.08), Vector3(HALF.x - 0.02, 1.09, 1.75 + edge), _wood.darkened(0.2), false)
	box(Vector3(0.09, 0.03, 0.14), Vector3(HALF.x - 0.07, 1.02, 1.4), Color("b8bcc4"), false)


func _desk(comfort: int) -> void:
	var x := -0.9
	var z := -HALF.y + 0.42
	box(Vector3(2.0, 0.05, 0.8), Vector3(x, 0.74, z), _wood)
	for side: float in [-0.95, 0.95]:
		box(Vector3(0.06, 0.72, 0.72), Vector3(x + side, 0.36, z), _wood.darkened(0.25))
	box(Vector3(0.75, 0.008, 0.34), Vector3(x + 0.08, 0.769, z + 0.18), DARK, false)
	box(Vector3(0.42, 0.02, 0.14), Vector3(x - 0.05, 0.783, z + 0.18), Color("343b48"), false)
	box(Vector3(0.065, 0.03, 0.11), Vector3(x + 0.32, 0.788, z + 0.18), Color("dfe4ea"), false)
	screen = _monitor(Vector3(x, 1.09, z - 0.18), 0.0, true)
	if comfort >= 1:
		_monitor(Vector3(x + 0.68, 1.09, z - 0.08), -24.0, false)
	if comfort == 2:
		_monitor(Vector3(x - 0.68, 1.09, z - 0.08), 24.0, false)
	# The computer itself, with a light strip in the club's colour.
	box(Vector3(0.22, 0.46, 0.45), Vector3(x + 0.72, 0.23, z), DARK)
	box(Vector3(0.02, 0.4, 0.02), Vector3(x + 0.64, 0.24, z + 0.23), _facts["colour"] as Color, false, 2.0)
	# Chair, pushed aside so that there is room to stand.
	var seat := Vector3(x + 0.75, 0.0, z + 1.0)
	box(Vector3(0.5, 0.09, 0.5), seat + Vector3(0.0, 0.48, 0.0), DARK)
	box(Vector3(0.48, 0.72, 0.09), seat + Vector3(0.0, 0.9, 0.24), DARK)
	box(Vector3(0.1, 0.72, 0.1), seat + Vector3(0.0, 0.9, 0.19), _facts["colour"] as Color, false)
	box(Vector3(0.07, 0.42, 0.07), seat + Vector3(0.0, 0.24, 0.0), Color("8b919b"), false)
	for turn: int in 5:
		var arm := box(Vector3(0.06, 0.05, 0.3), seat + Vector3(sin(TAU * turn / 5.0), 0.0, cos(TAU * turn / 5.0)) * 0.15 + Vector3(0.0, 0.05, 0.0), Color("8b919b"), false)
		arm.rotation.y = TAU * turn / 5.0
	spots.append({"id": &"computer", "at": Vector3(x, 0.0, z + 0.95), "look": Vector3(x, 1.09, z - 0.18), "label": "Use the computer"})


## A monitor; returns the picture on it.
func _monitor(at: Vector3, turned: float, main: bool) -> MeshInstance3D:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.y = turned
	add_child(holder)
	var frame := box(Vector3(0.66, 0.39, 0.035), Vector3.ZERO, DARK, false)
	frame.reparent(holder, false)
	var foot := box(Vector3(0.05, 0.28, 0.04), Vector3(0.0, -0.2, -0.04), DARK, false)
	foot.reparent(holder, false)
	var base := box(Vector3(0.24, 0.015, 0.18), Vector3(0.0, -0.315, -0.02), DARK, false)
	base.reparent(holder, false)
	var picture := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.624, 0.351)
	picture.mesh = quad
	picture.position.z = 0.019
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.WHITE if main else (_facts["colour"] as Color).lerp(DARK, 0.7)
	picture.material_override = material
	holder.add_child(picture)
	return picture


func _window() -> void:
	var at := Vector3(1.75, 1.55, -HALF.y + 0.01)
	var day := is_day(int(_facts["minute"]))
	var sky := GradientTexture2D.new()
	sky.gradient = Gradient.new()
	sky.gradient.colors = PackedColorArray([Color("5e9ad8"), Color("dcebf5")] if day else [Color("070c1b"), Color("27395c")])
	sky.fill_from = Vector2.ZERO
	sky.fill_to = Vector2(0.0, 1.0)
	var view := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.2)
	view.mesh = quad
	view.position = at
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = sky
	view.material_override = material
	add_child(view)
	# Roofs across the street, with lit windows at night.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for house: int in 6:
		var tall := rng.randf_range(0.18, 0.55)
		var left := -0.625 + house * 0.25
		box(Vector3(0.245, tall, 0.004), at + Vector3(left, -0.6 + tall / 2.0, 0.004), Color("8795a5") if day else Color("10192b"), false, 0.35 if day else 0.0)
		for lit: int in 3:
			if not day and rng.randf() < 0.7:
				box(Vector3(0.03, 0.035, 0.004), at + Vector3(left + rng.randf_range(-0.08, 0.08), -0.6 + rng.randf_range(0.05, tall - 0.04), 0.007), Color("ffd88a"), false, 1.5)
	for edge: float in [-1.0, 1.0]:
		box(Vector3(0.07, 1.34, 0.07), at + Vector3(edge * 0.78, 0.0, 0.03), Color("e4e7eb"), false)
		box(Vector3(1.63, 0.07, 0.07), at + Vector3(0.0, edge * 0.63, 0.03), Color("e4e7eb"), false)
		box(Vector3(0.3, 1.75, 0.06), at + Vector3(edge * 0.98, -0.02, 0.07), CLOTH, false)
	box(Vector3(0.04, 1.2, 0.04), at + Vector3(0.0, 0.0, 0.02), Color("e4e7eb"), false)
	box(Vector3(2.4, 0.04, 0.04), at + Vector3(0.0, 0.88, 0.08), _wood.darkened(0.3), false)


func _bed() -> void:
	var at := Vector3(-HALF.x + 0.62, 0.0, 1.45)
	box(Vector3(1.15, 0.3, 2.15), at + Vector3(0.0, 0.17, 0.0), _wood)
	box(Vector3(1.05, 0.2, 2.02), at + Vector3(0.0, 0.42, 0.0), Color("e6e9ee"))
	box(Vector3(1.1, 0.1, 1.45), at + Vector3(0.0, 0.5, -0.26), CLOTH, false)
	box(Vector3(1.11, 0.03, 0.22), at + Vector3(0.0, 0.555, 0.38), CLOTH.lightened(0.25), false)
	box(Vector3(0.68, 0.13, 0.36), at + Vector3(0.0, 0.57, 0.76), Color("f5f6f8"), false)
	box(Vector3(1.2, 0.85, 0.07), at + Vector3(0.0, 0.43, 1.12), _wood.darkened(0.15))
	spots.append({"id": &"bed", "at": at + Vector3(0.95, 0.0, -0.1), "look": at + Vector3(0.0, 0.5, 0.0), "label": "Rest: let time pass"})


func _wardrobe() -> void:
	var at := Vector3(0.55, 0.0, HALF.y - 0.31)
	box(Vector3(1.6, 2.15, 0.6), at + Vector3(0.0, 1.075, 0.0), _wood)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.77, 2.03, 0.02), at + Vector3(side * 0.395, 1.08, -0.31), _wood.lightened(0.08), false)
		box(Vector3(0.02, 0.24, 0.03), at + Vector3(side * 0.05, 1.05, -0.33), Color("c9ced6"), false)
	if not bool(_facts["manager"]):
		spots.append({"id": &"wardrobe", "at": at + Vector3(0.0, 0.0, -0.95), "look": at + Vector3(0.0, 1.2, -0.3), "label": "Choose what to wear"})


func _shelf() -> void:
	var at := Vector3(HALF.x - 0.17, 0.0, -0.55)
	for level: int in 3:
		box(Vector3(0.34, 0.035, 1.9), at + Vector3(0.0, 0.75 + level * 0.45, 0.0), _wood)
	for side: float in [-0.95, 0.95]:
		box(Vector3(0.34, 1.95, 0.04), at + Vector3(0.0, 0.975, side), _wood.darkened(0.15))
	box(Vector3(0.32, 0.6, 1.86), at + Vector3(0.0, 0.3, 0.0), _wood.darkened(0.08))
	var cups := int(_facts["cups"])
	for index: int in cups:
		_cup(at + Vector3(-0.02, 1.67 - floorf(index / 3.0) * 0.45, -0.6 + (index % 3) * 0.6))
	for index: int in mini(int(_facts["medals"]), 6):
		var hook := Vector3(HALF.x - 0.36, 0.55, -1.3 + index * 0.3)
		box(Vector3(0.01, 0.2, 0.035), hook, Color("c8444c"), false)
		box(Vector3(0.015, 0.08, 0.08), hook + Vector3(-0.003, -0.13, 0.0), GOLD, false)
	# Somebody who has won nothing yet has books and a plant there.
	if cups <= 6:
		for book: int in 9:
			var tall := 0.2 + 0.05 * ((book * 7) % 4)
			box(Vector3(0.18, tall, 0.045), at + Vector3(0.02, 0.77 + tall / 2.0, 0.35 + book * 0.052), [Color("b0563f"), Color("3f7f8c"), Color("d3b465"), Color("5b5f86")][book % 4], false)
	if cups <= 3:
		box(Vector3(0.14, 0.13, 0.14), at + Vector3(0.0, 1.28, -0.7), Color("d9dde2"), false)
		for leaf: int in 7:
			var blade := box(Vector3(0.025, 0.2, 0.05), at + Vector3(0.0, 1.42, -0.7), Color("4f8f57"), false)
			blade.rotation = Vector3(0.45 * sin(leaf * 2.4), leaf * 0.9, 0.45 * cos(leaf * 2.4))
	spots.append({"id": &"shelf", "at": at + Vector3(-0.95, 0.0, 0.0), "look": at + Vector3(0.0, 1.3, 0.0), "label": "Look back on your career"})


func _cup(at: Vector3) -> void:
	box(Vector3(0.12, 0.05, 0.12), at + Vector3(0.0, 0.025, 0.0), DARK, false)
	for part: Array in [[0.012, 0.02, 0.1, 0.1], [0.085, 0.035, 0.13, 0.21]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = float(part[0])
		mesh.bottom_radius = float(part[1])
		mesh.height = float(part[2])
		mesh.radial_segments = 16
		var shown := MeshInstance3D.new()
		shown.mesh = mesh
		shown.material_override = _material(GOLD, 0.15)
		shown.position = at + Vector3(0.0, float(part[3]), 0.0)
		add_child(shown)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.015, 0.09, 0.02), at + Vector3(0.0, 0.22, side * 0.1), GOLD, false)


func _wall_signs() -> void:
	# The club's colours, or a scarf nobody has a name for yet.
	var colour := _facts["colour"] as Color
	var at := Vector3(-HALF.x + 0.02, 1.65, -0.75)
	box(Vector3(0.02, 0.95, 1.5), at, colour.lerp(DARK, 0.25), false)
	box(Vector3(0.022, 0.12, 1.5), at + Vector3(0.0, -0.34, 0.0), colour.lightened(0.45), false)
	_text(str(_facts["club"]) if not str(_facts["club"]).is_empty() else "FRAG TO FAME", at + Vector3(0.02, 0.08, 0.0), 90.0, 34, 1.35)
	# A calendar with today on it.
	var date := _facts["date"] as Vector2i
	var page := Vector3(-2.55, 1.6, -HALF.y + 0.02)
	box(Vector3(0.42, 0.5, 0.02), page, Color("f2f3f5"), false)
	box(Vector3(0.42, 0.12, 0.022), page + Vector3(0.0, 0.19, 0.0), Color("c8444c"), false)
	_text(str(date.y), page + Vector3(0.0, -0.06, 0.02), 0.0, 72, 0.4, DARK)
	spots.append({"id": &"calendar", "at": Vector3(-2.55, 0.0, -HALF.y + 0.95), "look": page, "label": "Look at the calendar"})


func _text(text: String, at: Vector3, turned: float, size: int, width: float, colour: Color = Color.WHITE) -> void:
	var sign_ := Label3D.new()
	sign_.text = text
	sign_.font_size = size
	sign_.pixel_size = 0.0042
	sign_.width = width / sign_.pixel_size
	sign_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign_.modulate = colour
	sign_.outline_size = 0
	sign_.position = at
	sign_.rotation_degrees.y = turned
	add_child(sign_)


func _lights() -> void:
	var day := is_day(int(_facts["minute"]))
	var from_outside := SpotLight3D.new()
	from_outside.position = Vector3(1.75, 2.1, -HALF.y + 0.12)
	from_outside.rotation_degrees = Vector3(-32.0, 165.0, 0.0)
	from_outside.spot_range = 8.0
	from_outside.spot_angle = 62.0
	from_outside.light_color = Color("fff1d8") if day else Color("6f8fd0")
	from_outside.light_energy = 5.0 if day else 0.7
	from_outside.shadow_enabled = true
	add_child(from_outside)
	box(Vector3(0.42, 0.05, 0.42), Vector3(0.1, HEIGHT - 0.03, 0.2), Color("fff3dc"), false, 1.2)
	var ceiling := OmniLight3D.new()
	ceiling.position = Vector3(0.1, HEIGHT - 0.35, 0.2)
	ceiling.omni_range = 7.0
	ceiling.light_color = Color("ffe6c2")
	ceiling.light_energy = 1.0 if day else 1.7
	ceiling.shadow_enabled = true
	add_child(ceiling)
	var glow := OmniLight3D.new()
	glow.position = Vector3(-0.9, 1.15, -HALF.y + 0.75)
	glow.omni_range = 2.2
	glow.light_color = Color("8fd6ff")
	glow.light_energy = 0.35 if day else 0.9
	add_child(glow)


## A plain box; [param solid] ones stop people, [param glow] lights itself.
func box(size: Vector3, at: Vector3, colour: Color, solid: bool = true, glow: float = 0.0) -> Node3D:
	var node: Node3D = StaticBody3D.new() if solid else Node3D.new()
	node.position = at
	var mesh := BoxMesh.new()
	mesh.size = size
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.material_override = _material(colour, 0.85, glow)
	node.add_child(shown)
	if solid:
		(node as StaticBody3D).collision_layer = Hitscan.LAYER_WORLD
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		node.add_child(collision)
	add_child(node)
	return node


func _material(colour: Color, roughness: float, glow: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = 0.7 if roughness < 0.3 else 0.0
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = glow
	return material
