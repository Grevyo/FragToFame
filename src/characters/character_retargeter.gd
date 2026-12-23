class_name CharacterRetargeter
extends SkeletonModifier3D
## Plays an animation skeleton's pose on this modifier's skeleton, a different rig whose bones were
## renamed to the humanoid profile at import (assets/characters/rigs/*.bone_map.tres).
##
## The packs disagree on hierarchy (the modular rig hangs its feet off Root, its legs off Body),
## on rest pose (T-pose against A-pose) and on bone axes, so poses are copied in model space:
## each mapped bone takes the source bone's rotation away from its rest, applied to a "virtual
## rest" in which the target bone points the way the source bone points at rest. Only the hips
## move; their offset is scaled by hip height, so every body keeps its own proportions.
## Bones the source lacks follow their parent at rest (e.g. toes, extra leaf bones).
## A bone hung off a different parent than the profile expects (the modular rig's feet, children
## of Root for its IK) is placed where its profile parent carries it, so it follows the leg.
##
## Layers laid over the copied pose, in order:
## 1. Upper body ([member upper_source]): the spine, head, arms and fingers copy a second animation
##    rig (e.g. one playing the gun-holding clip) relative to the hips, so the weapon stays raised
##    whatever the legs play.
## 2. Crouch ([member crouch_drop]).
## 3. Reach ([member reach]): each hand is pulled to a point by a two-bone solve of its arm, the
##    elbow bending toward a hint. [member before_reach] runs first, so the owner can place what the
##    hands hold from the posed body ([method posed_position]).
## 4. Collapsed bones ([member collapsed]) shrink to nothing (first-person arms hide head and legs).

## The skeleton the AnimationPlayer drives.
var source: Skeleton3D = null
## How far the hips drop for a crouch, in metres of this skeleton's model space (0 = standing).
## The animation set has no crouch clips, so the crouch is laid over whatever plays: thighs swing
## forward, shins back and the upper body leans, keeping the feet where the clip puts them.
var crouch_drop: float = 0.0
## Upper-body layer: a second copy of the animation rig, or null for none (see the class notes).
var upper_source: Skeleton3D = null
## Turns the shoulders about the spine (radians, positive = right shoulder back), spread over the
## spine bones; the neck turns back so the head still looks ahead. A rifle's support hand needs it
## to reach the handguard.
var upper_twist: float = 0.0
## Camera-mounted arms approach the handguard from a different shoulder position.
var first_person: bool = false

# Small weapon-local translations (mm) after rolling around the handguard.
# Only the standard rig needs this roll. The modular palm has longer metacarpals.
const VIEW_SUPPORT := {
	&"wpn_ak47": Vector3(3, -4, -3),
	&"wpn_m4a1": Vector3.ZERO,
	&"wpn_l118a1": Vector3(4, -7, 0),
	&"wpn_m24": Vector3(2, -3, 0),
	&"wpn_sks": Vector3(3, -4, 0),
	&"wpn_m14_ebr": Vector3(7, -3, 18),
}
# Left hand landmarks in rifle space, sampled from the standard grip.
# Wrist (mm), then index through little finger and thumb. Each digit starts
# with its knuckle offset from the wrist (mm), followed by segment directions.
const SUPPORT_LANDMARKS := {
	&"wpn_ak47": [
		Vector3(-68, 11, -49),
		[Vector3(67, 21, -103), Vector3(66, 26, -70), Vector3(42, 70, -57), Vector3(1, 79, -61)],
		[Vector3(81, 12, -83), Vector3(56, 71, -43), Vector3(19, 94, -29), Vector3(-19, 80, -57)],
		[Vector3(93, 5, -59), Vector3(34, 89, -29), Vector3(4, 97, -25), Vector3(-30, 82, -49)],
		[Vector3(99, 1, -35), Vector3(24, 95, -20), Vector3(-4, 98, -20), Vector3(-36, 85, -38)],
		[Vector3(20, 59, -75), Vector3(32, 57, -60), Vector3(31, 49, -67)],
	],
	&"wpn_m4a1": [
		Vector3(-68, 25, -55),
		[Vector3(67, 18, -103), Vector3(73, 23, -64), Vector3(48, 69, -55), Vector3(6, 72, -69)],
		[Vector3(81, 9, -83), Vector3(58, 67, -47), Vector3(22, 91, -34), Vector3(-17, 88, -45)],
		[Vector3(93, 2, -59), Vector3(33, 90, -30), Vector3(2, 96, -27), Vector3(-33, 86, -40)],
		[Vector3(99, -2, -35), Vector3(26, 93, -24), Vector3(3, 99, -17), Vector3(-29, 84, -45)],
		[Vector3(23, 60, -74), Vector3(32, 58, -61), Vector3(30, 47, -71)],
	],
	&"wpn_l118a1": [
		Vector3(-78, -48, 82),
		[Vector3(64, -1, -107), Vector3(70, 33, -63), Vector3(40, 75, -52), Vector3(-1, 77, -64)],
		[Vector3(78, -9, -87), Vector3(52, 69, -51), Vector3(17, 94, -31), Vector3(-23, 86, -46)],
		[Vector3(90, -15, -62), Vector3(33, 90, -30), Vector3(2, 97, -25), Vector3(-31, 81, -49)],
		[Vector3(96, -17, -38), Vector3(21, 96, -17), Vector3(-8, 96, -27), Vector3(-36, 71, -60)],
		[Vector3(24, 48, -82), Vector3(28, 50, -69), Vector3(24, 41, -77)],
	],
	&"wpn_m24": [
		Vector3(-74, -25, 88),
		[Vector3(67, 18, -103), Vector3(73, 21, -65), Vector3(50, 69, -52), Vector3(10, 80, -59)],
		[Vector3(81, 9, -83), Vector3(54, 69, -49), Vector3(18, 93, -31), Vector3(-23, 88, -42)],
		[Vector3(93, 2, -59), Vector3(32, 88, -34), Vector3(2, 98, -22), Vector3(-32, 84, -43)],
		[Vector3(99, -2, -35), Vector3(23, 96, -18), Vector3(-8, 98, -18), Vector3(-39, 83, -40)],
		[Vector3(22, 59, -75), Vector3(32, 57, -62), Vector3(31, 48, -70)],
	],
	&"wpn_sks": [
		Vector3(-77, -23, 5),
		[Vector3(67, 18, -103), Vector3(69, 22, -69), Vector3(46, 69, -56), Vector3(6, 78, -63)],
		[Vector3(81, 9, -83), Vector3(53, 70, -48), Vector3(17, 96, -23), Vector3(-25, 92, -30)],
		[Vector3(93, 2, -59), Vector3(33, 90, -29), Vector3(2, 97, -26), Vector3(-32, 84, -43)],
		[Vector3(99, -2, -35), Vector3(21, 95, -21), Vector3(-9, 96, -27), Vector3(-41, 76, -50)],
		[Vector3(23, 60, -74), Vector3(33, 57, -61), Vector3(32, 46, -71)],
	],
	&"wpn_m14_ebr": [
		Vector3(-69, -55, 62),
		[Vector3(67, 21, -103), Vector3(83, 39, -39), Vector3(44, 79, -44), Vector3(5, 76, -64)],
		[Vector3(81, 12, -83), Vector3(52, 69, -50), Vector3(16, 93, -34), Vector3(-21, 80, -56)],
		[Vector3(93, 5, -59), Vector3(33, 89, -31), Vector3(2, 97, -26), Vector3(-31, 81, -49)],
		[Vector3(99, 1, -35), Vector3(21, 95, -21), Vector3(-10, 97, -23), Vector3(-40, 75, -53)],
		[Vector3(20, 59, -75), Vector3(32, 55, -61), Vector3(31, 47, -68)],
	],
}
var _palm_scales: Dictionary[int, float] = {}

