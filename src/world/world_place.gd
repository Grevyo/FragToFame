class_name WorldPlace
extends Node3D
## A place in the world outside matches, built from plain facts about the career. It has things to use ([member spots]) and places for
## people ([member stands]); [code]WorldScene[/code] puts somebody in it. This is what the places have in common.

const DARK: Color = Color("1b1f27")
const GOLD: Color = Color("e6b452")
const DAWN: int = 6 * 60
const DUSK: int = 20 * 60

## Things that can be used: {id, at (where to stand), look (what to look at), label}.
var spots: Array[Dictionary] = []
## Where people can be: {at, look, kind ("" anybody)}.
var stands: Array[Dictionary] = []
## Where somebody appears who comes from nowhere in particular: {at, look}.
var start: Dictionary = {"at": Vector3.ZERO, "look": Vector3.FORWARD}
var _facts: Dictionary = {}


## Whether it is light outside. Pure.
static func is_day(minute: int) -> bool:
	return minute >= DAWN and minute < DUSK


func build(facts: Dictionary) -> void:
	_facts = facts
	_build()


func _build() -> void:
	pass


## The light that is everywhere here: {colour, energy, sky (null indoors)}.
func air() -> Dictionary:
	var day := is_day(int(_facts["minute"]))
	return {"colour": Color("cfdae8") if day else Color("8c9cc4"), "energy": 0.55 if day else 0.3, "sky": null}


func spot(id: StringName) -> Dictionary:
	for found: Dictionary in spots:
		if found["id"] == id:
			return found
	return {}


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
		_make_solid(node as StaticBody3D, size)
	add_child(node)
	return node


## Something that stops people and is not seen.
func _barrier(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	_make_solid(body, size)
	add_child(body)
	return body


func _make_solid(body: StaticBody3D, size: Vector3) -> void:
	body.collision_layer = Hitscan.LAYER_WORLD
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


func _surface(node: Node3D, id: String) -> void:
	(node.get_child(0) as MeshInstance3D).material_override = MapMaterials.material(id)


func _cylinder(top: float, bottom: float, tall: float, at: Vector3, colour: Color, roughness: float = 0.85) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = tall
	mesh.radial_segments = 16
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.material_override = _material(colour, roughness)
	shown.position = at
	add_child(shown)


## [param across]: the way its handles point.
func _cup(at: Vector3, across: Vector3 = Vector3.BACK) -> void:
	box(Vector3(0.12, 0.05, 0.12), at + Vector3(0.0, 0.025, 0.0), DARK, false)
	_cylinder(0.012, 0.02, 0.1, at + Vector3(0.0, 0.1, 0.0), GOLD, 0.15)
	_cylinder(0.085, 0.035, 0.13, at + Vector3(0.0, 0.21, 0.0), GOLD, 0.15)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.02, 0.09, 0.02), at + Vector3(0.0, 0.22, 0.0) + across * side * 0.1, GOLD, false)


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


## A monitor with its picture, which is returned.
func _monitor(at: Vector3, turned: float, picture_colour: Color) -> MeshInstance3D:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.y = turned
	add_child(holder)
	for part: Array in [[Vector3(0.66, 0.39, 0.035), Vector3.ZERO], [Vector3(0.05, 0.28, 0.04), Vector3(0.0, -0.2, -0.04)], [Vector3(0.24, 0.015, 0.18), Vector3(0.0, -0.315, -0.02)]]:
		box(part[0] as Vector3, part[1] as Vector3, DARK, false).reparent(holder, false)
	var picture := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.624, 0.351)
	picture.mesh = quad
	picture.position.z = 0.019
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = picture_colour
	picture.material_override = material
	holder.add_child(picture)
	return picture


## An office chair at [param seat] whose back is towards [param turned] degrees (0 = +Z).
func _chair(seat: Vector3, turned: float, colour: Color) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(turned))
	for part: Array in [[Vector3(0.5, 0.09, 0.5), Vector3(0.0, 0.48, 0.0), DARK, true], [Vector3(0.48, 0.72, 0.09), Vector3(0.0, 0.9, 0.24), DARK, true],
			[Vector3(0.1, 0.72, 0.1), Vector3(0.0, 0.9, 0.19), colour, false], [Vector3(0.07, 0.42, 0.07), Vector3(0.0, 0.24, 0.0), Color("8b919b"), false]]:
		box(part[0] as Vector3, seat + turn * (part[1] as Vector3), part[2] as Color, bool(part[3])).basis = turn
	for leg: int in 5:
		box(Vector3(0.06, 0.05, 0.3), seat + Vector3(sin(TAU * leg / 5.0), 0.0, cos(TAU * leg / 5.0)) * 0.15 + Vector3(0.0, 0.05, 0.0), Color("8b919b"), false).rotation.y = TAU * leg / 5.0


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
