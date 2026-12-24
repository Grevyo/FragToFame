class_name WorldWalker
extends CharacterBody3D
## Somebody walking around in the world outside matches, in their everyday look, seen over the shoulder. The mouse wheel brings the view
## closer, up to their own eyes. No weapons, no health: matches have a body of their own ([CombatantMovementBody]).

const WALK: float = 2.0
const RUN: float = 3.9
const QUICKNESS: float = 9.0
const TURNING: float = 11.0
const GRAVITY: float = 12.0
const EYE: float = 1.58
const FARTHEST: float = 2.6
const VIEW_STEP: float = 0.35
## Closer than this the view is through their own eyes, and the body is not drawn.
const OWN_EYES: float = 0.5
const PITCH: Vector2 = Vector2(-1.2, 1.0)

var avatar: CharacterAvatar
var camera: Camera3D
var arm: SpringArm3D
var distance: float = 2.1
## How fast they are compared with indoors.
var pace: float = 1.0
## Off while something else has the player's attention.
var input_enabled: bool = true
## Used instead of the keys while [member input_enabled] is false (tests): x right, y back.
var scripted_move: Vector2 = Vector2.ZERO


func _init() -> void:
	collision_layer = Hitscan.LAYER_CHARACTERS
	collision_mask = Hitscan.LAYER_WORLD
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.24
	capsule.height = 1.75
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.875
	add_child(collision)
	avatar = CharacterAvatar.new()
	avatar.body = self
	avatar.at_ease = true
	add_child(avatar)
	arm = SpringArm3D.new()
	arm.top_level = true
	arm.collision_mask = Hitscan.LAYER_WORLD
	arm.margin = 0.12
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	arm.shape = ball
	add_child(arm)
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.05
	arm.add_child(camera)


func _ready() -> void:
	_follow()


## Stands them at [param feet], facing [param target] together with the view.
func place(feet: Vector3, target: Vector3) -> void:
	position = feet
	velocity = Vector3.ZERO
	var away := target - feet
	rotation.y = atan2(-away.x, -away.z)
	arm.rotation = Vector3(-0.12, rotation.y, 0.0)
	_follow()


func look(counts: Vector2) -> void:
	var turned := PlaySettings.turn(counts)
	arm.rotation = Vector3(clampf(arm.rotation.x - turned.y, PITCH.x, PITCH.y), arm.rotation.y - turned.x, 0.0)


func set_distance(to: float) -> void:
	distance = clampf(to, 0.0, FARTHEST)
	if distance < OWN_EYES:
		distance = 0.0


func sees_own_eyes() -> bool:
	return distance <= 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _listens():
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		look(motion.screen_relative)
		return
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_distance(distance - VIEW_STEP)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_distance(maxf(distance, OWN_EYES) + VIEW_STEP)


func _physics_process(delta: float) -> void:
	var wish := scripted_move
	var fast := false
	if input_enabled:
		wish = Input.get_vector(InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT, InputActions.MOVE_FORWARD, InputActions.MOVE_BACK) if _listens() else Vector2.ZERO
		# In matches this key makes one slower; here walking is the rule and it makes one hurry.
		fast = Input.is_action_pressed(InputActions.WALK)
	var heading := Basis(Vector3.UP, arm.rotation.y) * Vector3(wish.x, 0.0, wish.y)
	var wanted := heading.limit_length(1.0) * (RUN if fast else WALK) * pace
	var share := 1.0 - exp(-QUICKNESS * delta)
	velocity.x = lerpf(velocity.x, wanted.x, share)
	velocity.z = lerpf(velocity.z, wanted.z, share)
	velocity.y = -0.5 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	if sees_own_eyes():
		rotation.y = arm.rotation.y
	elif wanted.length() > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-wanted.x, -wanted.z), 1.0 - exp(-TURNING * delta))


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	var base := global_position if is_inside_tree() else position
	# A little to the right, so that they do not stand in front of what they walk to.
	var side := Basis(Vector3.UP, arm.rotation.y) * Vector3(0.28 if not sees_own_eyes() else 0.0, 0.0, 0.0)
	arm.position = base + Vector3.UP * EYE + side
	arm.spring_length = distance
	avatar.visible = not sees_own_eyes() and (not arm.is_inside_tree() or arm.get_hit_length() > OWN_EYES or distance <= arm.get_hit_length())


func _listens() -> bool:
	return input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