## Points in world space for the hands to reach: &"Left" / &"Right" -> position. A hand with a
## frame in [member hand_frames] puts the middle of its closed grip there (measured from this
## rig's own hand, so big and small hands both close around it); otherwise the wrist goes there.
var reach: Dictionary[StringName, Vector3] = {}
## World-space direction each reaching elbow bends toward: &"Left" / &"Right" -> direction.
var elbow_hints: Dictionary[StringName, Vector3] = {}
## How each reaching hand is turned (world space): basis x = from the wrist toward the knuckles,
## basis y = out of the palm. A reaching hand with no frame keeps its turn relative to the forearm.
var hand_frames: Dictionary[StringName, Basis] = {}
## How far each reaching hand's fingers close around what it holds (0 open … 1 a fist).
var finger_curl: Dictionary[StringName, float] = {}
## Per side, single fingers closed by their own amount instead ("Index", "Middle", "Ring",
## "Little", "Thumb" -> 0..1), e.g. a finger lifted off a knife while it spins. The thumb
## otherwise closes [constant THUMB_SHARE] as far as the fingers.
var finger_curls: Dictionary[StringName, Dictionary] = {}
## Called with no arguments once the pose is built, before the hands reach.
var before_reach: Callable = Callable()
## Bones shrunk to nothing every frame (with everything hung from them).
var collapsed: Array[StringName] = []

## Largest share of the leg length the hips may drop.
const MAX_CROUCH_SHARE: float = 0.7
## Upper-body lean per radian of thigh swing.
const CROUCH_LEAN: float = 0.55

var _profile := SkeletonProfileHumanoid.new()
## Target bones in parent-first order.
var _order: PackedInt32Array = PackedInt32Array()
## Per target bone: the source bone it copies (-1 = follows its parent at rest).
var _source_of: PackedInt32Array = PackedInt32Array()
## Per target bone: rotation applied after the source's model-space pose (see [method bind]).
var _after: Array[Quaternion] = []
## Per target bone: its parent and its rest, kept because the pose needs them every frame.
var _parents: PackedInt32Array = PackedInt32Array()
var _rest_origins: PackedVector3Array = PackedVector3Array()
var _rest_turns: Array[Quaternion] = []
var _hips_target: int = -1
var _hips_source: int = -1
var _hips_scale: float = 1.0
var _bound_to: Skeleton3D = null
## Detached target bone -> the target bone the profile hangs it from (its anchor).
var _anchor_of: Dictionary[int, int] = {}
## Detached target bone -> its rest position in its anchor's rest frame (rotation only).
var _anchor_offset: Dictionary[int, Vector3] = {}
## Crouch: thigh bones, shin bones, the spine bones that lean, and the leg length.
var _thighs: PackedInt32Array = PackedInt32Array()
var _shins: PackedInt32Array = PackedInt32Array()
var _leaning: Dictionary[int, bool] = {}
var _leg_length: float = 0.0
## Target bones the upper-body layer poses.
var _upper: Dictionary[int, bool] = {}
## Share of [member upper_twist] each twisted bone carries (spine bones part, above them all of it,
## the neck and head none).
var _twist_share: Dictionary[int, float] = {}
## Per side: the hand's own frame in hand-bone space, from its rest finger positions
## (Basis x = wrist to knuckles, y = out of the palm), or absent when the hand has no fingers.
var _hand_rest_frame: Dictionary[StringName, Basis] = {}
## The firing hand's index finger in its hand frame, from the grip point: knuckle, then first segment.
var _index_base: Vector3 = Vector3.ZERO
var _index_segment: Vector3 = Vector3.ZERO
## Modular gloves have an extra skinned joint beyond the humanoid distal bone.
## The pad extends 35 mm past Index4 on the reference hand.
var _index_end := -1
var _index_reach := 0.0
var _index_extended := Quaternion.IDENTITY
var _pad_extended := Quaternion.IDENTITY
## How far the index finger has hooked a spinning item, and whether it balances one on its tip.
var _spin_weight: float = 0.0
var _balancing: bool = false
## Per side: the middle of the closed grip in hand-bone space (part way to the knuckles, out
## toward the palm by a share of the hand's length).
var _grip_point: Dictionary[StringName, Vector3] = {}
## First curling joint of a finger -> its parent bone's rest rotation in hand space.
var _finger_parents: Dictionary[int, Quaternion] = {}
## Per side: finger bones, each finger's chain base first.
var _finger_chains: Dictionary[StringName, Array] = {}
## Per side: the finger each chain in [member _finger_chains] belongs to.
var _finger_names: Dictionary[StringName, PackedStringArray] = {}
## Per side: the thumb's bones, base first.
var _thumb_chains: Dictionary[StringName, PackedInt32Array] = {}

## A finger's knuckle is its first joint at least this share of the way out to its last joint.
const KNUCKLE_SHARE: float = 0.35
## Where a closed hand's grip sits: this share of the way from the wrist to the knuckles, and out
## from the bones toward the palm by this share of that length.
const GRIP_ALONG: float = 0.75
const GRIP_OUT: float = 0.35
## Closing angles (radians at full curl) for the three joints of a finger, base first.
const CURL_ANGLES: Array[float] = [1.25, 1.4, 0.9]
const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Little"]
## The thumb's bones, base first, and how far (radians) each bends toward the palm when closed.
const THUMB_JOINTS: Array[String] = ["Metacarpal", "Proximal", "Distal"]
const THUMB_ANGLES: Array[float] = [1.1, 0.9, 0.8]
## Which way each thumb bone bends: toward the palm's face by this much, the rest across toward
## the little finger, so the base turns the thumb in front of the palm and the tip wraps over.
const THUMB_TOWARD_PALM: Array[float] = [0.6, 0.0, 0.0]
## How far the thumb closes, as a share of the fingers' curl, unless told otherwise.
const THUMB_SHARE: float = 0.7
const JOINTS: Array[String] = ["Proximal", "Intermediate", "Distal"]
## Local joint rotations for the equipped firearm, rebuilt only on weapon changes.
var _rest_gun: StringName = &""
var _hold_turns: Dictionary[StringName, Dictionary] = {}
var _left_grip := 0.0
var _right_grip := 0.0
var _ready_frames: Dictionary[StringName, Basis] = {}
var _ready_offsets: Dictionary[StringName, Vector3] = {}

## The last pose built, in this skeleton's model space (for [method posed_position]).
var _posed: PackedVector3Array = PackedVector3Array()


