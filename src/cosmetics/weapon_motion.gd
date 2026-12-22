extends RefCounted
## Presentation curves in camera space, normalised to the existing equip/reload clocks.
## Draw: entry angle, sweep via angle, lateral offset (m), time of catch, lift.
const DRAWS: Dictionary[StringName, Array] = {
	&"wpn_ak47": [Vector3(-48, 24, -39), Vector3(4, 9, -24), -0.16, 0.76, 0.032],
	&"wpn_m4a1": [Vector3(-32, -22, 28), Vector3(9, -5, 12), 0.11, 0.69, 0.018],
	&"wpn_desert_eagle": [Vector3(54, 14, -60), Vector3(28, 5, -18), 0.13, 0.78, 0.041],
	&"wpn_g17": [Vector3(-62, 4, 22), Vector3(-6, 0, 10), 0.045, 0.58, 0.012],
	&"wpn_m1911": [Vector3(-35, 38, -56), Vector3(17, 17, -34), -0.11, 0.72, 0.029],
	&"wpn_mk23": [Vector3(-28, 29, 16), Vector3(6, 20, 9), -0.075, 0.81, 0.016],
	&"wpn_l118a1": [Vector3(-18, -23, 50), Vector3(-8, -9, 23), 0.15, 0.83, 0.011],
	&"wpn_m24": [Vector3(-44, 18, -12), Vector3(3, 10, -8), -0.055, 0.77, 0.022],
	&"wpn_sks": [Vector3(-26, 32, -45), Vector3(13, 15, -12), -0.125, 0.74, 0.027],
	&"wpn_m14_ebr": [Vector3(-49, -12, 31), Vector3(-4, 11, 34), 0.08, 0.8, 0.02],
	&"knf_combat": [Vector3(-65, -38, -40), Vector3(9, 8, -26), 0.14, 0.66, 0.033],
	&"knf_bayonet": [Vector3(53, 42, 28), Vector3(24, 31, 6), -0.18, 0.78, 0.05],
	&"knf_butterfly": [Vector3(-80, 12, 58), Vector3(34, 7, -24), -0.065, 0.82, 0.037],
	&"knf_karambit": [Vector3(-29, 22, -83), Vector3(13, -11, 34), 0.075, 0.73, 0.02],
	&"knf_nomad": [Vector3(-38, -17, 65), Vector3(32, 24, 19), 0.12, 0.79, 0.043],
	&"knf_skeleton": [Vector3(40, -35, -69), Vector3(-13, 26, 37), -0.13, 0.7, 0.028],
	&"knf_t_dagger": [Vector3(-16, 37, 18), Vector3(-8, -14, 4), -0.095, 0.6, 0.014],
}

## Working angle, insertion time, final wrist action, loading point relative to firing grip.
const LOADS: Dictionary[StringName, Array] = {
	&"wpn_ak47": [Vector3(13, 29, -12), 0.61, Vector3(-3, 15, -4), Vector3(0, -0.06, -0.185)],
	&"wpn_m4a1": [Vector3(12, 21, -26), 0.55, Vector3(6, 8, -12), Vector3(0, -0.05, -0.16)],
	&"wpn_desert_eagle": [Vector3(35, 15, -29), 0.66, Vector3(16, 13, 13), Vector3(0, -0.09, 0)],
	&"wpn_g17": [Vector3(21, 6, -18), 0.52, Vector3(7, -5, -9), Vector3(0, -0.075, 0)],
	&"wpn_m1911": [Vector3(29, 27, -41), 0.59, Vector3(10, 12, 18), Vector3(0, -0.082, 0)],
	&"wpn_mk23": [Vector3(18, 32, -22), 0.64, Vector3(12, 18, 6), Vector3(0, -0.08, -0.015)],
	&"wpn_l118a1": [Vector3(-7, 22, -44), 0.58, Vector3(-4, 11, 34), Vector3(0, -0.065, -0.17)],
	&"wpn_m24": [Vector3(-11, 17, 36), 0.68, Vector3(3, 15, 26), Vector3(0, 0.07, -0.15)],
	&"wpn_sks": [Vector3(5, 28, 28), 0.63, Vector3(10, 8, 22), Vector3(0, 0.09, -0.19)],
	&"wpn_m14_ebr": [Vector3(10, 33, -32), 0.65, Vector3(-5, 22, 20), Vector3(0, -0.04, -0.18)],
}


