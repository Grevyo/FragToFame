class_name FirstPersonArms
extends Node3D
## The player's own arms in first person: their character look ([method CharacterAvatar.player_look])
## on a rig carried by the camera, with the head and legs collapsed away. The hands are pulled onto
## whatever the viewmodel holds ([method hold]), so they follow every inspection, knife swing and
## throw the viewmodel plays. Presentation only: nothing here affects aim or shots.
##
## Add it as a child of the camera. The rig faces the camera's forward, its head bone just behind
## and below the eye.

## Bones shrunk away so only the arms (and the shoulders they hang from) remain.
const COLLAPSED: Array[StringName] = [&"Neck", &"Head", &"LeftUpperLeg", &"RightUpperLeg", &"LeftFoot", &"RightFoot",
	&"LeftLowerLeg", &"RightLowerLeg"]
## Where the head bone sits relative to the eye (camera space).
const HEAD_FROM_EYE := Vector3(0.0, -0.19, 0.06)
## How far the shoulders turn (radians) so the support hand reaches a long gun's handguard: the
## viewmodel holds guns further right than a third-person hold, so further than there.
const LONG_GUN_TWIST: float = 1.0
## Where the elbows point (camera space; x toward that arm's side).
const ELBOW_HINT := Vector3(0.7, -1.0, 0.2)
## Where a released support hand goes (camera space): down and out of view.
const SUPPORT_REST := Vector3(-0.21, -0.65, -0.24)
## How fast (per second) the support hand lets go and takes hold again.
const SUPPORT_SPEED: float = 3.8

var rig: CharacterRig
## The item in the hands (a [WeaponVisual] or a utility model) and the model it shows.
var grip_root: Node3D = null
var held: Node3D = null
var held_model: StringName = &""
var held_size: Vector3 = Vector3.ZERO
## True while the support hand lets go of the held item (a pistol inspection).
var support_released: bool = false
## 0..1: how far the support hand has let go.
var _release: float = 0.0
var reload_phase: float = -1.0
## Progress of the current inspection (0..1), or -1 when none is playing.
var inspect_phase: float = -1.0
## The firing hand's fingers during an inspection: finger name -> share of the usual grip
## (see [InspectLibrary]); fingers not named hold as usual.
var finger_grip: Dictionary = {}


func _init() -> void:
	name = "FirstPersonArms"
	rig = CharacterRig.new()
	rig.first_person = true
	rig.name = "Rig"
	rig.rotation.y = PI
	add_child(rig)
	rig.rebuilt.connect(func(_notes: PackedStringArray) -> void: _prepare())


## Dresses the arms in [param look] (null hides them). Returns whether arms are shown.
func apply(look: CharacterAppearance) -> bool:
	if look == null or look.body.is_empty():
		visible = false
		return false
	rig.apply(look)
	rig.play(CharacterRig.ANIM_AIM, 0.0)
	_prepare()
	visible = held != null
	return true


## Holds [param item] ([param model_id] / [param size] give its grips, see
## [method WeaponModels.hand_points]); null leaves the hands empty and hides the arms.
func hold(item: Node3D, model_id: StringName, size: Vector3) -> void:
	_release = 0.0
	held = item
	held_model = model_id
	held_size = size
	_set_stance()
	visible = item != null and rig.skeleton != null


func _process(delta: float) -> void:
	_release = move_toward(_release, 1.0 if support_released else 0.0, delta * SUPPORT_SPEED)


## The spine is solved before the hand targets. Set the shoulders on equip
## so the first draw frame never uses the previous weapon's stance.
func _set_stance() -> void:
	if rig.retargeter != null:
		var long_gun := held != null and held_size.z > CharacterAvatar.LONG_GUN and not WeaponModels.is_knife(held_model)
		rig.retargeter.upper_twist = LONG_GUN_TWIST if long_gun else 0.0


func _prepare() -> void:
	if rig.skeleton == null or rig.retargeter == null:
		return
	_set_stance()
	rig.retargeter.first_person = true
	rig.retargeter.collapsed = COLLAPSED
	rig.retargeter.before_reach = _reach_for_held
	for node: Node in rig.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var head := rig.skeleton.find_bone(&"Head")
	if head >= 0:
		var head_at := rig.transform * rig.skeleton.transform * rig.skeleton.get_bone_global_rest(head).origin
		rig.position += HEAD_FROM_EYE - head_at


func _reach_for_held() -> void:
	var retargeter := rig.retargeter
	retargeter.reach.clear()
	retargeter.hand_frames.clear()
	if held == null or not is_instance_valid(held) or not held.is_visible_in_tree():
		return
	# The viewmodel hands over where the hand holds the item; an item tossed during an inspection
	# flies on without it (WeaponEffects' hand stand-in).
	var at := held.global_transform
	var points := WeaponModels.hand_points(held_model, held_size)
	var frames := WeaponModels.hand_frames(held_model)
	retargeter.finger_curls.clear()
	retargeter.hold_firearm(held_model, points, frames)
	if reload_phase >= 0.0:
		preload("res://src/cosmetics/weapon_motion.gd").grasp(held_model, reload_phase, points, frames, retargeter)
		_release = 0.0
	if WeaponModels.UTILITY_GRIPS.has(held_model):
		var airborne := 0.0
		if held_model == EquipmentCatalog.FRAG:
			airborne = smoothstep(0.08, 0.15, inspect_phase) - smoothstep(0.44, 0.52, inspect_phase)
		retargeter.finger_curls[&"Right"] = WeaponModels.utility_curls(held_model, airborne)
	elif inspect_phase >= 0.0:
		var single := {}
		for finger: Variant in finger_grip:
			var usual := CharacterAvatar.GRIP_CURL * (CharacterRetargeter.THUMB_SHARE if str(finger) == "Thumb" else 1.0)
			single[str(finger)] = usual * float(finger_grip[finger])
		retargeter.finger_curls[&"Right"] = single
		preload("res://src/cosmetics/weapon_motion.gd").inspect_hands(held_model, inspect_phase, held_size, retargeter, points, frames)
	WeaponModels.seat_fingers(held_model, retargeter.finger_curls)
	var facing := global_transform.basis.orthonormalized()
	var released := smoothstep(0.0, 1.0, _release)
	for side: StringName in points:
		retargeter.reach[side] = at * points[side]
		if side == &"Left" and released > 0.0:
			retargeter.reach[side] = retargeter.reach[side].lerp(global_transform * SUPPORT_REST, released)
		if frames.has(side):
			retargeter.hand_frames[side] = at.basis.orthonormalized() * frames[side]
		retargeter.finger_curl[side] = CharacterAvatar.GRIP_CURL if side == &"Right" else CharacterAvatar.SUPPORT_CURL
		retargeter.elbow_hints[side] = facing * (ELBOW_HINT * Vector3(1.0 if side == &"Right" else -1.0, 1.0, 1.0))
	retargeter.support_wrist(facing, released)
	if is_instance_valid(grip_root):
		var correction := retargeter.fit_inspection(_release < 0.08)
		grip_root.global_position += correction
		held.get_parent_node_3d().global_position += correction