## Prepares the mapping between [param source_skeleton] and this modifier's skeleton. Both must be
## in the tree, posed at rest, and facing the same way. Returns false if no bones match.
func bind(source_skeleton: Skeleton3D) -> bool:
	source = source_skeleton
	var target := get_skeleton()
	_bound_to = null
	if source == null or target == null:
		return false
	var to_target := _rotation_between(source, target)
	var count := target.get_bone_count()
	_find_detached(target)
	_order = _parent_first(target, _anchor_of)
	_source_of.resize(count)
	_after.resize(count)
	_parents.resize(count)
	_rest_origins.resize(count)
	_rest_turns.resize(count)
	for bone: int in count:
		_parents[bone] = target.get_bone_parent(bone)
		_rest_origins[bone] = target.get_bone_rest(bone).origin
		_rest_turns[bone] = target.get_bone_rest(bone).basis.get_rotation_quaternion()
	var deltas: Array[Quaternion] = []
	deltas.resize(count)
	var matched := 0
	for bone: int in _order:
		var parent: int = _anchor_of.get(bone, target.get_bone_parent(bone))
		var delta: Quaternion = deltas[parent] if parent >= 0 else Quaternion.IDENTITY
		var bone_name := target.get_bone_name(bone)
		var from := source.find_bone(bone_name)
		_source_of[bone] = from
		if from >= 0:
			matched += 1
			# A clavicle defines the body's shoulder width and slope. Copy only
			# its animated rotation, then align the upper arm independently.
			var tail := _tail(bone_name, source, target)
			if bone_name in [&"LeftShoulder", &"RightShoulder", &"Neck"]:
				tail = &""
				delta = Quaternion.IDENTITY
			var target_tail := target.find_bone(tail) if not tail.is_empty() else -1
			var source_tail := source.find_bone(tail) if not tail.is_empty() else -1
			if target_tail >= 0 and source_tail >= 0:
				var current := delta * (target.get_bone_global_rest(target_tail).origin - target.get_bone_global_rest(bone).origin)
				var wanted := to_target * (source.get_bone_global_rest(source_tail).origin - source.get_bone_global_rest(from).origin)
				if current.length() > 0.0001 and wanted.length() > 0.0001:
					delta = Quaternion(current.normalized(), wanted.normalized()) * delta
			var source_rest := to_target * source.get_bone_global_rest(from).basis.get_rotation_quaternion() * to_target.inverse()
			var target_rest := target.get_bone_global_rest(bone).basis.get_rotation_quaternion()
			# Model-space pose of the target = to_target * P * to_target^-1 * source_rest^-1 * delta * target_rest.
			_after[bone] = to_target.inverse() * source_rest.inverse() * delta * target_rest
		deltas[bone] = delta
	_hips_target = target.find_bone(&"Hips")
	_hips_source = source.find_bone(&"Hips")
	if _hips_target >= 0 and _hips_source >= 0:
		var source_height := (source.global_transform * source.get_bone_global_rest(_hips_source).origin).y - source.global_position.y
		var target_height := (target.global_transform * target.get_bone_global_rest(_hips_target).origin).y - target.global_position.y
		_hips_scale = target_height / source_height if absf(source_height) > 0.001 else 1.0
	_find_crouch_bones(target)
	_find_upper_bones(target)
	_find_hands(target)
	if matched == 0:
		return false
	_bound_to = target
	return true


## Whether [method bind] succeeded for the current skeleton.
func is_bound() -> bool:
	return _bound_to != null and _bound_to == get_skeleton() and is_instance_valid(source)


func _process_modification() -> void:
	if not is_bound():
		return
	var target := get_skeleton()
	var to_target := _rotation_between(source, target)
	var count := target.get_bone_count()
	var globals: Array[Quaternion] = []
	globals.resize(count)
	var positions: PackedVector3Array = PackedVector3Array()
	positions.resize(count)
	var hips_position := _hips_position(target)
	var swing := crouch_angle()
	var thigh_turn := Quaternion(Vector3.RIGHT, -swing)
	var shin_turn := Quaternion(Vector3.RIGHT, swing)
	var lean_turn := Quaternion(Vector3.RIGHT, swing * CROUCH_LEAN)
	if swing > 0.0:
		hips_position.y -= crouch_amount_metres()
	# World up in model space: turning about it by a negative angle takes the right shoulder back
	# whichever way the body faces.
	var twist_axis := (target.global_transform.basis.orthonormalized().inverse() * Vector3.UP).normalized()
	var layered := upper_source != null and is_instance_valid(upper_source) and upper_source.is_inside_tree() \
		and _hips_target >= 0 and _hips_source >= 0
	var upper_hips := Quaternion.IDENTITY
	if layered:
		upper_hips = (to_target * upper_source.get_bone_global_pose(_hips_source).basis.get_rotation_quaternion() * _after[_hips_target]).inverse()
	for bone: int in _order:
		var parent := _parents[bone]
		var parent_global: Quaternion = globals[parent] if parent >= 0 else Quaternion.IDENTITY
		var parent_position: Vector3 = positions[parent] if parent >= 0 else Vector3.ZERO
		var from := _source_of[bone]
		var global: Quaternion
		if from >= 0:
			if layered and _upper.has(bone):
				global = globals[_hips_target] * upper_hips \
					* to_target * upper_source.get_bone_global_pose(from).basis.get_rotation_quaternion() * _after[bone]
			else:
				global = to_target * source.get_bone_global_pose(from).basis.get_rotation_quaternion() * _after[bone]
			if upper_twist != 0.0 and _twist_share.has(bone):
				global = Quaternion(twist_axis, -upper_twist * _twist_share[bone]) * global
			if swing > 0.0:
				if _thighs.has(bone):
					global = thigh_turn * global
				elif _shins.has(bone):
					global = shin_turn * global
				elif _leaning.has(bone):
					global = lean_turn * global
			target.set_bone_pose_rotation(bone, (parent_global.inverse() * global).normalized())
		else:
			global = parent_global * _rest_turns[bone]
			target.set_bone_pose_rotation(bone, _rest_turns[bone])
		globals[bone] = global
		var wanted_position := parent_position + parent_global * _rest_origins[bone]
		if bone == _hips_target:
			wanted_position = hips_position
		elif _anchor_of.has(bone):
			var anchor := _anchor_of[bone]
			wanted_position = positions[anchor] + globals[anchor] * _anchor_offset[bone]
		else:
			positions[bone] = wanted_position
			continue
		target.set_bone_pose_position(bone, parent_global.inverse() * (wanted_position - parent_position))
		positions[bone] = wanted_position
	_posed = positions
	_spin_weight = 0.0
	_left_grip = 0.0
	_right_grip = 0.0
	if before_reach.is_valid():
		before_reach.call()
	var to_model := target.global_transform.affine_inverse()
	var to_model_turn := target.global_transform.basis.orthonormalized().inverse()
	for side: StringName in reach:
		var hint: Vector3 = elbow_hints.get(side, Vector3.DOWN)
		var goal := to_model * reach[side]
		if hand_frames.has(side) and _hand_rest_frame.has(side):
			var wanted := (to_model_turn * hand_frames[side]).orthonormalized()
			var hand_turn := Basis(_frame(wanted)) * Basis(_frame(_hand_rest_frame[side])).inverse()
			goal -= hand_turn * _grip_point[side]
		_reach_with(target, side, goal, to_model.basis * hint, globals, positions)
	for bone_name: StringName in collapsed:
		var bone := target.find_bone(bone_name)
		if bone >= 0:
			target.set_bone_pose_scale(bone, Vector3.ONE * 0.001)


## Where a hand's grip is in world space (the point [member reach] aims; the wrist for a hand
## without fingers). Reads the final pose, so call it from [signal Skeleton3D.skeleton_updated].
func grip_position(side: StringName) -> Vector3:
	var target := get_skeleton()
	var hand := target.find_bone(String(side) + "Hand") if target != null else -1
	if hand < 0:
		return Vector3.ZERO
	var pose := target.get_bone_global_pose(hand)
	var local: Vector3 = _grip_point.get(side, Vector3.ZERO) if hand_frames.has(side) else Vector3.ZERO
	return target.global_transform * (pose * local)


## Animation parent, including the effective parent of a detached IK chain.
func animation_parent(bone: int) -> int:
	if bone < 0 or bone >= _parents.size():
		return -1
	return _anchor_of.get(bone, _parents[bone])