static func draw(id: StringName, t: float) -> Transform3D:
	var curve := DRAWS[id]
	var catch_time := minf(float(curve[3]), 0.72)
	var rise := smoothstep(0.0, catch_time, t)
	var settle := 1.0 - smoothstep(catch_time, 0.915, t)
	var arc := sin(PI * rise)
	var turn := (curve[0] as Vector3).lerp(curve[1], smoothstep(0.0, 0.45, t))
	turn = turn.lerp(Vector3(2, 0, -2), smoothstep(0.45, catch_time, t)) * settle
	var pos := Vector3(float(curve[2]) * (1.0 - rise), lerpf(-0.31, float(curve[4]), rise) * settle, -0.045 * arc)
	return Transform3D(Basis.from_euler(turn * PI / 180.0), pos)


static func reload_pose(id: StringName, t: float) -> Transform3D:
	var curve := LOADS[id]
	var seat: float = curve[1]
	var lift := smoothstep(0.0, 0.19, t) * (1.0 - smoothstep(0.79, 1.0, t))
	var finish := smoothstep(seat + 0.04, 0.81, t)
	var tap := smoothstep(seat - 0.045, seat, t) * (1.0 - smoothstep(seat, seat + 0.085, t))
	var turn := (curve[0] as Vector3).lerp(curve[2], finish) * lift
	var pos := Vector3(-0.06 + 0.018 * sin(t * TAU), 0.048 + 0.018 * tap, 0.028 * finish) * lift
	turn.x += tap * 4.0
	return Transform3D(Basis.from_euler(turn * PI / 180.0), pos)


## Grip centres measured in each imported weapon's local space.
const CONTACT: Dictionary[StringName, Vector3] = {
	&"wpn_ak47": Vector3(0,-0.079,-0.024), &"wpn_m4a1": Vector3(0,-0.081,-0.018),
	&"wpn_m14_ebr": Vector3(-0.002,-0.073,0.097), &"wpn_l118a1": Vector3(-0.013,-0.067,0.117),
	&"wpn_m24": Vector3(-0.009,-0.069,0.145), &"wpn_sks": Vector3(-0.008,-0.023,0.018),
	&"wpn_g17": Vector3(0,-0.074,0.065), &"wpn_m1911": Vector3(0,-0.06,0.072),
	&"wpn_desert_eagle": Vector3(0,-0.079,0.082), &"wpn_mk23": Vector3(0,-0.077,0.161),
}
const DROP: float = 0.295
const PICKUP: float = DROP + 0.07


static func extraction(id: StringName) -> Vector3:
	if not WeaponModels.GRIPS[id].has("left"):
		return Vector3(0, -0.135, 0.034)
	return Vector3(0, -0.16, -0.047 if id == &"wpn_ak47" else 0.0)


static func travel(id: StringName, t: float) -> Vector3:
	var seat: float = LOADS[id][1]
	var out := extraction(id)
	if t < DROP:
		return out * smoothstep(0.185, DROP, t)
	var fetch := smoothstep(DROP, seat - 0.105, t)
	var pouch := Vector3(-0.15, -0.33, 0.085)
	return pouch.lerp(out, fetch) * (1.0 - smoothstep(seat - 0.105, seat, t))


static func grip_weight(id: StringName, t: float) -> float:
	var seat: float = LOADS[id][1]
	return smoothstep(0.025, 0.155, t) * (1.0 - smoothstep(seat + 0.055, 0.935, t))


