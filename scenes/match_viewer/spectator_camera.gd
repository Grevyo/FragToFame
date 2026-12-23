class_name SpectatorCamera
extends Camera3D
## Follows one player from over the shoulder, close enough to see what they see, and never through a wall.

const BEHIND: float = 3.0
const ABOVE: float = 0.55
const SIDE: float = 0.95
const EYES: float = 1.55
## How fast it settles on a new place and direction.
const FOLLOW: float = 9.0
const SWITCH_DISTANCE: float = 12.0

var _yaw: float = 0.0


func _init() -> void:
	fov = 72.0
	near = 0.05


## Moves on by [param delta] toward a player with their feet at [param feet] facing [param facing].
func follow(feet: Vector3, facing: float, delta: float, at_once: bool = false) -> void:
	var head := feet + Vector3(0, EYES, 0)
	var jump := at_once or global_position.distance_to(head) > SWITCH_DISTANCE
	_yaw = facing if jump else lerp_angle(_yaw, facing, 1.0 - exp(-FOLLOW * 0.6 * delta))
	var turn := Basis(Vector3.UP, _yaw)
	var goal := head + turn * Vector3(SIDE, ABOVE, BEHIND)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, goal, Hitscan.LAYER_WORLD))
	if not hit.is_empty():
		goal = head.lerp(hit["position"], 0.85)
	global_position = goal if jump else global_position.lerp(goal, 1.0 - exp(-FOLLOW * delta))
	look_at(head + turn * Vector3(0, 0, -8.0), Vector3.UP)