## Where a bone is in world space in the pose being built (call from [member before_reach], before
## any reach). The skeleton's origin when the bone is missing.
func posed_position(bone_name: StringName) -> Vector3:
	var target := get_skeleton()
	var bone := target.find_bone(bone_name) if target != null else -1
	if bone < 0 or bone >= _posed.size():
		return target.global_position if target != null else Vector3.ZERO
	return target.global_transform * _posed[bone]


## Keep the support wrist facing along the reach, including when the off hand
## is empty. Rotate the entire frame together so its grip centre stays fixed.
func support_wrist(facing: Basis, released: float) -> void:
	if not reach.has(&"Left") or not hand_frames.has(&"Left"):
		return
	if first_person and _left_grip > 0.0 and VIEW_SUPPORT.has(_rest_gun):
		# Use camera space so pitching up or down preserves the elbow bend.
		var hint := elbow_hints[&"Left"]
		elbow_hints[&"Left"] = hint.lerp(facing * Vector3(-2.2, -0.3, 0.2), _left_grip)
	var frame := hand_frames[&"Left"]
	if released > 0.0:
		release_grip(&"Left", released)
		var rest := facing * WeaponModels.hand_basis(Vector3(0.3, -0.65, -1), Vector3.RIGHT)
		frame = frame.slerp(rest, released).orthonormalized()
		var relaxed := {}
		for finger: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			relaxed[finger] = lerpf(0.7 if finger == "Thumb" else 1.0, 0.26, released)
		finger_curls[&"Left"] = relaxed
	var line := (reach[&"Left"] - posed_position(&"LeftUpperArm")).normalized()
	if not line.is_zero_approx():
		var angle := frame.x.angle_to(line)
		var share := smoothstep(0.26, 1.75, angle) * 0.72
		frame = Basis(Quaternion.IDENTITY.slerp(Quaternion(frame.x, line), share * (1.0 - _left_grip))) * frame
	hand_frames[&"Left"] = frame.orthonormalized()


## Project an inspection pose into the intersection of the arms' reach.
## Shift the whole item and both contacts together, preserving the distance
## between grips. A deliberately released support hand is not a constraint.
func fit_inspection(two_handed: bool) -> Vector3:
	var target := get_skeleton()
	var local := target.global_transform.affine_inverse()
	var offset := Vector3.ZERO
	var limits: Array[Vector3] = []
	var lengths: Array[float] = []
	for side: StringName in [&"Left", &"Right"]:
		if not reach.has(side) or (side == &"Left" and not two_handed):
			continue
		var upper := target.find_bone(String(side) + "UpperArm")
		var lower := target.find_bone(String(side) + "LowerArm")
		var hand := target.find_bone(String(side) + "Hand")
		if upper < 0 or lower < 0 or hand < 0:
			continue
		var wrist := local * reach[side]
		if hand_frames.has(side) and _hand_rest_frame.has(side):
			var wanted := (local.basis.orthonormalized() * hand_frames[side]).orthonormalized()
			wrist -= Basis(_frame(wanted)) * Basis(_frame(_hand_rest_frame[side])).inverse() * _grip_point[side]
		limits.append(wrist - _posed[upper])
		lengths.append(_posed[upper].distance_to(_posed[lower]) + _posed[lower].distance_to(_posed[hand]) - 0.002)
	for iteration: int in 4:
		var previous := offset
		for i: int in limits.size():
			var delta := limits[i] + offset
			offset += delta.limit_length(lengths[i]) - delta
		if previous.is_equal_approx(offset):
			break
	var correction := target.global_basis * offset
	for side: StringName in reach:
		if side == &"Right" or two_handed:
			reach[side] += correction
	return correction


## Two-bone solve: turns the upper and lower arm of [param side] so its hand bone lands on
## [param goal] (model space), the elbow bending toward [param hint]. Out-of-reach goals are
## reached for as far as the arm goes. The hand keeps its turn relative to the forearm.
func _reach_with(target: Skeleton3D, side: StringName, goal: Vector3, hint: Vector3,
		globals: Array[Quaternion], positions: PackedVector3Array) -> void:
	var upper := target.find_bone(String(side) + "UpperArm")
	var lower := target.find_bone(String(side) + "LowerArm")
	var hand := target.find_bone(String(side) + "Hand")
	if upper < 0 or lower < 0 or hand < 0 or target.get_bone_parent(lower) != upper or target.get_bone_parent(hand) != lower:
		return
	var shoulder := positions[upper]
	var elbow := positions[lower]
	var wrist := positions[hand]
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(wrist)
	var to_goal := goal - shoulder
	if a < 0.0001 or b < 0.0001 or to_goal.length() < 0.0001:
		return
	var direction := to_goal.normalized()
	var d := clampf(to_goal.length(), absf(a - b) + 0.0001, a + b - 0.0001)
	# Keep the elbow behind the palm instead of folding the wrist backwards.
	# Project onto the bend plane so wrist contact and arm length stay fixed.
	if hand_frames.has(side) and _hand_rest_frame.has(side):
		var palm_forward := target.global_basis.orthonormalized().inverse() * hand_frames[side].x
		# A downward angled stock can point straight into the elbow hint.
		# Keep enough downward pull to prevent the elbow changing sides.
		var pull := 0.35 if side == &"Right" else 0.44
		var weight := _left_grip if side == &"Left" else _right_grip
		if weight > 0.0 and _ready_frames.has(&"Right"):
			var down := -hand_frames[side].y if side == &"Left" else -hand_frames[side].z
			var tucked := target.global_basis.orthonormalized().inverse() * down
			hint = hint.lerp(tucked, weight * 0.67)
			pull = lerpf(pull, 0.18, weight)
		hint = hint.normalized().lerp(-palm_forward, pull)
	var bend := hint - direction * hint.dot(direction)
	if bend.length() < 0.0001:
		bend = (elbow - shoulder) - direction * (elbow - shoulder).dot(direction)
	bend = bend.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var new_elbow := shoulder + direction * (a * cos_a) + bend * (a * sqrt(1.0 - cos_a * cos_a))
	var new_wrist := shoulder + direction * d
	var turn_upper := Quaternion((elbow - shoulder).normalized(), (new_elbow - shoulder).normalized())
	var moved_wrist := new_elbow + turn_upper * (wrist - elbow)
	var turn_lower := Quaternion((moved_wrist - new_elbow).normalized(), (new_wrist - new_elbow).normalized())
	var upper_global := (turn_upper * globals[upper]).normalized()
	var lower_global := (turn_lower * turn_upper * globals[lower]).normalized()
	var parent := target.get_bone_parent(upper)
	var parent_global: Quaternion = globals[parent] if parent >= 0 else Quaternion.IDENTITY
	target.set_bone_pose_rotation(upper, (parent_global.inverse() * upper_global).normalized())
	target.set_bone_pose_rotation(lower, (upper_global.inverse() * lower_global).normalized())
	globals[upper] = upper_global
	globals[lower] = lower_global
	globals[hand] = (turn_lower * turn_upper * globals[hand]).normalized()
	positions[lower] = new_elbow
	positions[hand] = new_wrist
	if hand_frames.has(side) and _hand_rest_frame.has(side):
		var wanted := (target.global_transform.basis.orthonormalized().inverse() * hand_frames[side]).orthonormalized()
		var hand_global := (Basis(_frame(wanted)) * Basis(_frame(_hand_rest_frame[side])).inverse()).get_rotation_quaternion()
		# Distribute roll between the forearm and wrist. Twisting about the
		# elbow-to-wrist axis leaves both endpoints and the final palm unchanged.
		var axis := (new_wrist - new_elbow).normalized()
		if side == &"Left":
			# Build from the palm back to the elbow. The shortest swing from the
			# rest wrist to the solved forearm preserves roll without an angle wrap.
			var aligned := hand_global * target.get_bone_rest(hand).basis.get_rotation_quaternion().inverse()
			var along := aligned * target.get_bone_rest(hand).origin.normalized()
			lower_global = (Quaternion(along, axis) * aligned).normalized()
		else:
			var twist := hand_global * globals[hand].inverse()
			# Project only the continuous, signed component of the wrist twist.
			# Opposite quaternion signs produce the same roll even past a half turn.
			var sine := 2.0 * twist.w * Vector3(twist.x, twist.y, twist.z).dot(axis)
			lower_global = Quaternion(axis, 0.62 * sine) * lower_global
		target.set_bone_pose_rotation(lower, (upper_global.inverse() * lower_global).normalized())
		globals[lower] = lower_global
		target.set_bone_pose_rotation(hand, (lower_global.inverse() * hand_global).normalized())
		globals[hand] = hand_global
		_curl(target, side, hand_global, wanted, clampf(finger_curl.get(side, 0.0), 0.0, 1.0), finger_curls.get(side, {}))