static func support(id: StringName, t: float, grips: Dictionary[StringName, Vector3]) -> Vector3:
	var point := CONTACT[id] + travel(id, t)
	if t >= DROP:
		point = (CONTACT[id] + extraction(id)).lerp(point, smoothstep(DROP, PICKUP, t))
	var w := grip_weight(id, t)
	# Clear the underside of the handguard before sweeping back to the well.
	var arc := Vector3(-0.058, -0.085, 0) if WeaponModels.GRIPS[id].has("left") else Vector3(-0.07, -0.044, 0)
	return grips[&"Left"].lerp(point, w) + arc * sin(PI * w)


## Shared hand frame and individual knuckle timing for the viewmodel and world rig.
static func grasp(id: StringName, t: float, grips: Dictionary[StringName, Vector3],
		frames: Dictionary[StringName, Basis], rig: CharacterRetargeter) -> void:
	if not LOADS.has(id) or t < 0.0:
		return
	var w := grip_weight(id, t)
	grips[&"Left"] = support(id, t, grips)
	rig.release_grip(&"Left", w)
	var pinch := WeaponModels.hand_basis(Vector3(0.32, 0.47, -1), Vector3(1, 0.08, 0.25))
	if id == &"wpn_ak47":
		pinch = ak_mag_grip()
	frames[&"Left"] = frames[&"Left"].slerp(pinch, w).orthonormalized()
	var seat: float = LOADS[id][1]
	var fingers := {}
	var delay := 0.0
	for finger: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
		var close := smoothstep(0.127 + delay, 0.18 + delay, t)
		var open := smoothstep(DROP - 0.036, DROP + 0.012, t)
		var catch := smoothstep(DROP + 0.037 + delay, DROP + 0.085 + delay, t)
		var release := smoothstep(seat + 0.018, seat + 0.101, t)
		var hold := close * (1.0 - open) + catch * (1.0 - release)
		var full := 0.63 if finger == "Thumb" else (0.72 if finger == "Index" else 0.87)
		# The rig blends these fingers with the support grip using the same
		# weight as the magazine reach. The firing hand never leaves its handle.
		fingers[finger] = lerpf(0.14, full, hold)
		delay += 0.003
	rig.finger_curls[&"Left"] = fingers


const GUARD := Vector3(0, 0.011, 0.014)
const BALANCE := Vector3(-0.015, 0.045, 0.0)
const SCOPE := Vector3(-0.012, 0.081, 0.13)
const CAN_CENTER := Vector3(0, 0.055, -0.125)


## Relative motion only during release. The base pose still drives the wrists.
static func flourish(id: StringName, t: float) -> Transform3D:
	if id == &"wpn_desert_eagle" and t > 0.385 and t < 0.605:
		var turn := Basis(Vector3.RIGHT, TAU * smoothstep(0.385, 0.605, t))
		return Transform3D(turn, GUARD - turn * GUARD)
	if id == &"wpn_g17" and t > 0.475 and t < 0.77:
		# Accelerate under the left fingers, coast, then lose speed before the fall.
		var u := (t - 0.475) / 0.295
		var turns := 3.0 * u * u - 2.0 * u * u * u
		var turn := Basis(Vector3.RIGHT, -2.0 * TAU * turns)
		return Transform3D(turn, BALANCE - turn * BALANCE)
	if id == &"wpn_l118a1" or id == &"wpn_m4a1":
		var carbine := id == &"wpn_m4a1"
		var u := clampf((t - 0.36) / 0.13 if carbine else (t - 0.71) / 0.08, 0.0, 1.0)
		var height := 4.0 * u * (1.0 - u)
		var roll := TAU * smoothstep(0.05, 0.95, u) if carbine else -0.29 * height
		return Transform3D(Basis(Vector3.BACK, roll), Vector3(0, 0.205, -0.036) * height)
	return Transform3D.IDENTITY


