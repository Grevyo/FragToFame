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
	&"wpn_ak47": [Vector3(17, 29, -38), 0.61, Vector3(-6, 15, 31), Vector3(0, -0.06, -0.185)],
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
	var catch_time: float = curve[3]
	var rise := smoothstep(0.0, catch_time, t)
	var settle := 1.0 - smoothstep(catch_time, 1.0, t)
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
	return grips[&"Left"].lerp(point, w) + Vector3(-0.045, -0.025, 0) * sin(PI * w)


## Shared hand frame and individual knuckle timing for the viewmodel and world rig.
static func grasp(id: StringName, t: float, grips: Dictionary[StringName, Vector3],
		frames: Dictionary[StringName, Basis], curls: Dictionary[StringName, Dictionary]) -> void:
	if not LOADS.has(id) or t < 0.0:
		return
	var w := grip_weight(id, t)
	grips[&"Left"] = support(id, t, grips)
	var pinch := WeaponModels.hand_basis(Vector3(0.32, 0.47, -1), Vector3(1, 0.08, 0.25))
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
		var rest := 0.7 if finger == "Thumb" else 1.0
		fingers[finger] = lerpf(rest, lerpf(0.14, full, hold), smoothstep(0.01, 0.09, t) * (1.0 - smoothstep(seat + 0.11, 0.96, t)))
		delay += 0.003
	curls[&"Left"] = fingers
	curls[&"Right"] = {"Index": lerpf(0.85, 0.17, w)}