## Closes a hand's fingers by [param amount] about the knuckle line ([param frame]: x wrist to
## knuckles, y out of the palm, model space), from their straight rest.
func _curl(target: Skeleton3D, side: StringName, hand_global: Quaternion, frame: Basis, amount: float,
		single: Dictionary) -> void:
	var weight := _left_grip if side == &"Left" else _right_grip
	if side == &"Left" and weight > 0.0:
		for bone: int in _palm_scales:
			var ratio := _palm_scales[bone]
			var scale := pow(ratio, weight)
			target.set_bone_pose_scale(bone, Vector3.ONE * scale)
	var hold: Dictionary = _hold_turns.get(side, {}) if weight > 0.0 else {}
	if weight == 1.0 and not hold.is_empty():
		for bone: int in hold:
			target.set_bone_pose_rotation(bone, hold[bone])
		return
	var axis := frame.x.cross(frame.y).normalized()
	var chains: Array = _finger_chains.get(side, [])
	var names: PackedStringArray = _finger_names.get(side, PackedStringArray())
	for index: int in chains.size():
		var chain: PackedInt32Array = chains[index]
		var finger_amount := amount
		if index < names.size() and single.has(names[index]):
			finger_amount = clampf(float(single[names[index]]), 0.0, 1.0)
		# Modular hands have an extra palm bone before the first curling joint.
		var parent_global := hand_global * _finger_parents[chain[0]]
		var joint := 0
		for bone: int in chain:
			var rest := _rest_turns[bone]
			var angle: float = CURL_ANGLES[mini(joint, CURL_ANGLES.size() - 1)] * finger_amount
			if side == &"Right" and _spin_weight > 0.0:
				# Keep the fingertip straight through the hole and fan the other digits away.
				if names[index] == "Index" and joint > 0:
					angle *= 1.0 - _spin_weight
					if _balancing and joint == 1:
						rest = rest.slerp(_index_extended, _spin_weight)
						if _index_end >= 0:
							var tip := target.get_bone_pose_rotation(_index_end)
							target.set_bone_pose_rotation(_index_end, tip.slerp(_pad_extended, _spin_weight))
				elif names[index] != "Index" and joint == 0 and not _balancing:
					angle -= 0.32 * _spin_weight
			var local := (Quaternion(parent_global.inverse() * axis, angle) * rest).normalized()
			target.set_bone_pose_rotation(bone, local)
			parent_global = parent_global * local
			joint += 1
	var thumb_amount := clampf(float(single.get("Thumb", amount * THUMB_SHARE)), 0.0, 1.0)
	var little_side := frame.z.normalized() * (-1.0 if side == &"Right" else 1.0)
	_curl_thumb(target, side, hand_global, frame.y.normalized(), little_side, thumb_amount)
	for bone: int in hold:
		target.set_bone_pose_rotation(bone, target.get_bone_pose_rotation(bone).slerp(hold[bone], weight))


## Seed the motion with the fitted grip. A hand stays on that grip until its
## action explicitly reaches for something else, including during draw and recovery.
func hold_firearm(id: StringName, points: Dictionary[StringName, Vector3],
		frames: Dictionary[StringName, Basis]) -> void:
	if not WeaponModels.GRIPS.has(id):
		return
	if _rest_gun != id:
		_cache_grip(id, WeaponModels.GRIPS[id].has("left"))
	_left_grip = 1.0
	_right_grip = 1.0
	points[&"Left"] += _ready_offsets[&"Left"]
	points[&"Right"] += _ready_offsets[&"Right"]
	for side: StringName in _ready_frames:
		frames[side] = _ready_frames[side]


## Release cues may overlap (e.g. letting go to inspect a pistol). The larger
## release wins. A later frame always starts from the fitted pose again.
func release_grip(side: StringName, amount: float) -> void:
	var remaining := 1.0 - clampf(amount, 0.0, 1.0)
	if side == &"Left":
		_left_grip = minf(_left_grip, remaining)
	else:
		_right_grip = minf(_right_grip, remaining)


## Keep the contact points on the weapon while turning each wrist about the
## knuckles. Finger rotations and palm offsets only change on weapon switches.
func _cache_grip(id: StringName, rifle: bool) -> void:
	_palm_scales.clear()
	_rest_gun = id
	_hold_turns.clear()
	_ready_frames.clear()
	_ready_offsets.clear()
	_ready_offsets[&"Left"] = WeaponModels.HOLD_OFFSETS[id] + WeaponModels.palm_clearance(id, &"Left", _index_end >= 0)
	_ready_offsets[&"Right"] = WeaponModels.palm_clearance(id, &"Right", _index_end >= 0)
	if rifle:
		var slope := 0.17 if id == &"wpn_l118a1" else 0.36
		var rake := 0.39 if id in [&"wpn_sks", &"wpn_m24"] else 0.29
		_ready_frames[&"Left"] = WeaponModels.hand_basis(Vector3(0.72, slope, -0.82), Vector3.UP)
		_ready_frames[&"Right"] = WeaponModels.hand_basis(Vector3(-0.07, rake, -1), Vector3.LEFT)
	else:
		_ready_frames[&"Left"] = WeaponModels.hand_basis(Vector3(0.04, 0.08, -1), Vector3.RIGHT)
	var original := WeaponModels.hand_frames(id)
	original[&"Left"] = WeaponModels.hand_basis(Vector3(1, 0.1, -0.36), Vector3.UP)
	for side: StringName in [&"Right", &"Left"]:
		if first_person and rifle and side == &"Left" and _has_modular_palm(id):
			_modular_support(id)
			continue
		var correction := Transform3D.IDENTITY
		if rifle:
			var pivot := Vector3(0.034, -0.046, 0) if side == &"Left" else Vector3(0.032, -0.045, 0.014)
			var shift := original[side] * pivot - _ready_frames[side] * pivot
			_ready_offsets[side] += shift
			correction.basis = _ready_frames[side].inverse() * original[side]
			correction.origin = pivot - correction.basis * pivot
		if _hand_rest_frame.has(side):
			_hold_turns[side] = _finger_pose(side, WeaponModels.hold_angles(id, side), correction)
	if first_person and _index_end < 0 and rifle and VIEW_SUPPORT.has(id):
		# Roll the fitted hand as one piece before motion blends away from it.
		var roll := Basis(Vector3.FORWARD, deg_to_rad(18.0 if id in [&"wpn_ak47", &"wpn_m14_ebr"] else 20.0))
		var offset: Vector3 = _ready_offsets[&"Left"]
		offset.x += WeaponModels.GRIPS[id].left.x
		var shift_mm: Vector3 = VIEW_SUPPORT[id]
		_ready_offsets[&"Left"] = roll * offset + shift_mm * 0.001 - Vector3.RIGHT * WeaponModels.GRIPS[id].left.x
		_ready_frames[&"Left"] = roll * _ready_frames[&"Left"]


