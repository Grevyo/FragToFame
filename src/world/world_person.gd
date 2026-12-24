class_name WorldPerson
extends Node3D
## Somebody else in the world outside matches: they stand somewhere or walk to and fro, turn to who talks to them, and say something
## that the scene shows as a subtitle ([member talking]).

const WALK: float = 1.35
const TURNING: float = 6.0
const NAME_NEAR: float = 5.0
const SAID_SECONDS: float = 7.0
const TOP: float = 2.0

## {id, kind, name, role, line}; empty for somebody nobody knows.
var facts: Dictionary = {}
var avatar: CharacterAvatar
## While they are saying [member facts].line.
var talking: bool = false
var _name: Label3D
var _facing: float = 0.0
var _route: Array[Vector3] = []
var _next: int = 0
var _said_left: float = 0.0


func _init(who: Dictionary = {}) -> void:
	facts = who
	avatar = CharacterAvatar.new()
	avatar.at_ease = true
	avatar.body = self
	add_child(avatar)
	if who.is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer = Hitscan.LAYER_WORLD
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.22
	capsule.height = 1.75
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.875
	body.add_child(collision)
	add_child(body)
	_name = _label(26, Color.WHITE)
	_name.text = "%s\n%s" % [who["name"], who["role"]]
	_name.position.y = TOP


## Stands them at [param at], looking at [param look].
func stand(at: Vector3, look: Vector3) -> void:
	position = at
	face(look)
	rotation.y = _facing


func face(point: Vector3) -> void:
	_facing = atan2(-(point.x - position.x), -(point.z - position.z))


## Walks between these points for ever, starting [param share] of the way along.
func walk_between(from: Vector3, to: Vector3, share: float) -> void:
	_route = [from, to]
	_next = 1
	stand(from.lerp(to, share), to)


func say() -> void:
	talking = true
	_said_left = SAID_SECONDS


func _process(delta: float) -> void:
	if not _route.is_empty():
		var goal := _route[_next]
		position = position.move_toward(goal, WALK * delta)
		if position.is_equal_approx(goal):
			_next = (_next + 1) % _route.size()
			face(_route[_next])
	rotation.y = lerp_angle(rotation.y, _facing, 1.0 - exp(-TURNING * delta))
	if _name == null:
		return
	var camera := get_viewport().get_camera_3d()
	_said_left -= delta
	talking = talking and _said_left > 0.0
	_name.visible = camera != null and camera.global_position.distance_to(global_position) < NAME_NEAR


func _label(size: int, colour: Color) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = size
	label.pixel_size = 0.003
	label.modulate = colour
	label.outline_size = 10
	label.outline_modulate = Color(0.03, 0.05, 0.09, 0.95)
	add_child(label)
	return label