static func optic_pose(id: StringName, t: float) -> Transform3D:
	if id == &"wpn_m24":
		var out := 1.0 - smoothstep(0.1, 0.3, t) + smoothstep(0.64, 0.82, t)
		var push := smoothstep(0.32, 0.395, t) - smoothstep(0.4, 0.46, t)
		push += smoothstep(0.48, 0.55, t) - smoothstep(0.55, 0.64, t)
		var twist := 0.22 - 0.41 * smoothstep(0.4, 0.49, t) + 0.52 * smoothstep(0.56, 0.68, t)
		var turn := Basis(Vector3.UP, twist)
		return Transform3D(turn, SCOPE - turn * SCOPE + Vector3(-0.51 * out, 0.112 - 0.078 * push - 0.42 * out, 0.0))
	var lift := smoothstep(0.23, 0.34, t) - smoothstep(0.44, 0.53, t)
	var twist := Basis(Vector3.UP, 0.55 * lift)
	return Transform3D(twist, SCOPE - twist * SCOPE + Vector3(-0.08, 0.126, 0.024) * lift)


static func mag_pose(t: float) -> Transform3D:
	var pull := smoothstep(0.26, 0.35, t) - smoothstep(0.53, 0.62, t)
	var shake := sin((t - 0.35) * TAU * 12.0) * (smoothstep(0.33, 0.38, t) - smoothstep(0.49, 0.54, t))
	var turn := Basis(Vector3.FORWARD, 0.48 * shake)
	var center := CONTACT[&"wpn_ak47"]
	return Transform3D(turn, center - turn * center + Vector3(-0.047, -0.134, -0.038) * pull + Vector3.RIGHT * 0.032 * shake)


static func silencer_pose(t: float) -> Transform3D:
	var twist := smoothstep(0.26, 0.37, t) - smoothstep(0.49, 0.61, t)
	var pull := smoothstep(0.36, 0.47, t) - smoothstep(0.56, 0.625, t)
	var turn := Basis(Vector3.BACK, 0.78 * twist)
	return Transform3D(turn, CAN_CENTER - turn * CAN_CENTER + Vector3(0, 0.024, -0.089) * pull)