func _has_modular_palm(id: StringName) -> bool:
	if _index_end < 0 or not SUPPORT_LANDMARKS.has(id) or not _hand_rest_frame.has(&"Left"):
		return false
	if _thumb_chains[&"Left"].size() != 3 or _finger_names[&"Left"] != PackedStringArray(FINGERS):
		return false
	var target := get_skeleton()
	for i in 4:
		var chain: PackedInt32Array = _finger_chains[&"Left"][i]
		var end := target.find_bone(("Pinky" if i == 3 else FINGERS[i]) + "4.L")
		if chain.size() != 2 or end < 0 or _parents[end] != chain[1]:
			return false
	return true


## Rebuild the glove from the wrist out. The modular rig has an extra bone
## between the wrist and each knuckle. Shorten that span without shrinking
## the finger or changing how the glove attaches to the sleeve.
func _modular_support(id: StringName) -> void:
	var target := get_skeleton()
	var pose: Array = SUPPORT_LANDMARKS[id]
	var wrist: Vector3 = pose[0] * 0.001
	var middle: Vector3 = pose[2][0]
	var across: Vector3 = pose[1][0] - pose[4][0]
	var frame := WeaponModels.hand_basis(middle, middle.cross(across))
	var hand := frame * _hand_rest_frame[&"Left"].inverse()
	_ready_frames[&"Left"] = frame
	_ready_offsets[&"Left"] = wrist + hand * _grip_point[&"Left"] - WeaponModels.GRIPS[id].left
	var turns := {}
	for i in 5:
		var axes: Array = pose[i + 1]
		var chain: PackedInt32Array = _thumb_chains[&"Left"].duplicate()
		if i < 4:
			chain = _finger_chains[&"Left"][i].duplicate()
			chain.insert(0, _parents[chain[0]])
			chain.append(target.find_bone(("Pinky" if i == 3 else FINGERS[i]) + "4.L"))
		var parent := hand.get_rotation_quaternion()
		for j in chain.size():
			var bone := chain[j]
			var along := _rest_origins[chain[j + 1]].normalized() if j + 1 < chain.size() else Vector3.UP
			var rest := parent * _rest_turns[bone]
			var direction: Vector3 = axes[j]
			if j == 0:
				direction = direction * 0.001 - hand * _rest_origins[bone]
				var ratio := direction.length() / _rest_origins[chain[1]].length()
				_palm_scales[bone] = ratio
				_palm_scales[chain[1]] = 1.0 / ratio
			var turn := (Quaternion(rest * along, direction.normalized()) * rest).normalized()
			turns[bone] = (parent.inverse() * turn).normalized()
			parent = turn
	_hold_turns[&"Left"] = turns


## Directions are absolute angles in the plane from knuckles toward the palm.
## This keeps the pad tangent to the grip instead of curling back into the fist.
func _finger_pose(side: StringName, angles: Dictionary, correction: Transform3D) -> Dictionary:
	var turns := {}
	var target := get_skeleton()
	var rifle := WeaponModels.GRIPS[_rest_gun].has("left")
	var hand_inverse := target.get_bone_global_rest(target.find_bone(String(side) + "Hand")).affine_inverse()
	var fits := WeaponModels.MODULAR_FIT if _index_end >= 0 else WeaponModels.STANDARD_FIT
	var adjustments: Dictionary = fits.get(_rest_gun, {})
	var chains: Array = _finger_chains[side]
	for i: int in chains.size():
		var name_in_rig := _finger_names[side][i]
		var chain: PackedInt32Array = chains[i].duplicate()
		var end := target.find_bone(("Pinky" if name_in_rig == "Little" else name_in_rig) + ("4.R" if side == &"Right" else "4.L"))
		if end >= 0 and _parents[end] == chain[-1]:
			chain.append(end)
		var parent := _hand_rest_frame[side].get_rotation_quaternion().inverse() * _finger_parents[chain[0]]
		var bends: Vector3 = angles[name_in_rig]
		var start := _hand_rest_frame[side].inverse() * (hand_inverse * target.get_bone_global_rest(chain[0]).origin - _grip_point[side])
		var error := correction * start - start
		for j: int in chain.size():
			var bone := chain[j]
			var along := _rest_origins[chain[j + 1]].normalized() if j + 1 < chain.size() else Vector3.UP
			var rest := parent * _rest_turns[bone]
			var angle := deg_to_rad(bends[mini(j, 2)])
			var lift := 0.0
			if side == &"Right" and name_in_rig == "Index":
				lift = -float(WeaponModels.GRIPS[_rest_gun]["rake"]) * 0.96
				if _index_end < 0:
					angle -= 0.062
				if _rest_gun == &"wpn_m24":
					lift -= 0.13 if j == 0 else 0.21
			elif side == &"Left" and not rifle:
				# Fan the four fingers around the outside of the firing hand.
				lift = 0.065 if name_in_rig == "Index" else -0.01 * i
			elif side == &"Left":
				# Lay the fingertips diagonally along the rail.
				lift = -0.46 + i * 0.075 - (0.53 if j == 2 else 0.0)
				angle += 0.3 * lift
			var direction := Vector3(cos(angle), sin(angle), lift).normalized()
			if rifle:
				var length := _rest_origins[chain[j + 1]].length() if j + 1 < chain.size() else 0.03
				# Carry any remaining contact error to the next joint, preserving bone lengths.
				var intended := correction.basis * direction * length
				direction = (intended + error * 0.82).normalized()
				error += intended - direction * length
			var turn := (Quaternion(rest * along, direction) * rest).normalized()
			turns[bone] = (parent.inverse() * turn).normalized()
			parent = turn
		_fit_digit(turns, chain, adjustments.get(String(side) + name_in_rig, []))
	# Oppose the thumb across the backstrap, or rest it lengthwise on the support side.
	var thumb := _thumb_chains[side]
	var axes := WeaponModels.thumb_directions(_rest_gun, side, _index_end >= 0)
	var parent := _hand_rest_frame[side].get_rotation_quaternion().inverse()
	if rifle and not thumb.is_empty():
		var base := _hand_rest_frame[side].inverse() * (hand_inverse * target.get_bone_global_rest(thumb[0]).origin - _grip_point[side])
		var error := correction * base - base
		for j: int in thumb.size():
			var length := _rest_origins[thumb[j + 1]].length() if j + 1 < thumb.size() else 0.03
			var intended := correction.basis * axes[j].normalized() * length
			axes[j] = (intended + error).normalized()
			error += intended - axes[j] * length
	for j: int in thumb.size():
		var bone := thumb[j]
		var along := _rest_origins[thumb[j + 1]].normalized() if j + 1 < thumb.size() else Vector3.UP
		var rest := parent * _rest_turns[bone]
		var turn := (Quaternion(rest * along, axes[j].normalized()) * rest).normalized()
		turns[bone] = (parent.inverse() * turn).normalized()
		parent = turn
	_fit_digit(turns, thumb, adjustments.get(String(side) + "Thumb", []))
	return turns


