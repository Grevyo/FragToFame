class_name MatchSpectator
extends Node3D
## What a dead player sees until the next round: a living teammate from just behind the shoulder. Only
## teammates, as in any competitive match. The fire button moves on to the next one.

## Seconds on the spot where the player fell, and with a teammate who has just died.
const LINGER: float = 1.5
## Behind, above and to the right of the eyes, in metres.
const OFFSET: Vector3 = Vector3(0.45, 0.3, 2.0)
const TURN_SPEED: float = 10.0
## Kept free between the camera and a wall behind the teammate.
const WALL_GAP: float = 0.2

var camera := Camera3D.new()
## Whom the player is watching ("" = nobody).
var watching: String = ""

var _own_camera: Camera3D
var _wait: float = -1.0


func _init(own_camera: Camera3D) -> void:
	name = "Spectator"
	_own_camera = own_camera
	camera.fov = own_camera.fov
	add_child(camera)


## The player died: teammates are shown after a moment.
func start() -> void:
	_wait = LINGER


## Back to the player's own eyes.
func stop() -> void:
	_wait = -1.0
	watching = ""
	_own_camera.visible = true
	_own_camera.make_current()


func is_active() -> bool:
	return not watching.is_empty()


## Each physics tick, with the living teammates by player ID.
func update(living: Dictionary[String, CombatantMovementBody], delta: float) -> void:
	if not is_active() and _wait < 0.0:
		return
	if living.has(watching):
		_wait = LINGER
		_follow(living[watching], minf(1.0, TURN_SPEED * delta))
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.0
		next(living)


## Moves on to the next living teammate. With nobody left the view stays where it is.
func next(living: Dictionary[String, CombatantMovementBody]) -> void:
	if living.is_empty():
		return
	var ids := living.keys()
	watching = ids[(ids.find(watching) + 1) % ids.size()]
	# Hides the player's own hands, which would float where they fell.
	_own_camera.visible = false
	camera.make_current()
	_follow(living[watching], 1.0)


func _follow(body: CombatantMovementBody, share: float) -> void:
	camera.rotation.y = lerp_angle(camera.rotation.y, body.rotation.y, share)
	camera.rotation.x = lerp_angle(camera.rotation.x, body.head.rotation.x, share)
	var eyes := body.head.global_position
	var wanted := eyes + camera.global_basis * OFFSET
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, wanted, Hitscan.LAYER_WORLD))
	camera.global_position = wanted if hit.is_empty() else (hit["position"] as Vector3).move_toward(eyes, WALL_GAP)