## Same contact and release timing on the viewmodel and spectators' rigs.
static func inspect_hands(id: StringName, t: float, size: Vector3, rig: CharacterRetargeter,
		points: Dictionary[StringName, Vector3], frames: Dictionary[StringName, Basis]) -> void:
	if t < 0.0:
		return
	var right := &"Right"
	var left := &"Left"
	# Rest the trigger finger alongside the slide while turning the pistol.
	if id in [&"wpn_m1911", &"wpn_desert_eagle", &"wpn_g17", &"wpn_mk23"]:
		var extend := smoothstep(0.0, 0.12, t) - smoothstep(0.87, 1.0, t)
		rig.finger_curls[right] = {"Index": lerpf(0.29, 0.1, extend)}
	if id == &"wpn_g17":
		glock_handoff(t, rig, points, frames)
	elif id in [&"knf_karambit", &"knf_skeleton", &"wpn_desert_eagle"]:
		var start := 0.1 if id == &"knf_karambit" else 0.12
		var end := 0.55 if id == &"knf_karambit" else 0.6
		var pivot := (InspectLibrary.sample(id, t)["pivot"] as Vector3) * size
		if id == &"wpn_desert_eagle":
			start = 0.385
			end = 0.605
			pivot = GUARD
		var hook := smoothstep(start - 0.095, start, t) - smoothstep(end, end + 0.09, t)
		rig.release_grip(right, hook)
		rig.hook_index(points, frames, pivot, hook, 1.0)
		var fingers: Dictionary = rig.finger_curls.get(right, {})
		for digit: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			var usual := 0.595 if digit == "Thumb" else 0.85
			var open := 1.0 if digit == "Index" else 0.04
			fingers[digit] = lerpf(float(fingers.get(digit, usual)), open, hook)
		rig.finger_curls[right] = fingers
	elif id == &"wpn_m4a1" or (id == &"wpn_l118a1" and t >= 0.65):
		var start := 0.36 if id == &"wpn_m4a1" else 0.71
		var end := 0.49 if id == &"wpn_m4a1" else 0.79
		var release := smoothstep(start - 0.034, start, t) - smoothstep(end, end + 0.043, t)
		# Release directly from the fitted grip into open hands during the toss.
		for side: StringName in [right, left]:
			rig.release_grip(side, release)
			rig.finger_curls[side] = {"Thumb": 0.1, "Index": 0.1, "Middle": 0.1, "Ring": 0.1, "Little": 0.1}
	elif id == &"wpn_mk23":
		var reach := smoothstep(0.06, 0.25, t) - smoothstep(0.67, 0.84, t)
		var hold := smoothstep(0.21, 0.26, t) - smoothstep(0.63, 0.69, t)
		rig.release_grip(left, reach)
		var can := silencer_pose(t)
		var seat := can * (CAN_CENTER + Vector3(-0.012, -0.009, 0.049))
		points[left] = points[left].lerp(seat, reach) + Vector3(-0.08, -0.11, 0) * sin(PI * reach)
		var grasp_frame := WeaponModels.hand_basis(Vector3(1, 0.12, 0), Vector3(-0.12, 1, 0))
		frames[left] = frames[left].slerp(can.basis * grasp_frame, reach).orthonormalized()
		var close := 1.0 - 0.84 * (smoothstep(0.04, 0.14, t) - smoothstep(0.77, 0.89, t)) + 0.64 * hold
		rig.finger_curls[left] = {"Thumb": close * 0.7, "Index": close, "Middle": close, "Ring": close, "Little": close}

	elif id in [&"wpn_l118a1", &"wpn_m24", &"wpn_m14_ebr", &"wpn_ak47"]:
		var mag := id == &"wpn_ak47"
		var wind := id == &"wpn_m14_ebr"
		var borrowed := id == &"wpn_m24"
		var start := 0.13 if borrowed else 0.23
		var end := 0.79 if borrowed else (0.63 if mag else 0.54)
		var approach_time := 0.13 if borrowed else 0.18
		var return_time := 0.17 if borrowed or mag or wind else 0.11
		var reach := smoothstep(start - approach_time, start, t) - smoothstep(end, end + return_time, t)
		rig.release_grip(left, reach)
		var move := mag_pose(t) if mag else optic_pose(id, t)
		var seat := CONTACT[id] if mag else SCOPE
		if wind:
			var ratchet := sin((t - 0.23) * TAU * 7.0) * (smoothstep(0.23, 0.26, t) - smoothstep(0.49, 0.54, t))
			seat = Vector3(-0.01, 0.105, 0.069)
			var twist := Basis(Vector3.UP, ratchet * 0.38)
			move = Transform3D(twist, seat - twist * seat)
		# Drop below the rail before crossing to the optic or magazine.
		var clear := Vector3(-0.135, -0.135 * (1.0 - reach), 0) * sin(PI * reach)
		points[left] = points[left].lerp(move * seat, reach) + clear
		if mag:
			# Keep the thumb on the same side throughout the return.
			frames[left] = frames[left].slerp(ak_mag_grip(), reach)
		else:
			# Turn the palm to the side before reaching over the top.
			var grip := WeaponModels.hand_basis(Vector3(1, 0.1, 0), Vector3.DOWN)
			var side := WeaponModels.hand_basis(Vector3(0.61, 0.05, -0.78), Vector3.RIGHT)
			var approach := frames[left].slerp(side, reach)
			frames[left] = approach.slerp(grip, reach).orthonormalized()
		frames[left] = Basis.IDENTITY.slerp(move.basis, reach) * frames[left]
		var curl := 1.0 - 0.75 * sin(PI * reach) - 0.21 * reach
		rig.finger_curls[left] = {"Thumb": curl * 0.7, "Index": curl, "Middle": curl, "Ring": curl, "Little": curl}
	elif id == &"wpn_sks":
		var play := smoothstep(0.21, 0.33, t) - smoothstep(0.64, 0.76, t)
		# Slide along the handguard without changing the wrap.
		points[left].z -= play * (0.065 + 0.065 * sin((t - 0.27) * TAU * 6.0))


static func ak_mag_grip() -> Basis:
	return WeaponModels.hand_basis(Vector3(0.62, 0.24, -0.78), Vector3(0.24, 0.92, 0.42))