static func _fit_digit(turns: Dictionary, chain: PackedInt32Array, angles: Array) -> void:
	if angles.is_empty() or chain.size() != 3:
		return
	var across: Vector3 = angles[0] * PI / 180.0
	var bend: Vector3 = angles[1] * PI / 180.0
	for j: int in chain.size():
		var local: Quaternion = turns[chain[j]]
		turns[chain[j]] = (local * Quaternion(Vector3.RIGHT, across[j]) * Quaternion(Vector3.BACK, bend[j])).normalized()


## Bends a hand's thumb in by [param amount] (model space: [param palm] out of the palm,
## [param little_side] toward the little finger): each bone turns its own length toward a mix of
## the two (see [constant THUMB_TOWARD_PALM]), so the thumb folds over whatever the hand holds
## whichever way the rig built it.
func _curl_thumb(target: Skeleton3D, side: StringName, hand_global: Quaternion, palm: Vector3, little_side: Vector3,
		amount: float) -> void:
	var thumb: PackedInt32Array = _thumb_chains.get(side, PackedInt32Array())
	var parent_global := hand_global
	for joint: int in thumb.size():
		var bone := thumb[joint]
		var rest := target.get_bone_rest(bone).basis.get_rotation_quaternion()
		var along := target.get_bone_rest(thumb[joint + 1]).origin if joint + 1 < thumb.size() 			else rest.inverse() * target.get_bone_rest(bone).origin
		var direction := (parent_global * rest) * along
		var weight: float = THUMB_TOWARD_PALM[mini(joint, THUMB_TOWARD_PALM.size() - 1)]
		var axis := direction.cross(palm * weight + little_side * (1.0 - weight * 0.5))
		if axis.length() < 0.000001:
			target.set_bone_pose_rotation(bone, rest)
			parent_global = parent_global * rest
			continue
		var angle: float = THUMB_ANGLES[mini(joint, THUMB_ANGLES.size() - 1)] * amount
		var local := (Quaternion(parent_global.inverse() * axis.normalized(), angle) * rest).normalized()
		target.set_bone_pose_rotation(bone, local)
		parent_global = parent_global * local


## An orthonormal basis from a frame's x (forward) and y (palm), keeping x exact.
static func _frame(frame: Basis) -> Basis:
	var forward := frame.x.normalized()
	var palm := (frame.y - forward * frame.y.dot(forward)).normalized()
	return Basis(forward, palm, forward.cross(palm))


## Each hand's rest frame, grip point and finger chains, from where its knuckles are at rest.
##
## Rigs disagree on where a finger starts: on most the Proximal bone sits at the knuckle, but the
## modular rig starts every finger's Proximal bone at one point beside the wrist (a palm bone) and
## its knuckles are a joint further out. So a finger's knuckle is its first joint at least
## [constant KNUCKLE_SHARE] of the way out to its last joint; the hand's direction, its sideways
## line and the grip come from those knuckles, and only the joints from the knuckle out curl.
func _find_hands(target: Skeleton3D) -> void:
	_index_segment = Vector3.ZERO
	_hand_rest_frame.clear()
	_grip_point.clear()
	_palm_scales.clear()
	_rest_gun = &""
	_hold_turns.clear()
	_finger_parents.clear()
	_finger_chains.clear()
	_finger_names.clear()
	_thumb_chains.clear()
	for side: String in ["Left", "Right"]:
		var hand := target.find_bone(side + "Hand")
		if hand < 0:
			continue
		var to_hand := target.get_bone_global_rest(hand).affine_inverse()
		var knuckles: Dictionary[String, Vector3] = {}
		var chains: Array[PackedInt32Array] = []
		var names := PackedStringArray()
		for finger: String in FINGERS:
			var joints := PackedInt32Array()
			for joint: String in JOINTS:
				var bone := target.find_bone(side + finger + joint)
				if bone >= 0:
					joints.append(bone)
			if joints.is_empty():
				continue
			var reach_out := (to_hand * target.get_bone_global_rest(joints[joints.size() - 1]).origin).length()
			var chain := PackedInt32Array()
			for bone: int in joints:
				var at := to_hand * target.get_bone_global_rest(bone).origin
				if chain.is_empty() and at.length() < reach_out * KNUCKLE_SHARE:
					continue
				if chain.is_empty():
					knuckles[finger] = at
				chain.append(bone)
			if not chain.is_empty():
				var parent := target.get_bone_parent(chain[0])
				_finger_parents[chain[0]] = (to_hand * target.get_bone_global_rest(parent)).basis.orthonormalized().get_rotation_quaternion()
				chains.append(chain)
				names.append(finger)
		_finger_chains[StringName(side)] = chains
		_finger_names[StringName(side)] = names
		var thumb := PackedInt32Array()
		for joint: String in THUMB_JOINTS:
			var bone := target.find_bone(side + "Thumb" + joint)
			if bone >= 0:
				thumb.append(bone)
		_thumb_chains[StringName(side)] = thumb
		if not knuckles.has("Index") or not knuckles.has("Little"):
			continue
		var middle: Vector3 = knuckles.get("Middle", (knuckles["Index"] + knuckles["Little"]) * 0.5)
		var forward := middle.normalized()
		var across: Vector3 = knuckles["Index"] - knuckles["Little"]
		if across.length() < 0.0001 or forward.length() < 0.0001:
			continue
		# Handedness: with the index finger's knuckle ahead of the little finger's, the palm faces
		# forward x across on a left hand and across x forward on a right hand.
		var palm := (forward.cross(across) if side == "Left" else across.cross(forward)).normalized()
		palm = (palm - forward * palm.dot(forward)).normalized()
		_hand_rest_frame[StringName(side)] = Basis(forward, palm, forward.cross(palm))
		_grip_point[StringName(side)] = middle * GRIP_ALONG + palm * middle.length() * GRIP_OUT
		if side == "Right":
			var index_chain := chains[names.find("Index")]
			if index_chain.size() >= 2:
				var tip := to_hand * target.get_bone_global_rest(index_chain[1]).origin
				var local := _hand_rest_frame[&"Right"].inverse()
				_index_base = local * (knuckles["Index"] - _grip_point[&"Right"])
				_index_segment = local * (tip - knuckles["Index"])
				var distal := index_chain[1]
				var axis := _rest_origins[distal].normalized()
				var turn := _rest_turns[distal]
				_index_end = target.find_bone("Index4.R")
				if _index_end >= 0 and _parents[_index_end] == distal:
					var next := _rest_origins[_index_end].normalized()
					_index_extended = (Quaternion(turn * next, axis) * turn).normalized()
					var pad := Vector3(-0.000994, 0.033414, 0.003605).normalized()
					var rest := _rest_turns[_index_end]
					_pad_extended = (Quaternion(rest * pad, next) * rest).normalized()
					_index_reach = _index_segment.length() + _rest_origins[_index_end].length() + 1.07 * _index_segment.length()
				else:
					_index_end = -1
					_index_extended = (Quaternion(turn * Vector3.UP, axis) * turn).normalized()
					_index_reach = 1.96 * _index_segment.length()


## Seat the spinning item along the curled index segment, accounting for each rig's proportions.
func hook_index(points: Dictionary[StringName, Vector3], frames: Dictionary[StringName, Basis],
		pivot: Vector3, weight: float, curl: float, balance: bool = false) -> void:
	if weight <= 0.0 or _index_segment.is_zero_approx():
		return
	_spin_weight = weight
	_balancing = balance
	var frame := frames[&"Right"]
	var segment := Basis(Vector3.BACK, CURL_ANGLES[0] * curl) * _index_segment
	var hooked := frame * Basis(Quaternion(segment.normalized(), Vector3.UP))
	if balance:
		# The pistol lies on its side. Point the index up at the underside of the slide.
		hooked = WeaponModels.hand_basis(Vector3.RIGHT, Vector3.FORWARD) * Basis(Quaternion(segment.normalized(), Vector3.RIGHT))
	var contact := segment.normalized() * _index_reach if balance else segment * 0.82
	var offset := hooked * (_index_base + contact) * get_skeleton().global_basis.get_scale().abs().x
	points[&"Right"] = points[&"Right"].lerp(pivot - offset, weight)
	frames[&"Right"] = frame.slerp(hooked, weight).orthonormalized()


## The bones the upper-body layer poses: the spine and everything above it.
func _find_upper_bones(target: Skeleton3D) -> void:
	_upper.clear()
	var spine := target.find_bone(&"Spine")
	if spine < 0:
		return
	for bone: int in target.get_bone_count():
		if bone == spine or _is_ancestor(target, spine, bone):
			_upper[bone] = true
	_twist_share.clear()
	var spine_chain: Array[int] = []
	for bone_name: StringName in [&"Spine", &"Chest", &"UpperChest"]:
		var bone := target.find_bone(bone_name)
		if bone >= 0:
			spine_chain.append(bone)
	var neck := target.find_bone(&"Neck")
	var head := target.find_bone(&"Head")
	for bone: int in _upper:
		if spine_chain.has(bone):
			_twist_share[bone] = float(spine_chain.find(bone) + 1) / spine_chain.size()
		elif bone == neck or bone == head or (neck >= 0 and _is_ancestor(target, neck, bone)) 				or (head >= 0 and _is_ancestor(target, head, bone)):
			_twist_share[bone] = 0.0
		else:
			_twist_share[bone] = 1.0


## The hips' drop actually used (limited by the leg length).
func crouch_amount_metres() -> float:
	return clampf(crouch_drop, 0.0, _leg_length * MAX_CROUCH_SHARE)


## How far the thighs swing forward for the current [member crouch_drop] (radians): with thigh
## and shin swung by the same angle the hips drop by leg length × (1 − cos angle) above the feet.
func crouch_angle() -> float:
	if _leg_length <= 0.0 or crouch_drop <= 0.0:
		return 0.0
	return acos(clampf(1.0 - crouch_amount_metres() / _leg_length, -1.0, 1.0))


func _find_crouch_bones(target: Skeleton3D) -> void:
	_thighs = PackedInt32Array()
	_shins = PackedInt32Array()
	_leaning.clear()
	_leg_length = 0.0
	for side: String in ["Left", "Right"]:
		var thigh := target.find_bone(side + "UpperLeg")
		var shin := target.find_bone(side + "LowerLeg")
		var foot := target.find_bone(side + "Foot")
		if thigh < 0 or shin < 0 or foot < 0:
			continue
		_thighs.append(thigh)
		_shins.append(shin)
		var length := target.get_bone_global_rest(thigh).origin.distance_to(target.get_bone_global_rest(shin).origin) 			+ target.get_bone_global_rest(shin).origin.distance_to(target.get_bone_global_rest(foot).origin)
		_leg_length = length if _leg_length <= 0.0 else minf(_leg_length, length)
	# Only the spine leans: arms, neck and head keep the clip's directions, so the aim and the
	# gaze stay level while the torso bends forward.
	for bone_name: StringName in [&"Spine", &"Chest", &"UpperChest"]:
		var bone := target.find_bone(bone_name)
		if bone >= 0:
			_leaning[bone] = true


## Where the target's hips go: their rest position plus the source hips' movement, scaled by hip
## height and turned into the target's space.
func _hips_position(target: Skeleton3D) -> Vector3:
	var rest_position := target.get_bone_global_rest(_hips_target).origin if _hips_target >= 0 else Vector3.ZERO
	if _hips_target < 0 or _hips_source < 0:
		return rest_position
	var moved := source.get_bone_global_pose(_hips_source).origin - source.get_bone_global_rest(_hips_source).origin
	var world_offset := source.global_transform.basis * moved * _hips_scale
	return rest_position + target.global_transform.basis.inverse() * world_offset


## Finds mapped bones whose parent is not the bone the profile hangs them from (or an ancestor of
## it): they get re-placed from that anchor every frame.
func _find_detached(target: Skeleton3D) -> void:
	_anchor_of.clear()
	_anchor_offset.clear()
	for bone: int in target.get_bone_count():
		var index := _profile.find_bone(target.get_bone_name(bone))
		if index < 0:
			continue
		var anchor := -1
		var up := _profile.get_bone_parent(index)
		while not up.is_empty() and anchor < 0:
			anchor = target.find_bone(up)
			up = _profile.get_bone_parent(_profile.find_bone(up))
		if anchor < 0 or _is_ancestor(target, anchor, bone):
			continue
		var anchor_rest := target.get_bone_global_rest(anchor)
		_anchor_of[bone] = anchor
		_anchor_offset[bone] = anchor_rest.basis.get_rotation_quaternion().inverse() * (target.get_bone_global_rest(bone).origin - anchor_rest.origin)


static func _is_ancestor(skeleton: Skeleton3D, ancestor: int, bone: int) -> bool:
	var current := skeleton.get_bone_parent(bone)
	while current >= 0:
		if current == ancestor:
			return true
		current = skeleton.get_bone_parent(current)
	return false


## The profile bone [param bone_name] points at, present in both skeletons, or "" when there is
## none: the profile's named tail, else its only child, walking down single-child chains past bones
## one of the rigs lacks (Spine -> Chest -> UpperChest). Bones with several children (UpperChest,
## Head) or none follow their parent's alignment.
func _tail(bone_name: StringName, a: Skeleton3D, b: Skeleton3D) -> StringName:
	var index := _profile.find_bone(bone_name)
	if index < 0:
		return &""
	var next := _profile.get_bone_tail(index)
	if next.is_empty():
		next = _only_child(bone_name)
	while not next.is_empty():
		if a.find_bone(next) >= 0 and b.find_bone(next) >= 0:
			return next
		next = _only_child(next)
	return &""


func _only_child(bone_name: StringName) -> StringName:
	var found: StringName = &""
	for index: int in _profile.bone_size:
		if _profile.get_bone_parent(index) == bone_name:
			if not found.is_empty():
				return &""
			found = _profile.get_bone_name(index)
	return found


## Rotation that turns directions in [param from]'s model space into [param to]'s.
static func _rotation_between(from: Skeleton3D, to: Skeleton3D) -> Quaternion:
	var relative := to.global_transform.affine_inverse() * from.global_transform
	return relative.basis.orthonormalized().get_rotation_quaternion()


## Bones ordered so every bone comes after its parent and after its anchor (if detached).
static func _parent_first(skeleton: Skeleton3D, anchors: Dictionary[int, int]) -> PackedInt32Array:
	var order := PackedInt32Array()
	var placed: Dictionary[int, bool] = {}
	for bone: int in skeleton.get_bone_count():
		_place(skeleton, bone, anchors, placed, order)
	return order


static func _place(skeleton: Skeleton3D, bone: int, anchors: Dictionary[int, int], placed: Dictionary[int, bool], order: PackedInt32Array) -> void:
	if placed.has(bone):
		return
	placed[bone] = true
	var parent := skeleton.get_bone_parent(bone)
	if parent >= 0:
		_place(skeleton, parent, anchors, placed, order)
	if anchors.has(bone):
		_place(skeleton, anchors[bone], anchors, placed, order)
	order.append(bone)