## The unspun Glock pose measured from the original firing grip.
static func glock_pose(t: float, grip: Vector3) -> Transform3D:
	var key := InspectLibrary.sample(&"wpn_g17", t)
	var turn := Basis.from_euler((key["rot"] as Vector3) * PI / 180.0)
	return Transform3D(turn, (key["pos"] as Vector3) - turn * grip)


static func glock_handoff(t: float, rig: CharacterRetargeter, points: Dictionary[StringName, Vector3],
		frames: Dictionary[StringName, Basis]) -> void:
	var r := &"Right"
	var l := &"Left"
	var grip := points[r]
	var pose := glock_pose(t, grip)
	var inverse := pose.affine_inverse()
	# Catch the nose of the slide. Stay with it through the placement and push,
	# then clear the rotating pistol to the left.
	var take := smoothstep(0.015, 0.14, t)
	var leave := smoothstep(0.512, 0.578, t)
	var return_grip := smoothstep(0.86, 0.975, t)
	var receiver := glock_pose(clampf(t, 0.215, 0.512), grip)
	var push := flourish(&"wpn_g17", minf(t, 0.512))
	var nose := Vector3(0, 0.04, -0.064)
	var seat := receiver * (push * nose)
	var away := Vector3(-0.295, -0.065, 0.04)
	seat = seat.lerp(away, leave) + Vector3(-0.078, 0.016, -0.085) * sin(PI * leave)
	var catch_frame := WeaponModels.hand_basis(Vector3(0.9, 0.12, -0.5), Vector3(0.25, 1, 0))
	var carry := receiver.basis * push.basis * glock_pose(0.215, grip).basis.inverse() * catch_frame
	var reach := take * (1.0 - return_grip)
	rig.release_grip(l, reach)
	points[l] = points[l].lerp(inverse * seat, reach)
	var free := WeaponModels.hand_basis(Vector3(0.55, -0.5, -1), Vector3.RIGHT)
	frames[l] = frames[l].slerp(inverse.basis * carry.slerp(free, leave), reach).orthonormalized()
	var squeeze := smoothstep(0.19, 0.225, t) - smoothstep(0.51, 0.55, t)
	var curl := 0.16 + 0.63 * squeeze
	rig.finger_curls[l] = {"Thumb": curl * 0.68, "Index": curl, "Middle": curl, "Ring": curl, "Little": curl}

	# The right palm stays at launch while the gun travels. Set the finger upright
	# before the left hand lowers the slide. Hold that point still through the spin.
	var launch := glock_pose(0.115, grip)
	var catch_pose := glock_pose(0.855, grip)
	var release := smoothstep(0.106, 0.116, t) - smoothstep(0.848, 0.856, t)
	var point := smoothstep(0.172, 0.328, t) - smoothstep(0.77, 0.837, t)
	var normal := frames[r]
	var spin := glock_pose(0.46, grip)
	rig.hook_index(points, frames, BALANCE, point, 0.0, true)
	var upright := spin * points[r]
	var finger := spin.basis * frames[r]
	var waiting := launch if t < 0.6 else catch_pose
	var palm := (waiting * grip).lerp(upright, point)
	palm += Vector3(0.035, -0.07, 0) * sin(PI * point)
	var orientation := (waiting.basis * normal).slerp(finger, point)
	points[r] = grip.lerp(inverse * palm, release)
	frames[r] = normal.slerp(inverse.basis * orientation, release).orthonormalized()
	var open := smoothstep(0.093, 0.125, t) - smoothstep(0.835, 0.875, t)
	rig.release_grip(r, open)
	var fold := smoothstep(0.175, 0.32, t) - smoothstep(0.77, 0.82, t)
	var bend := lerpf(0.12, 0.90, fold)
	rig.finger_curls[r] = {"Index": 0.0, "Middle": bend,
		"Ring": bend + 0.03, "Little": bend + 0.05, "Thumb": lerpf(0.2, 0.67, fold)}
