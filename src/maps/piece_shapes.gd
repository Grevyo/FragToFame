class_name PieceShapes
extends RefCounted
## Solid parts of "compound" catalogue pieces. A part is a Dictionary:
##   {"shape": "box" | "cylinder", "size": Vector3, "pos": Vector3 (part centre, relative to the
##    piece's bottom-centre origin), "rot": Vector3 (degrees), "mat": String (fixed material id,
##    "" = the piece's material)}
## For cylinders size.x is the diameter and size.y the height (axis along local Y before "rot").
## MapBuilder creates one mesh AND one identical collider per part, so collision always matches
## what the player sees. All measurements derive from the piece size and props, so resized
## pieces stay consistent.

const MIN_OPENING: float = 0.8
## Shapes of the "tree" piece ("form" prop).
const TREE_FORMS: Array[String] = ["conifer", "broadleaf", "poplar"]


static func parts(type: String, size: Vector3, props: Dictionary) -> Array[Dictionary]:
	match type:
		"doorway":
			return _opening(size, _opening_width(size, props, 1.4), _opening_height(size, props, 2.2), 0.0)
		"double_door":
			return _double_door(size, props)
		"arch":
			return _arch(size, props)
		"wall_window":
			return _opening(size, _opening_width(size, props, 1.6), _opening_height(size, props, 2.2),
				clampf(float(props.get("sill_height", 1.0)), 0.2, size.y - 0.6))
		"wall_parapet":
			return _parapet(size)
		"wall_battlement":
			return _battlement(size, props)
		"tower_round":
			return _tower(size)
		"catwalk":
			return _catwalk(size, props)
		"railing":
			return _railing(size)
		"gate_portcullis":
			return _portcullis(size, props)
		"pipe_run":
			return _pipe_run(size)
		"storage_tank":
			return _storage_tank(size)
		"banner":
			return _banner(size)
		"tree":
			return _tree(size, str(props.get("form", "conifer")))
		"shipping_container":
			return _container(size)
		"column":
			return [_cyl(minf(size.x, size.z), size.y, Vector3(0, size.y / 2.0, 0))]
		"crate_stack":
			return _crate_stack(size)
		"barrel":
			return [_cyl(minf(size.x, size.z), size.y, Vector3(0, size.y / 2.0, 0))]
		"barrel_cluster":
			return _barrel_cluster(size)
		"well":
			return _well(size)
		"kiln":
			return _kiln(size)
		"awning":
			return _awning(size)
		"pottery_jar":
			return _pottery_jar(size)
		"coopered_barrel":
			return _coopered_barrel(size)
		"braced_crate":
			return _braced_crate(size)
		"stone_bench":
			return _stone_bench(size)
		"market_shelf":
			return _market_shelf(size)
		"quay_fence":
			return _paling_fence(size, props)
		"freight_gate":
			return _freight_gate(size)
		"shutter_panel":
			return _shutter_panel(size, props)
		"signal_ball":
			var body := _turned_body(size, [Vector2(0.43,0.12), Vector2(0.47,0.62), Vector2(0.55,0.94),
				Vector2(0.62,1), Vector2(0.69,0.94), Vector2(0.77,0.62), Vector2(0.81,0.12)])
			body.append(_cyl(minf(size.x,size.z)*0.11, size.y, Vector3.UP * size.y * 0.5, "metal_dark"))
			return body
		"quay_clock":
			return [
				_cyl(1.26, 0.24, Vector3(0, 0.63, -0.03), "", Vector3(90, 0, 0)),
				_cyl(1.09, 0.035, Vector3(0, 0.63, 0.095), "limestone", Vector3(90, 0, 0)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(0.0, 1.07, 0.119), "metal_dark"),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(0.22, 1.0111, 0.119), "metal_dark", Vector3(0, 0, -30)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(0.3811, 0.85, 0.119), "metal_dark", Vector3(0, 0, -60)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(0.44, 0.63, 0.119), "metal_dark", Vector3(0, 0, -90)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(0.3811, 0.41, 0.119), "metal_dark", Vector3(0, 0, -120)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(0.22, 0.2489, 0.119), "metal_dark", Vector3(0, 0, -150)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(0.0, 0.19, 0.119), "metal_dark", Vector3(0, 0, -180)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(-0.22, 0.2489, 0.119), "metal_dark", Vector3(0, 0, -210)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(-0.3811, 0.41, 0.119), "metal_dark", Vector3(0, 0, -240)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(-0.44, 0.63, 0.119), "metal_dark", Vector3(0, 0, -270)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(-0.3811, 0.85, 0.119), "metal_dark", Vector3(0, 0, -300)),
				_box(Vector3(0.043, 0.13, 0.014), Vector3(-0.22, 1.0111, 0.119), "metal_dark", Vector3(0, 0, -330)),
				_box(Vector3(0.052, 0.29, 0.018), Vector3(-0.105, 0.701, 0.132), "metal_dark", Vector3(0, 0, 56)),
				_box(Vector3(0.045, 0.43, 0.018), Vector3(0.17, 0.73, 0.135), "metal_dark", Vector3(0, 0, -60)),
				_cyl(0.115, 0.02, Vector3(0, 0.63, 0.14), "", Vector3(90, 0, 0)),
			]
		"estate_porch":
			return [
				_box(Vector3(1.72, 0.14, 0.81), Vector3(0, 0.31, 0), ""),
				_box(Vector3(1.68, 0.06, 0.065), Vector3(0, 0.22, 0.36), "plaster_white"),
				_box(Vector3(0.11, 0.24, 0.47), Vector3(-0.58, 0.12, -0.17), "plaster_white"),
				_box(Vector3(0.11, 0.24, 0.47), Vector3(0.58, 0.12, -0.17), "plaster_white"),
			]
		"keep_standard":
			return [
				_box(Vector3(1.24, 0.11, 0.17), Vector3(0, 1.7, 0), "keep_oak"),
				_box(Vector3(0.92, 1.4, 0.06), Vector3(0, 1, 0), ""),
				_box(Vector3(0.46, 0.46, 0.06), Vector3(0, 0.335, 0), "", Vector3(0, 0, 45)),
				_box(Vector3(0.49, 0.49, 0.02), Vector3(0, 1, 0.04), "brass", Vector3(0, 0, 45)),
				_box(Vector3(0.29, 0.29, 0.02), Vector3(0, 1, 0.06), "keep_banner", Vector3(0, 0, 45)),
				_box(Vector3(0.092, 0.58, 0.01), Vector3(0, 1, 0.075), "brass"),
			]
		"kiln_shelf":
			return [
				_box(Vector3(1.64, 0.12, 0.44), Vector3(0, 0.06, 0), ""),
				_cyl(0.396, 0.35200000000000004, Vector3(-0.53, 0.296, 0), "kiln_ochre"),
				_cyl(0.22, 0.11200000000000002, Vector3(-0.53, 0.528, 0), "kiln_ochre"),
				_cyl(0.28, 0.064, Vector3(-0.53, 0.616, 0), "kiln_ochre"),
				_cyl(0.396, 0.44, Vector3(0, 0.34, 0), "kiln_azure"),
				_cyl(0.22, 0.14, Vector3(0, 0.63, 0), "kiln_azure"),
				_cyl(0.28, 0.08, Vector3(0, 0.74, 0), "kiln_azure"),
				_cyl(0.396, 0.28600000000000003, Vector3(0.53, 0.263, 0), "dyer_night"),
				_cyl(0.22, 0.09100000000000001, Vector3(0.53, 0.4515, 0), "dyer_night"),
				_cyl(0.28, 0.052000000000000005, Vector3(0.53, 0.523, 0), "dyer_night"),
			]
		"deck_fan":
			return [
				_box(Vector3(1.44, 1.44, 0.23), Vector3(0, 0.72, -0.075), ""),
				_cyl(1.34, 0.085, Vector3(0, 0.72, 0.066), "metal_dark", Vector3(90, 0, 0)),
				_box(Vector3(0.172, 0.49, 0.028), Vector3(0.0, 1.05, 0.123), "deck_seam", Vector3(0, 0, 24)),
				_box(Vector3(0.172, 0.49, 0.028), Vector3(0.2858, 0.885, 0.123), "deck_seam", Vector3(0, 0, -36)),
				_box(Vector3(0.172, 0.49, 0.028), Vector3(0.2858, 0.555, 0.123), "deck_seam", Vector3(0, 0, -96)),
				_box(Vector3(0.172, 0.49, 0.028), Vector3(0.0, 0.39, 0.123), "deck_seam", Vector3(0, 0, -156)),
				_box(Vector3(0.172, 0.49, 0.028), Vector3(-0.2858, 0.555, 0.123), "deck_seam", Vector3(0, 0, -216)),
				_box(Vector3(0.172, 0.49, 0.028), Vector3(-0.2858, 0.885, 0.123), "deck_seam", Vector3(0, 0, -276)),
				_cyl(0.41, 0.095, Vector3(0, 0.72, 0.142), "", Vector3(90, 0, 0)),
				_cyl(0.224, 0.02, Vector3(0, 0.72, 0.18), "metal_dark", Vector3(90, 0, 0)),
			]
		"dyer_rack":
			return [
				_box(Vector3(1.78, 0.13, 0.22), Vector3(0, 1.6, 0), "wood_dark"),
				_box(Vector3(0.79, 1.58, 0.046), Vector3(-0.37, 0.79, 0.04), ""),
				_box(Vector3(0.65, 1.29, 0.046), Vector3(0.42, 0.96, 0.04), "dyer_night"),
				_box(Vector3(0.79, 0.055, 0.019), Vector3(-0.37, 0.09, 0.074), "brass"),
				_box(Vector3(0.79, 0.055, 0.019), Vector3(-0.37, 1.46, 0.074), "brass"),
				_box(Vector3(0.65, 0.055, 0.019), Vector3(0.42, 0.4, 0.074), "brass"),
			]
		"rail_relay":
			return [
				_box(Vector3(1.38, 1.24, 0.304), Vector3(0, 0.62, -0.033), ""),
				_box(Vector3(1.46, 0.12, 0.37), Vector3(0, 1.27, 0), "rail_iron"),
				_box(Vector3(0.78, 0.97, 0.036), Vector3(-0.217, 0.66, 0.137), "rail_louvers"),
				_box(Vector3(0.36, 0.96, 0.038), Vector3(0.4, 0.66, 0.138), "metal_dark"),
				_cyl(0.17, 0.028, Vector3(0.4, 0.9, 0.171), "lamp_glass", Vector3(90, 0, 0)),
				_cyl(0.17, 0.028, Vector3(0.4, 0.58, 0.171), "rail_safety", Vector3(90, 0, 0)),
				_box(Vector3(0.229, 0.047, 0.02), Vector3(0.4, 0.31, 0.175), "brass"),
			]
		"quay_shutter":
			return [
				_box(Vector3(2.45, 2, 0.18), Vector3(0, 1, -0.08), ""),
				_box(Vector3(2.16, 1.61, 0.07), Vector3(0, 1.05, 0.025), "deck_vents"),
				_box(Vector3(2.5, 0.18, 0.33), Vector3(0, 0.09, 0.005), "limestone"),
				_box(Vector3(2.5, 0.16, 0.32), Vector3(0, 1.97, 0), "quay_copper"),
				_box(Vector3(0.068, 1.71, 0.048), Vector3(-0.92, 1, 0.084), "brass"),
				_box(Vector3(0.068, 1.71, 0.048), Vector3(0.92, 1, 0.084), "brass"),
			]
		"transit_scope":
			return _transit_scope(size)
		"window":
			return _window(size, props)
		"door":
			return _door(size, props)
		"wall_pier":
			return _wall_pier(size)
		"coping_stones":
			return _coping_stones(size, props)
		"stone_trough":
			return _stone_trough(size)
		"sandbag_wall":
			return _sandbags(size)
		"market_stall":
			return _market_stall(size)
		"cloth_screen":
			return _cloth_screen(size)
		"vehicle_truck":
			return _truck(size)
		"vehicle_car":
			return _car(size)
		"vehicle_cart":
			return _cart(size)
		"lamp_wall":
			return _wall_lantern(size)
		"lamp_post":
			return _street_lamp(size)
		"lamp_hanging":
			return _hanging_lamp(size)
		"lamp_bulkhead":
			return _bulkhead(size)
		"brazier":
			return _brazier(size)
		"pallet":
			return _pallet(size)
		"sack_pile":
			return _sack_pile(size)
		"planter":
			return _planter(size)
		"park_bench":
			return _park_bench(size)
		"notice_board":
			return _notice_board(size)
		"bollard":
			return _bollard(size)
		"washing_line":
			return _washing_line(size)
		"kapok_tree":
			return _kapok(size)
		"fallen_trunk":
			return _fallen_trunk(size)
		"jungle_palm":
			return _jungle_palm(size)
		"fern":
			return _fern(size)
		"grass_tuft":
			return _grass_tuft(size)
		"vine_curtain":
			return _vine_curtain(size)
		"stone_head":
			return _stone_head(size)
		"serpent_head":
			return _serpent_head(size)
		"stela":
			return _stela(size)
		"court_ring":
			return _court_ring(size)
		"sun_stone":
			return _sun_stone(size)
	return [_box(size, Vector3(0, size.y / 2.0, 0))]


# --- Jungle and temple ----------------------------------------------------------------------------

## A tall pale trunk on root fins, under flat clouds of leaves.
static func _kapok(size: Vector3) -> Array[Dictionary]:
	var wide := minf(size.x, size.z)
	var h := size.y
	var trunk := _cyl(wide * 0.15, h * 0.74, Vector3(0, h * 0.37, 0), "kapok_bark")
	trunk["top_radius_scale"] = 0.55
	var list: Array[Dictionary] = [trunk]
	for i: int in 5:
		var angle := TAU * float(i) / 5.0 + 0.3
		var out := Vector3(cos(angle), 0, sin(angle))
		list.append(_box(Vector3(wide * 0.17, h * 0.13, wide * 0.025), out * wide * 0.085 + Vector3.UP * h * 0.065, "kapok_bark", Vector3(0, -rad_to_deg(angle), 0)))
		list.append(_box(Vector3(wide * 0.1, h * 0.1, wide * 0.022), out * wide * 0.05 + Vector3.UP * h * 0.17, "kapok_bark", Vector3(0, -rad_to_deg(angle), 0)))
	for cloud: Array in [[0.0, 0.86, 0.0, 0.62, 0.26], [0.24, 0.74, 0.1, 0.5, 0.2], [-0.2, 0.7, 0.2, 0.46, 0.18], [-0.06, 0.68, -0.25, 0.48, 0.19]]:
		for part: Dictionary in _turned_body(Vector3(wide * float(cloud[3]), h * float(cloud[4]), wide * float(cloud[3])),
				[Vector2(0, 0.35), Vector2(0.25, 0.9), Vector2(0.55, 1.0), Vector2(0.85, 0.66), Vector2(1.0, 0.2)] as Array[Vector2]):
			part["pos"] = (part["pos"] as Vector3) + Vector3(float(cloud[0]) * wide, h * (float(cloud[1]) - float(cloud[4]) * 0.45), float(cloud[2]) * wide)
			list.append(part)
	return list


## A log lying along Z, its top hewn into a level path from end to end. Placed by that path.
static func _fallen_trunk(size: Vector3) -> Array[Dictionary]:
	var thick := minf(size.x, size.y) - 0.04
	var path := minf(0.24, size.y * 0.2)
	return [
		_cyl(thick, size.z, Vector3(0, size.y - 0.02 - thick * 0.5, 0), "", Vector3(90, 0, 0)),
		_box(Vector3(size.x * 0.84, path, size.z), Vector3(0, size.y - path * 0.5, 0)),
	]


static func _jungle_palm(size: Vector3) -> Array[Dictionary]:
	var wide := minf(size.x, size.z)
	var h := size.y
	var trunk := _cyl(wide * 0.09, h * 0.86, Vector3(0, h * 0.43, 0), "kapok_bark")
	trunk["top_radius_scale"] = 0.6
	var list: Array[Dictionary] = [trunk]
	for i: int in 8:
		var angle := 45.0 * float(i)
		var out := Vector3(cos(deg_to_rad(angle)), 0, -sin(deg_to_rad(angle)))
		list.append(_box(Vector3(wide * 0.3, h * 0.018, wide * 0.11), out * wide * 0.14 + Vector3.UP * h * 0.9, "", Vector3(0, angle, 18)))
		list.append(_box(Vector3(wide * 0.26, h * 0.016, wide * 0.08), out * wide * 0.37 + Vector3.UP * h * 0.875, "", Vector3(0, angle, -32)))
	return list


static func _fern(size: Vector3) -> Array[Dictionary]:
	var wide := minf(size.x, size.z)
	var list: Array[Dictionary] = []
	for i: int in 9:
		# Fronds rise, arch over and droop at the tip; every other one stands taller.
		var angle := 40.0 * float(i)
		var tall := 1.0 if i % 2 == 0 else 0.72
		var points: Array[Vector2] = [Vector2(0.02, 0.0), Vector2(0.16, 0.62 * tall), Vector2(0.34, 0.95 * tall), Vector2(0.5, 0.7 * tall)]
		for k: int in 3:
			var from := Vector2(points[k].x * wide, points[k].y * size.y)
			var to := Vector2(points[k + 1].x * wide, points[k + 1].y * size.y)
			var mid := (from + to) * 0.5
			var out := Vector3(cos(deg_to_rad(angle)), 0, -sin(deg_to_rad(angle)))
			list.append(_box(Vector3(from.distance_to(to) * 1.06, 0.02, wide * [0.09, 0.15, 0.08][k]),
				out * mid.x + Vector3.UP * mid.y, "", Vector3(0, angle, rad_to_deg((to - from).angle()))))
	return list


## Blades leaning every way out of one spot.
static func _grass_tuft(size: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for i: int in 14:
		var angle := 137.5 * float(i)
		var away := sqrt((float(i) + 0.5) / 14.0)
		var tall := size.y * (1.0 - 0.45 * away)
		var spot := Vector3(cos(deg_to_rad(angle)) * size.x, 0, -sin(deg_to_rad(angle)) * size.z) * away * 0.34
		list.append(_box(Vector3(0.05, tall, 0.02), spot + Vector3.UP * tall * 0.48, "", Vector3(0, angle, -30.0 * away)))
	return list


## Strands of different lengths from a leafy lip; the back is the piece's -Z face.
static func _vine_curtain(size: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = [_box(Vector3(size.x, size.y * 0.07, size.z), Vector3(0, size.y * 0.955, 0))]
	var strands := maxi(3, int(size.x / 0.2))
	for i: int in strands:
		var drop := size.y * (0.4 + 0.5 * fposmod(float(i) * 0.618 + size.x * 0.37, 1.0))
		var x := (float(i) + 0.5) / float(strands) * size.x - size.x / 2.0
		list.append(_box(Vector3(size.x / float(strands) * (0.5 if i % 2 == 0 else 0.3), drop, size.z * (0.7 if i % 2 == 0 else 0.45)),
			Vector3(x, size.y * 0.9 - drop / 2.0, -size.z * 0.12)))
	return list


## A broad face under a helmet, looking along +Z.
static func _stone_head(size: Vector3) -> Array[Dictionary]:
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * size.x, y * size.y, z * size.z)
	var list: Array[Dictionary] = [
		_box(at.call(0.86, 0.62, 0.8) as Vector3, at.call(0, 0.31, -0.06) as Vector3),
		_box(at.call(1.0, 0.24, 0.94) as Vector3, at.call(0, 0.72, -0.03) as Vector3, "temple_glyphs"),
		_box(at.call(0.86, 0.16, 0.8) as Vector3, at.call(0, 0.92, -0.05) as Vector3),
		_box(at.call(0.24, 0.28, 0.16) as Vector3, at.call(0, 0.38, 0.4) as Vector3),
		_box(at.call(0.5, 0.055, 0.1) as Vector3, at.call(0, 0.185, 0.37) as Vector3),
		_box(at.call(0.44, 0.05, 0.08) as Vector3, at.call(0, 0.115, 0.36) as Vector3)]
	for side: float in [-1.0, 1.0]:
		list.append(_box(at.call(0.28, 0.06, 0.1) as Vector3, at.call(side * 0.25, 0.56, 0.36) as Vector3))
		list.append(_box(at.call(0.18, 0.055, 0.05) as Vector3, at.call(side * 0.25, 0.475, 0.35) as Vector3, "jade_polished"))
		list.append(_box(at.call(0.08, 0.34, 0.3) as Vector3, at.call(side * 0.46, 0.4, 0.0) as Vector3))
	return list


## Open jaws and a collar of feathers, looking along +Z.
static func _serpent_head(size: Vector3) -> Array[Dictionary]:
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * size.x, y * size.y, z * size.z)
	var list: Array[Dictionary] = [
		_box(at.call(0.66, 0.26, 0.9) as Vector3, at.call(0, 0.13, 0.05) as Vector3),
		_box(at.call(0.5, 0.1, 0.5) as Vector3, at.call(0, 0.29, 0.1) as Vector3, "temple_red"),
		_box(at.call(0.7, 0.3, 0.8) as Vector3, at.call(0, 0.62, 0.02) as Vector3, "", Vector3(-9, 0, 0)),
		_box(at.call(0.6, 0.5, 0.3) as Vector3, at.call(0, 0.4, -0.3) as Vector3)]
	for side: float in [-1.0, 1.0]:
		list.append(_box(at.call(0.12, 0.14, 0.12) as Vector3, at.call(side * 0.33, 0.8, 0.12) as Vector3, "jade_polished"))
		list.append(_box(at.call(0.07, 0.2, 0.05) as Vector3, at.call(side * 0.24, 0.42, 0.4) as Vector3, "limestone"))
	for i: int in 5:
		var angle := -60.0 + 30.0 * float(i)
		list.append(_box(at.call(0.16, 0.42, 0.06) as Vector3, Vector3(-sin(deg_to_rad(angle)) * size.x * 0.4, size.y * (0.5 + 0.28 * cos(deg_to_rad(angle))), -size.z * 0.38),
			"temple_turquoise" if i % 2 == 0 else "temple_red", Vector3(0, 0, angle)))
	return list


static func _stela(size: Vector3) -> Array[Dictionary]:
	return [
		_box(Vector3(size.x, size.y * 0.1, size.z), Vector3(0, size.y * 0.05, 0), "temple_blocks"),
		_box(Vector3(size.x * 0.82, size.y * 0.76, size.z * 0.66), Vector3(0, size.y * 0.48, 0)),
		_box(Vector3(size.x * 0.94, size.y * 0.08, size.z * 0.8), Vector3(0, size.y * 0.9, 0), "temple_blocks"),
		_box(Vector3(size.x * 0.5, size.y * 0.06, size.z * 0.6), Vector3(0, size.y * 0.97, 0), "temple_blocks"),
		_box(Vector3(size.x * 0.26, size.x * 0.26, size.z * 0.76), Vector3(0, size.y * 0.7, 0), "jade_polished", Vector3(0, 0, 45))]


## An upright ring of twelve stones with its bracket behind (-Z).
static func _court_ring(size: Vector3) -> Array[Dictionary]:
	var radius := minf(size.x, size.y) * 0.38
	var list: Array[Dictionary] = []
	for i: int in 12:
		var angle := 30.0 * float(i)
		var out := Vector3(-sin(deg_to_rad(angle)), cos(deg_to_rad(angle)), 0)
		list.append(_box(Vector3(radius * 0.6, radius * 0.56, size.z * 0.7), Vector3(0, size.y / 2.0, size.z * 0.12) + out * radius,
			"" if i % 2 == 0 else "temple_glyphs", Vector3(0, 0, angle)))
	list.append(_box(Vector3(size.x * 0.24, size.y * 0.24, size.z * 0.3), Vector3(0, size.y * 0.12, -size.z * 0.35), "temple_blocks"))
	return list


## A round calendar stone, face along +Z: rings, rays and a jade eye.
static func _sun_stone(size: Vector3) -> Array[Dictionary]:
	var wide := minf(size.x, size.y)
	var centre := size.y / 2.0
	var disc := func(share: float, depth: float, from: float, mat: String) -> Dictionary:
		return _cyl(wide * share, size.z * depth, Vector3(0, centre, size.z * (from + depth / 2.0 - 0.5)), mat, Vector3(90, 0, 0))
	var list: Array[Dictionary] = [disc.call(1.0, 0.6, 0.0, "temple_blocks"), disc.call(0.88, 0.12, 0.6, ""),
		disc.call(0.58, 0.1, 0.72, "temple_red"), disc.call(0.36, 0.1, 0.8, ""), disc.call(0.16, 0.1, 0.9, "jade_polished")]
	for i: int in 8:
		var angle := 45.0 * float(i)
		var out := Vector3(-sin(deg_to_rad(angle)), cos(deg_to_rad(angle)), 0)
		list.append(_box(Vector3(wide * 0.07, wide * 0.17, size.z * 0.1), Vector3(0, centre, size.z * 0.27) + out * wide * 0.35, "brass", Vector3(0, 0, angle)))
	return list


# --- Lamp fixtures (their light comes from PieceCatalog "light_at") ------------------------------

## A lantern on a bracket: the back plate sits on the piece's -Z face, the lantern hangs in front.
static func _wall_lantern(size: Vector3) -> Array[Dictionary]:
	var w := size.x
	var h := size.y
	var z := size.z * 0.5 - w * 0.5
	var parts: Array[Dictionary] = [
		_box(Vector3(w * 0.45, h * 0.36, 0.03), Vector3(0, h * 0.76, -size.z * 0.5 + 0.015)),
		_box(Vector3(0.04, 0.05, size.z * 0.98), Vector3(0, h * 0.94, 0)),
		_box(Vector3(w * 0.95, h * 0.1, w * 0.95), Vector3(0, h * 0.8, z)),
		_box(Vector3(w * 0.7, h * 0.48, w * 0.7), Vector3(0, h * 0.5, z), "lamp_glass"),
		_box(Vector3(w * 0.8, h * 0.08, w * 0.8), Vector3(0, h * 0.22, z)),
		_box(Vector3(0.05, h * 0.16, 0.05), Vector3(0, h * 0.1, z)),
	]
	for x: float in [-1.0, 1.0]:
		for zz: float in [-1.0, 1.0]:
			parts.append(_box(Vector3(0.03, h * 0.5, 0.03), Vector3(x * w * 0.37, h * 0.5, z + zz * w * 0.37)))
	return parts


static func _street_lamp(size: Vector3) -> Array[Dictionary]:
	var w := minf(size.x, size.z)
	var h := size.y
	var cap := _cyl(w, h * 0.04, Vector3(0, h * 0.96, 0))
	cap["top_radius_scale"] = 0.3
	var parts: Array[Dictionary] = [
		_cyl(w * 0.8, h * 0.1, Vector3(0, h * 0.05, 0)),
		_cyl(w * 0.28, h * 0.72, Vector3(0, h * 0.46, 0)),
		_cyl(w * 0.6, h * 0.03, Vector3(0, h * 0.835, 0)),
		_box(Vector3(w * 0.62, h * 0.11, w * 0.62), Vector3(0, h * 0.885, 0), "lamp_glass"),
		cap,
		_cyl(w * 0.12, h * 0.02, Vector3(0, h * 0.99, 0)),
	]
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			parts.append(_box(Vector3(0.03, h * 0.11, 0.03), Vector3(x * w * 0.32, h * 0.885, z * w * 0.32)))
	return parts


## Hangs from a ceiling: the top of the piece touches it, the bulb is at the bottom.
static func _hanging_lamp(size: Vector3) -> Array[Dictionary]:
	var w := minf(size.x, size.z)
	var h := size.y
	var shade := _cyl(w, h * 0.25, Vector3(0, h * 0.275, 0))
	shade["top_radius_scale"] = 0.25
	return [
		_cyl(w * 0.3, h * 0.04, Vector3(0, h * 0.98, 0), "metal_dark"),
		_cyl(0.03, h * 0.6, Vector3(0, h * 0.7, 0), "metal_dark"),
		shade,
		_cyl(w * 0.3, h * 0.12, Vector3(0, h * 0.1, 0), "lamp_glass"),
	]


## A caged industrial wall lamp; its back is the -Z face.
static func _bulkhead(size: Vector3) -> Array[Dictionary]:
	var w := size.x
	var h := size.y
	var d := size.z
	var parts: Array[Dictionary] = [
		_box(Vector3(w, h, d * 0.25), Vector3(0, h * 0.5, -d * 0.375)),
		_box(Vector3(w * 0.8, h * 0.75, d * 0.6), Vector3(0, h * 0.5, d * 0.05), "lamp_glass"),
		_box(Vector3(w * 0.86, 0.02, 0.02), Vector3(0, h * 0.5, d * 0.42), "metal_dark"),
	]
	for x: float in [-0.25, 0.0, 0.25]:
		parts.append(_box(Vector3(0.02, h * 0.8, 0.02), Vector3(x * w, h * 0.5, d * 0.42), "metal_dark"))
	return parts


static func _brazier(size: Vector3) -> Array[Dictionary]:
	var w := minf(size.x, size.z)
	var h := size.y
	var bowl := _cyl(w, h * 0.25, Vector3(0, h * 0.825, 0))
	bowl["bottom_radius_scale"] = 0.6
	var parts: Array[Dictionary] = [bowl, _cyl(w * 0.86, h * 0.05, Vector3(0, h * 0.93, 0), "embers")]
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			parts.append(_box(Vector3(0.05, h * 0.72, 0.05), Vector3(x * w * 0.28, h * 0.36, z * w * 0.28)))
	return parts


# --- Street props --------------------------------------------------------------------------------

static func _pallet(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for z: float in [-0.43, 0.0, 0.43]:
		parts.append(_box(Vector3(size.x, size.y * 0.66, size.z * 0.14), Vector3(0, size.y * 0.33, z * size.z)))
	for i: int in 5:
		parts.append(_box(Vector3(size.x * 0.14, size.y * 0.34, size.z),
			Vector3((float(i) / 4.0 - 0.5) * size.x * 0.86, size.y * 0.83, 0)))
	return parts


static func _sack_pile(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for i: int in 3:
		parts.append(_box(Vector3(size.x * 0.33, size.y * 0.48, size.z * 0.9),
			Vector3((float(i) - 1.0) * size.x * 0.33, size.y * 0.24, 0), "", Vector3(0, (float(i) - 1.0) * 5.0, 0)))
	parts.append(_box(Vector3(size.x * 0.33, size.y * 0.48, size.z * 0.8), Vector3(-size.x * 0.17, size.y * 0.72, 0), "", Vector3(0, 8, 4)))
	parts.append(_box(Vector3(size.x * 0.33, size.y * 0.48, size.z * 0.8), Vector3(size.x * 0.17, size.y * 0.72, 0), "", Vector3(0, -6, -3)))
	return parts


static func _planter(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = [
		_box(Vector3(size.x, size.y * 0.55, size.z), Vector3(0, size.y * 0.275, 0)),
		_box(Vector3(size.x * 0.92, size.y * 0.04, size.z * 0.85), Vector3(0, size.y * 0.56, 0), "dirt"),
	]
	for x: float in [-0.3, 0.0, 0.3]:
		var shrub := _cyl(size.z * 0.9, size.y * 0.45, Vector3(x * size.x, size.y * 0.775, 0), "foliage")
		shrub["top_radius_scale"] = 0.6
		parts.append(shrub)
	return parts


## The seat faces +Z; the back rest is at -Z.
static func _park_bench(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for x: float in [-1.0, 1.0]:
		parts.append(_box(Vector3(0.06, size.y * 0.85, size.z * 0.9), Vector3(x * size.x * 0.45, size.y * 0.425, 0), "metal_dark"))
	for z: float in [0.3, 0.1, -0.1]:
		parts.append(_box(Vector3(size.x * 0.97, size.y * 0.06, size.z * 0.17), Vector3(0, size.y * 0.5, z * size.z)))
	for y: float in [0.7, 0.88]:
		parts.append(_box(Vector3(size.x * 0.97, size.y * 0.12, size.z * 0.06), Vector3(0, size.y * y, -size.z * 0.38), "", Vector3(-10, 0, 0)))
	return parts


## Two posts, a board with notices on its +Z face and a small drip rail on top.
static func _notice_board(size: Vector3) -> Array[Dictionary]:
	var d := size.z
	var parts: Array[Dictionary] = [
		_box(Vector3(size.x * 0.85, size.y * 0.42, d * 0.4), Vector3(0, size.y * 0.64, 0)),
		_box(Vector3(size.x * 0.95, size.y * 0.04, d), Vector3(0, size.y * 0.87, 0), "wood_dark"),
	]
	for x: float in [-1.0, 1.0]:
		parts.append(_box(Vector3(0.09, size.y * 0.89, 0.09), Vector3(x * size.x * 0.45, size.y * 0.445, 0), "wood_dark"))
	var notes: Array[Vector3] = [Vector3(-0.26, 0.7, 0), Vector3(0.0, 0.62, 5), Vector3(0.24, 0.72, -4), Vector3(-0.1, 0.52, 3)]
	for note: Vector3 in notes:
		parts.append(_box(Vector3(size.x * 0.16, size.y * 0.12, 0.012),
			Vector3(note.x * size.x, note.y * size.y, d * 0.2 + 0.008), "plaster_white", Vector3(0, 0, note.z)))
	return parts


static func _bollard(size: Vector3) -> Array[Dictionary]:
	var w := minf(size.x, size.z)
	var cap := _cyl(w * 1.1, size.y * 0.08, Vector3(0, size.y * 0.89, 0))
	cap["top_radius_scale"] = 0.5
	return [
		_cyl(w, size.y * 0.85, Vector3(0, size.y * 0.425, 0)),
		_cyl(w * 1.06, size.y * 0.05, Vector3(0, size.y * 0.2, 0)),
		cap,
	]


## Two poles and a line with washing pegged out; the washing hangs above head height.
static func _washing_line(size: Vector3) -> Array[Dictionary]:
	var line_y := size.y * 0.93
	var parts: Array[Dictionary] = [
		_box(Vector3(size.x, 0.015, 0.015), Vector3(0, line_y, 0), "metal_dark"),
	]
	for x: float in [-1.0, 1.0]:
		parts.append(_cyl(0.08, size.y, Vector3(x * (size.x * 0.5 - 0.04), size.y * 0.5, 0), "wood_dark"))
	var cloths: Array[String] = ["", "cloth_striped", "cloth_blue", "limewash", "cloth_red"]
	var count := clampi(int(size.x / 1.2), 1, 8)
	for i: int in count:
		var width := minf(size.x / count * 0.75, 1.0)
		var drop := minf(0.75 if i % 2 == 0 else 0.55, line_y - 2.0)
		if drop <= 0.05:
			continue
		parts.append(_box(Vector3(width, drop, 0.02),
			Vector3((float(i) + 0.5) / count * size.x - size.x * 0.5, line_y - drop * 0.5, 0), cloths[i % cloths.size()]))
	return parts


static func _paling_fence(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var spacing := clampf(float(props.get("spacing", 0.36)), 0.18, 0.55)
	var bars := clampi(ceili(size.x / spacing), 2, 256)
	var pitch := size.x / bars
	var parts: Array[Dictionary] = []
	for i in bars:
		var width := minf(pitch * 0.32, 0.10 if i % 8 == 0 else 0.055)
		var height := size.y * (1.0 if i % 8 == 0 else 0.95)
		parts.append(_box(Vector3(width,height,size.z*0.6),Vector3((i+0.5)*pitch-size.x/2,height/2,-size.z*0.2)))
	for fraction: float in [0.24,0.76]:
		parts.append(_box(Vector3(size.x,minf(size.y*0.08,0.11),size.z*0.4),
			Vector3(0,size.y*fraction,size.z*0.3)))
	return parts


static func _freight_gate(size: Vector3) -> Array[Dictionary]:
	var post := minf(size.x * 0.09,0.28)
	var leaf := (size.x-2*post)*0.5
	var parts: Array[Dictionary] = []
	for side: int in [-1,1]:
		parts.append(_box(Vector3(post,size.y,size.z),Vector3(side*(size.x-post)/2,size.y/2,0),"granite_blocks"))
		parts.append(_box(Vector3(leaf*0.995,size.y*0.93,size.z*0.5),
			Vector3(side*leaf/2,size.y*0.465,0)))
		for band: float in [0.18,0.78]:
			parts.append(_box(Vector3(leaf*0.94,size.y*0.045,size.z*0.16),
				Vector3(side*leaf/2,size.y*band,size.z*0.33),"metal_dark"))
	return parts


static func _shutter_panel(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var count := clampi(int(props.get("slats", 8)), 2, 20)
	var pitch := size.y / count
	var tilt := clampf(float(props.get("tilt", 25)), 0, 70)
	var depth := size.z * 0.3
	var blade := minf(pitch * 0.85, (size.z - depth) / maxf(sin(deg_to_rad(tilt)), 0.01))
	var parts: Array[Dictionary] = []
	var rail := minf(size.x * 0.1, 0.12)
	for side: int in [-1, 1]:
		parts.append(_box(Vector3(rail,size.y,size.z),Vector3(side*(size.x-rail)*0.5,size.y*0.5,0),"metal_dark"))
	for i in count:
		parts.append(_box(Vector3(size.x - 2 * rail, blade, depth),
			Vector3(0, pitch * (i + 0.5), 0), "", Vector3(tilt, 0, 0)))
	return parts


static func _box(size: Vector3, pos: Vector3, mat: String = "", rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"shape": "box", "size": size, "pos": pos, "rot": rot, "mat": mat}


static func _cyl(diameter: float, height: float, pos: Vector3, mat: String = "", rot: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"shape": "cylinder", "size": Vector3(diameter, height, diameter), "pos": pos, "rot": rot, "mat": mat}


## Builds a turned profile from (fractional height, radius as a fraction of the widest point).
static func _turned_body(size: Vector3, profile: Array[Vector2]) -> Array[Dictionary]:
	var diameter := minf(size.x, size.z)
	var sections: Array[Dictionary] = []
	for index: int in profile.size() - 1:
		var bottom := profile[index]
		var top := profile[index + 1]
		var part := _cyl(diameter, (top.x - bottom.x) * size.y,
			Vector3(0.0, (bottom.x + top.x) * size.y / 2.0, 0.0))
		part["bottom_radius_scale"] = bottom.y
		part["top_radius_scale"] = top.y
		sections.append(part)
	return sections


static func _pottery_jar(size: Vector3) -> Array[Dictionary]:
	var sections := _turned_body(size, [
		Vector2(0.0, 0.55), Vector2(0.09, 0.62), Vector2(0.45, 1.0),
		Vector2(0.66, 0.92), Vector2(0.83, 0.48), Vector2(0.91, 0.48),
		Vector2(0.94, 0.61), Vector2(0.98, 0.49), Vector2(1.0, 0.18),
	])
	sections.append(_cyl(minf(size.x, size.z) * 0.56, size.y * 0.034,
		Vector3(0.0, size.y * 0.88, 0.0), "mud_brick"))
	return sections


static func _coopered_barrel(size: Vector3) -> Array[Dictionary]:
	var sections := _turned_body(size, [
		Vector2(0.0, 0.79), Vector2(0.19, 0.89), Vector2(0.44, 1.0),
		Vector2(0.56, 1.0), Vector2(0.81, 0.89), Vector2(1.0, 0.79),
	])
	for band_height: float in [0.17, 0.83]:
		sections.append(_cyl(minf(size.x, size.z) * 0.92, size.y * 0.055,
			Vector3(0.0, size.y * band_height, 0.0), "metal_dark"))
	return sections


static func _braced_crate(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = [_box(size * Vector3(0.94, 0.98, 0.92), Vector3(0, size.y * 0.49, 0))]
	var diagonal := Vector2(size.x * 0.76, size.y * 0.68)
	for side: float in [-1.0, 1.0]:
		var z := size.z * 0.478 * side
		parts.append(_box(Vector3(diagonal.length(), size.y * 0.12, size.z * 0.044),
			Vector3(0, size.y * 0.5, z), "wood_dark", Vector3(0, 0, rad_to_deg(diagonal.angle()) * side)))
		for rail: float in [0.13, 0.87]:
			parts.append(_box(Vector3(size.x * 0.95, size.y * 0.12, size.z * 0.044),
				Vector3(0, size.y * rail, z), "wood_dark"))
	return parts


static func _stone_bench(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = [_box(Vector3(size.x, size.y * 0.15, size.z), Vector3(0, size.y * 0.925, 0))]
	for side: float in [-1.0, 1.0]:
		parts.append(_box(Vector3(size.x * 0.14, size.y * 0.85, size.z * 0.72),
			Vector3(side * size.x * 0.36, size.y * 0.425, 0.0)))
	parts.append(_box(Vector3(size.x * 0.76, size.y * 0.12, size.z * 0.2),
		Vector3(0.0, size.y * 0.35, 0.0), "wood_dark"))
	return parts


static func _market_shelf(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for shelf: float in [0.17, 0.52, 0.87]:
		parts.append(_box(Vector3(size.x, size.y * 0.048, size.z),
			Vector3(0.0, size.y * shelf, 0.0)))
	for x_side: float in [-1.0, 1.0]:
		for z_side: float in [-1.0, 1.0]:
			parts.append(_box(Vector3(size.x * 0.055, size.y, size.z * 0.13),
				Vector3(x_side * size.x * 0.46, size.y * 0.5, z_side * size.z * 0.42), "wood_dark"))
	parts.append(_box(Vector3(size.x * 0.87, size.y * 0.055, size.z * 0.08),
		Vector3(0.0, size.y * 0.31, size.z * 0.45), "wood_dark"))
	return parts


static func _stone_trough(size: Vector3) -> Array[Dictionary]:
	var parts: Array[Dictionary] = [_box(Vector3(size.x, size.y * 0.32, size.z), Vector3(0.0, size.y * 0.16, 0.0))]
	var y := size.y * 0.66
	var wall_height := size.y * 0.68
	var wall_depth := minf(size.x, size.z) * 0.15
	for side: float in [-1.0, 1.0]:
		parts.append(_box(Vector3(size.x, wall_height, wall_depth),
			Vector3(0.0, y, side * (size.z - wall_depth) / 2.0)))
		parts.append(_box(Vector3(wall_depth, wall_height, size.z - wall_depth * 2.0),
			Vector3(side * (size.x - wall_depth) / 2.0, y, 0.0), "sandstone"))
	return parts


static func _opening_width(size: Vector3, props: Dictionary, fallback: float) -> float:
	return clampf(float(props.get("opening_width", fallback)), MIN_OPENING, maxf(MIN_OPENING, size.x - 0.4))


static func _opening_height(size: Vector3, props: Dictionary, fallback: float) -> float:
	return clampf(float(props.get("opening_height", fallback)), 1.0, maxf(1.0, size.y - 0.2))


## A wall with a centred rectangular hole from [param sill] up to [param top].
static func _opening(size: Vector3, width: float, top: float, sill: float) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var jamb := (size.x - width) / 2.0
	for side: float in [-1.0, 1.0]:
		list.append(_box(Vector3(jamb, size.y, size.z), Vector3(side * (width + jamb) / 2.0, size.y / 2.0, 0)))
	if size.y - top > 0.01:
		list.append(_box(Vector3(width, size.y - top, size.z), Vector3(0, top + (size.y - top) / 2.0, 0)))
	if sill > 0.01:
		list.append(_box(Vector3(width, sill, size.z), Vector3(0, sill / 2.0, 0)))
	return list


static func _double_door(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var width := _opening_width(size, props, 2.4)
	var top := _opening_height(size, props, 2.4)
	var list := _opening(size, width, top, 0.0)
	# Zero closes a leaf toward the centre, positive angles open toward local -Z.
	var leaf := width / 2.0
	var angles: Array[float] = [float(props.get("left_swing", 90.0)), float(props.get("right_swing", 90.0))]
	for i: int in angles.size():
		var side := float(i * 2 - 1)
		var swing := clampf(angles[i], -180.0, 180.0)
		var yaw := side * (90.0 - swing)
		var hinge := Vector3(side * (width / 2.0 + 0.04), top / 2.0, -size.z / 2.0)
		var centre := hinge + (Vector3.FORWARD * (leaf / 2.0)).rotated(Vector3.UP, deg_to_rad(yaw))
		list.append(_box(Vector3(0.08, top, leaf), centre, "wood_dark", Vector3(0, yaw, 0)))
	return list


## Jambs, a stepped round arch above the spring line, and solid wall above the crown.
static func _arch(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var width := _opening_width(size, props, 2.4)
	var spring := clampf(float(props.get("opening_height", 2.2)), 1.0, maxf(1.0, size.y - 0.6))
	var rise := minf(width / 2.0, size.y - spring - 0.2)
	var list := _opening(size, width, spring + rise, 0.0)
	var steps := 4
	for k: int in steps:
		var band := rise / float(steps)
		var mid := (float(k) + 0.5) / float(steps)
		var half_open := (width / 2.0) * sqrt(maxf(0.0, 1.0 - mid * mid))
		var fill := width / 2.0 - half_open
		if fill < 0.03:
			continue
		for side: float in [-1.0, 1.0]:
			list.append(_box(Vector3(fill, band, size.z),
				Vector3(side * (half_open + fill / 2.0), spring + band * (float(k) + 0.5), 0)))
	return list


static func _parapet(size: Vector3) -> Array[Dictionary]:
	var base := size.y * 0.65
	var list: Array[Dictionary] = [_box(Vector3(size.x, base, size.z), Vector3(0, base / 2.0, 0))]
	var slots := maxi(3, int(round(size.x / 0.6)) | 1)
	var slot := size.x / float(slots)
	for i: int in range(0, slots, 2):
		list.append(_box(Vector3(slot, size.y - base, size.z),
			Vector3(-size.x / 2.0 + slot * (float(i) + 0.5), base + (size.y - base) / 2.0, 0)))
	return list


static func _crate_stack(size: Vector3) -> Array[Dictionary]:
	var crate := Vector3(size.x / 2.0, size.y / 2.0, size.z)
	return [
		_box(crate, Vector3(-crate.x / 2.0, crate.y / 2.0, 0)),
		_box(crate, Vector3(crate.x / 2.0, crate.y / 2.0, 0)),
		_box(crate, Vector3(0, crate.y * 1.5, 0)),
	]


static func _barrel_cluster(size: Vector3) -> Array[Dictionary]:
	var diameter := minf(size.x * 0.47, size.z * 0.5)
	return [
		_cyl(diameter, size.y, Vector3(-size.x / 4.0, size.y / 2.0, size.z / 4.0)),
		_cyl(diameter, size.y, Vector3(size.x / 4.0, size.y / 2.0, size.z / 4.0)),
		_cyl(diameter, size.y * 0.9, Vector3(0, size.y * 0.45, -size.z / 4.0), "metal_painted"),
	]


static func _well(size: Vector3) -> Array[Dictionary]:
	var diameter := minf(size.x, size.z)
	return [
		_cyl(diameter, size.y, Vector3(0, size.y / 2.0, 0)),
		_cyl(diameter * 0.78, 0.06, Vector3(0, size.y + 0.03, 0), "water"),
	]


static func _kiln(size: Vector3) -> Array[Dictionary]:
	var diameter := minf(size.x, size.z)
	return [
		_cyl(diameter, size.y * 0.6, Vector3(0, size.y * 0.3, 0)),
		_cyl(diameter * 0.72, size.y * 0.25, Vector3(0, size.y * 0.725, 0)),
		_cyl(diameter * 0.28, size.y * 0.15, Vector3(0, size.y * 0.925, 0), "metal_rust"),
	]


## Two front posts and a canopy that drops 0.5 m from the back (-Z, wall side) to the front.
static func _awning(size: Vector3) -> Array[Dictionary]:
	var drop := 0.5
	var list: Array[Dictionary] = []
	for side: float in [-1.0, 1.0]:
		list.append(_box(Vector3(0.1, size.y - drop, 0.1),
			Vector3(side * (size.x / 2.0 - 0.05), (size.y - drop) / 2.0, size.z / 2.0 - 0.05), "wood_dark"))
	var length := sqrt(size.z * size.z + drop * drop)
	list.append(_box(Vector3(size.x, 0.06, length), Vector3(0, size.y - drop / 2.0, 0), "",
		Vector3(rad_to_deg(atan2(drop, size.z)), 0, 0)))
	return list


static func _sandbags(size: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var layers := 3
	var layer_height := size.y / float(layers)
	for i: int in layers:
		list.append(_box(Vector3(size.x - 0.3 * float(i), layer_height, maxf(0.3, size.z - 0.15 * float(i))),
			Vector3(0, layer_height * (float(i) + 0.5), 0)))
	return list


static func _market_stall(size: Vector3) -> Array[Dictionary]:
	var counter := 0.9
	var list: Array[Dictionary] = [
		_box(Vector3(size.x, counter, size.z * 0.5), Vector3(0, counter / 2.0, size.z * 0.25)),
		_box(Vector3(size.x, size.y - counter, 0.06), Vector3(0, counter + (size.y - counter) / 2.0, -size.z / 2.0 + 0.03)),
		_box(Vector3(size.x, 0.08, size.z), Vector3(0, size.y - 0.04, 0), "cloth_striped"),
	]
	for side: float in [-1.0, 1.0]:
		list.append(_box(Vector3(0.1, size.y - 0.08, 0.1),
			Vector3(side * (size.x / 2.0 - 0.05), (size.y - 0.08) / 2.0, size.z / 2.0 - 0.05), "wood_dark"))
	return list


static func _cloth_screen(size: Vector3) -> Array[Dictionary]:
	var gap := 0.4
	var list: Array[Dictionary] = [
		_box(Vector3(size.x - 0.2, size.y - gap, 0.04), Vector3(0, gap + (size.y - gap) / 2.0, 0)),
	]
	for side: float in [-1.0, 1.0]:
		list.append(_box(Vector3(0.1, size.y, minf(size.z, 0.1)), Vector3(side * (size.x / 2.0 - 0.05), size.y / 2.0, 0), "wood_dark"))
	return list


static func _wheels(list: Array[Dictionary], half_track: float, diameter: float, width: float, axles: Array[float]) -> void:
	for z: float in axles:
		for side: float in [-1.0, 1.0]:
			list.append(_cyl(diameter, width, Vector3(side * half_track, diameter / 2.0, z), "rubber", Vector3(0, 0, 90)))


## Cab at the front (-Z), canvas-covered cargo bed behind it.
static func _truck(size: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var deck := 0.85
	_wheels(list, size.x / 2.0 - 0.15, 0.9, 0.3, [-size.z * 0.32, size.z * 0.3])
	list.append(_box(Vector3(size.x * 0.85, 0.25, size.z), Vector3(0, deck - 0.125, 0), "metal_dark"))
	list.append(_box(Vector3(size.x, (size.y - deck) * 0.8, size.z * 0.26), Vector3(0, deck + (size.y - deck) * 0.4, -size.z * 0.37)))
	list.append(_box(Vector3(size.x, size.y - deck, size.z * 0.66), Vector3(0, deck + (size.y - deck) / 2.0, size.z * 0.16), "canvas"))
	return list


static func _car(size: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	_wheels(list, size.x / 2.0 - 0.11, 0.66, 0.22, [-size.z * 0.3, size.z * 0.3])
	list.append(_box(Vector3(size.x, 0.6, size.z), Vector3(0, 0.3 + 0.3, 0)))
	list.append(_box(Vector3(size.x * 0.9, size.y - 0.9, size.z * 0.5), Vector3(0, 0.9 + (size.y - 0.9) / 2.0, size.z * 0.05), "metal_dark"))
	return list


static func _cart(size: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	_wheels(list, size.x / 2.0 - 0.05, 0.9, 0.1, [0.0])
	var bed_length := size.z * 0.75
	list.append(_box(Vector3(size.x - 0.24, 0.15, bed_length), Vector3(0, 0.7, -size.z * 0.125 + bed_length * 0.0)))
	for side: float in [-1.0, 1.0]:
		list.append(_box(Vector3(0.06, size.y - 0.775, bed_length),
			Vector3(side * (size.x / 2.0 - 0.15), 0.775 + (size.y - 0.775) / 2.0, -size.z * 0.125)))
		list.append(_box(Vector3(0.06, 0.06, size.z * 0.25), Vector3(side * (size.x / 2.0 - 0.3), 0.7, size.z * 0.375), "wood_dark"))
	list.append(_box(Vector3(0.08, 0.625, 0.08), Vector3(0, 0.3125, -size.z * 0.4), "wood_dark"))
	return list


## A full-height wall crowned with merlons ([code]merlon_height[/code], default 0.9 m).
static func _battlement(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var merlon := clampf(float(props.get("merlon_height", 0.9)), 0.3, maxf(0.3, size.y - 0.5))
	var base := size.y - merlon
	var list: Array[Dictionary] = [_box(Vector3(size.x, base, size.z), Vector3(0, base / 2.0, 0))]
	var slots := maxi(3, int(round(size.x / 0.8)) | 1)
	var slot := size.x / float(slots)
	for i: int in range(0, slots, 2):
		list.append(_box(Vector3(slot, merlon, size.z),
			Vector3(-size.x / 2.0 + slot * (float(i) + 0.5), base + merlon / 2.0, 0)))
	return list


## A solid round tower with an overhanging ring and merlons around its top.
static func _tower(size: Vector3) -> Array[Dictionary]:
	var diameter := minf(size.x, size.z)
	var merlon := minf(0.9, size.y * 0.2)
	var ring := minf(0.5, size.y * 0.1)
	var body := size.y - merlon - ring
	var list: Array[Dictionary] = [
		_cyl(diameter * 0.92, body, Vector3(0, body / 2.0, 0)),
		_cyl(diameter, ring, Vector3(0, body + ring / 2.0, 0)),
	]
	var count := maxi(8, int(round(PI * diameter / 0.9)))
	count += count % 2
	var depth := minf(0.5, diameter * 0.12)
	for i: int in range(0, count, 2):
		var angle := TAU * float(i) / float(count)
		var radius := diameter / 2.0 - depth / 2.0
		list.append(_box(Vector3(PI * diameter / float(count) * 0.95, merlon, depth),
			Vector3(sin(angle) * radius, body + ring + merlon / 2.0, cos(angle) * radius), "", Vector3(0, rad_to_deg(angle), 0)))
	return list


## A thin walkable deck (its top is 0.12 m above the base) with railings on its long sides.
## [code]rail_left[/code] / [code]rail_right[/code] switch each side off.
static func _catwalk(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var deck := minf(0.12, size.y)
	var list: Array[Dictionary] = [_box(Vector3(size.x, deck, size.z), Vector3(0, deck / 2.0, 0))]
	var rail_height := size.y - deck
	if rail_height < 0.3:
		return list
	for side: float in [-1.0, 1.0]:
		if not bool(props.get("rail_left" if side < 0.0 else "rail_right", true)):
			continue
		for part: Dictionary in _railing(Vector3(size.z, rail_height, 0.06)):
			# The railing is built along X; turn it to run along local Z on this side of the deck.
			var pos: Vector3 = part["pos"]
			var part_size: Vector3 = part["size"]
			part["pos"] = Vector3(side * (size.x / 2.0 - 0.03), deck + pos.y, pos.x)
			part["size"] = Vector3(part_size.z, part_size.y, part_size.x)
			part["mat"] = "metal_dark"
			list.append(part)
	return list


## Posts, a top rail and a mid rail: cover you can see and shoot through between the rails.
static func _railing(size: Vector3) -> Array[Dictionary]:
	var bar := clampf(size.z, 0.03, 0.08)
	var list: Array[Dictionary] = []
	var posts := maxi(2, ceili(size.x / 1.5) + 1)
	for i: int in posts:
		var x := -size.x / 2.0 + bar / 2.0 + (size.x - bar) * float(i) / float(posts - 1)
		list.append(_box(Vector3(bar, size.y, bar), Vector3(x, size.y / 2.0, 0)))
	for height: float in [size.y - bar / 2.0, size.y * 0.5]:
		list.append(_box(Vector3(size.x, bar, bar), Vector3(0, height, 0)))
	return list


## A deep gateway whose iron portcullis is raised: its bars hang in the top of the opening down
## to [code]clearance[/code] (at least 2 m, so people and bots walk under it).
static func _portcullis(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var width := _opening_width(size, props, 3.2)
	var top := _opening_height(size, props, 4.0)
	var list := _opening(size, width, top, 0.0)
	var clearance := clampf(float(props.get("clearance", top - 1.0)), minf(2.0, top), top)
	var hang := top - clearance
	if hang < 0.05:
		return list
	var bars := maxi(2, int(width / 0.4))
	for i: int in bars:
		var x := -width / 2.0 + width * (float(i) + 0.5) / float(bars)
		list.append(_box(Vector3(0.07, hang, 0.07), Vector3(x, clearance + hang / 2.0, 0), "metal_dark"))
	list.append(_box(Vector3(width, 0.1, 0.09), Vector3(0, clearance + 0.05, 0), "metal_dark"))
	return list


## A horizontal pipe along local X. A piece taller than the pipe stands it on legs.
static func _pipe_run(size: Vector3) -> Array[Dictionary]:
	var diameter := minf(size.y, size.z)
	var centre := size.y - diameter / 2.0
	var list: Array[Dictionary] = [_cyl(diameter, size.x, Vector3(0, centre, 0), "", Vector3(0, 0, 90))]
	var flanges := maxi(2, int(size.x / 4.0) + 1)
	for i: int in flanges:
		var x := -size.x / 2.0 + 0.06 + (size.x - 0.12) * float(i) / float(flanges - 1)
		list.append(_cyl(diameter * 1.25, 0.12, Vector3(x, centre, 0), "metal_dark", Vector3(0, 0, 90)))
		if centre - diameter / 2.0 > 0.05:
			list.append(_box(Vector3(0.12, centre, 0.12), Vector3(x, centre / 2.0, 0), "metal_dark"))
	return list


## A banded vertical tank with a conical cap.
static func _storage_tank(size: Vector3) -> Array[Dictionary]:
	var diameter := minf(size.x, size.z)
	var body := size.y * 0.86
	var list: Array[Dictionary] = [_cyl(diameter, body, Vector3(0, body / 2.0, 0))]
	var cap := _cyl(diameter, size.y - body, Vector3(0, body + (size.y - body) / 2.0, 0))
	cap["top_radius_scale"] = 0.25
	list.append(cap)
	for band: float in [0.12, 0.5, 0.82]:
		list.append(_cyl(diameter * 1.03, 0.14, Vector3(0, body * band, 0), "metal_dark"))
	return list


## A cloth banner hanging from a pole, for a wall face.
static func _banner(size: Vector3) -> Array[Dictionary]:
	var pole := minf(0.08, size.y * 0.1)
	return [
		_cyl(pole, size.x, Vector3(0, size.y - pole / 2.0, 0), "wood_dark", Vector3(0, 0, 90)),
		_box(Vector3(size.x * 0.9, size.y - pole, minf(0.04, size.z)), Vector3(0, (size.y - pole) / 2.0, 0)),
	]


## A ribbed shipping container: corner rails, corrugated long sides and a door seam at +Z.
static func _container(size: Vector3) -> Array[Dictionary]:
	var rib := 0.05
	var list: Array[Dictionary] = [_box(Vector3(size.x - rib * 2.0, size.y, size.z), Vector3(0, size.y / 2.0, 0))]
	var ribs := maxi(2, int(size.z / 0.6))
	for i: int in ribs:
		var z := -size.z / 2.0 + size.z * (float(i) + 0.5) / float(ribs)
		for side: float in [-1.0, 1.0]:
			list.append(_box(Vector3(rib, size.y * 0.9, 0.16), Vector3(side * (size.x / 2.0 - rib / 2.0), size.y / 2.0, z)))
	for end: float in [-1.0, 1.0]:
		list.append(_box(Vector3(size.x, 0.14, 0.14), Vector3(0, size.y - 0.07, end * (size.z / 2.0 - 0.07)), "metal_dark"))
	list.append(_box(Vector3(0.05, size.y * 0.85, 0.04), Vector3(0, size.y * 0.5, size.z / 2.0 + 0.02), "metal_dark"))
	return list


## A tree in one of [constant TREE_FORMS]; the canopy blocks sight and shots. "conifer" is a
## trunk under three tapering layers of foliage, "broadleaf" a round crown on a tall trunk and
## "poplar" a narrow column of foliage from low down.
static func _tree(size: Vector3, form: String = "conifer") -> Array[Dictionary]:
	var diameter := minf(size.x, size.z)
	if form == "broadleaf" or form == "poplar":
		var broad := form == "broadleaf"
		var trunk_height := size.y * (0.42 if broad else 0.14)
		var trunk_diameter := maxf(0.2, diameter * (0.09 if broad else 0.16))
		var crown: Array[Vector2] = [Vector2(0.1, 0.35), Vector2(0.2, 0.85), Vector2(0.45, 1.0),
			Vector2(0.75, 0.82), Vector2(0.92, 0.45), Vector2(1.0, 0.1)]
		if broad:
			crown = [Vector2(0.36, 0.3), Vector2(0.42, 0.72), Vector2(0.52, 0.94), Vector2(0.64, 1.0),
				Vector2(0.78, 0.9), Vector2(0.9, 0.62), Vector2(1.0, 0.18)]
		var parts: Array[Dictionary] = [_cyl(trunk_diameter, trunk_height, Vector3(0, trunk_height / 2.0, 0), "wood_dark")]
		parts.append_array(_turned_body(size, crown))
		return parts
	var trunk := size.y * 0.35
	var list: Array[Dictionary] = [_cyl(maxf(0.25, diameter * 0.1), trunk, Vector3(0, trunk / 2.0, 0), "wood_dark")]
	var layer_height := (size.y - trunk) / 3.0
	for i: int in 3:
		var bottom := 1.0 - float(i) * 0.25
		var layer := _cyl(diameter * bottom, layer_height * 1.2, Vector3(0, trunk + layer_height * (float(i) + 0.5), 0))
		layer["top_radius_scale"] = 0.45
		list.append(layer)
	return list


## Meridian telescope on twin masonry piers. Fit the tilted barrel within the piece bounds.
static func _transit_scope(size: Vector3) -> Array[Dictionary]:
	var diameter := minf(size.x * 0.29, minf(size.y, size.z) * 0.24)
	var rise := size.y * 0.47
	var run := size.z - diameter
	var axis := Vector3(0, rise, -run).normalized()
	var rotation := Vector3(-rad_to_deg(atan2(run, rise)), 0, 0)
	var length := Vector2(rise, run).length()
	var pivot := Vector3.UP * size.y * 0.59
	var parts: Array[Dictionary] = [_cyl(diameter, length, pivot, "", rotation),
		_cyl(diameter * 0.53, size.x, pivot, "metal_dark", Vector3(0,0,90))]
	for side: int in [-1, 1]:
		parts.append(_box(Vector3(size.x * 0.18, pivot.y, size.z * 0.28),
			Vector3(side * size.x * 0.37, pivot.y / 2, 0), "limestone"))
	for fraction: float in [-0.4, 0.15, 0.46]:
		parts.append(_cyl(diameter * 1.18, length * 0.07, pivot + axis * length * fraction, "metal_dark", rotation))
	return parts


## A glazed window set into a wall face: stone sill and head, a timber frame, glazing bars and
## optional open shutters. The piece's back (local -Z) sits on the wall; the sill projects.
static func _window(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var w := size.x
	var h := size.y
	var d := size.z
	var across := clampi(int(props.get("panes_x", 2)), 1, 6)
	var down := clampi(int(props.get("panes_y", 2)), 1, 6)
	var bar := minf(0.09, w * 0.1)
	var back := -d / 2.0
	var parts: Array[Dictionary] = [
		_box(Vector3(w - 2 * bar, h - 2 * bar, 0.03), Vector3(0, h / 2.0, back + 0.05), "glass"),
		_box(Vector3(w + 0.16, 0.08, d), Vector3(0, 0.04, 0), "limestone"),
		_box(Vector3(w + 0.22, 0.14, d * 0.55), Vector3(0, h - 0.07, back + d * 0.275), "limestone"),
	]
	for side: int in [-1, 1]:
		parts.append(_box(Vector3(bar, h - 0.22, d * 0.4), Vector3(side * (w - bar) / 2.0, 0.08 + (h - 0.22) / 2.0, back + d * 0.2)))
	parts.append(_box(Vector3(w - 2 * bar, bar, d * 0.4), Vector3(0, 0.08 + bar / 2.0, back + d * 0.2)))
	parts.append(_box(Vector3(w - 2 * bar, bar * 0.8, d * 0.4), Vector3(0, h - 0.14 - bar * 0.4, back + d * 0.2)))
	var inner := Vector2(w - 2 * bar, h - 0.22 - bar * 1.8)
	for i in range(1, across):
		parts.append(_box(Vector3(0.035, inner.y, 0.05), Vector3(-inner.x / 2.0 + inner.x * i / across, 0.08 + bar + inner.y / 2.0, back + 0.09)))
	for i in range(1, down):
		parts.append(_box(Vector3(inner.x, 0.035, 0.05), Vector3(0, 0.08 + bar + inner.y * i / down, back + 0.09)))
	if bool(props.get("shutters", false)):
		for side: int in [-1, 1]:
			parts.append(_box(Vector3(w * 0.5, h - 0.24, 0.04), Vector3(side * (w * 0.75 + 0.14), 0.1 + (h - 0.24) / 2.0, back + 0.03)))
	return parts


## A closed door in a stone frame: jambs and head, a panelled leaf, a brass handle, an optional
## glazed fanlight and a shallow step (low enough to walk over).
static func _door(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var w := size.x
	var h := size.y
	var d := size.z
	var back := -d / 2.0
	var jamb := minf(0.14, w * 0.12)
	var fan := 0.36 if bool(props.get("fanlight", true)) and h > 2.2 else 0.0
	var leaf_h := h - jamb - fan
	var leaf_w := w - 2 * jamb
	var parts: Array[Dictionary] = []
	for side: int in [-1, 1]:
		parts.append(_box(Vector3(jamb, h, d * 0.7), Vector3(side * (w - jamb) / 2.0, h / 2.0, back + d * 0.35), "limestone"))
	parts.append(_box(Vector3(w + 0.1, jamb, d * 0.75), Vector3(0, h - jamb / 2.0, back + d * 0.375), "limestone"))
	parts.append(_box(Vector3(leaf_w, leaf_h, 0.06), Vector3(0, leaf_h / 2.0, back + 0.06)))
	var count := clampi(int(props.get("panels", 2)), 1, 4)
	var gap := 0.12
	var panel_h := (leaf_h - gap * (count + 1)) / count
	for i in count:
		parts.append(_box(Vector3(leaf_w - 0.24, panel_h, 0.03), Vector3(0, gap + panel_h / 2.0 + i * (panel_h + gap), back + 0.105)))
	parts.append(_box(Vector3(0.05, 0.05, 0.08), Vector3(leaf_w * 0.36, leaf_h * 0.47, back + 0.13), "brass"))
	if fan > 0.0:
		parts.append(_box(Vector3(leaf_w, fan - 0.06, 0.03), Vector3(0, leaf_h + fan / 2.0, back + 0.05), "glass"))
		parts.append(_box(Vector3(leaf_w, 0.06, 0.08), Vector3(0, leaf_h + 0.03, back + 0.07), "limestone"))
	parts.append(_box(Vector3(w + 0.2, 0.08, d + 0.25), Vector3(0, 0.04, back + (d + 0.25) / 2.0), "granite_blocks"))
	return parts


## A masonry pier for yard walls and gateways: granite base, shaft and an overhanging stone cap.
static func _wall_pier(size: Vector3) -> Array[Dictionary]:
	var base := minf(0.5, size.y * 0.2)
	var cap := minf(0.24, size.y * 0.1)
	return [
		_box(Vector3(size.x + 0.1, base, size.z + 0.1), Vector3(0, base / 2.0, 0), "granite_blocks"),
		_box(Vector3(size.x, size.y - base - cap + 0.04, size.z), Vector3(0, base - 0.02 + (size.y - base - cap + 0.04) / 2.0, 0)),
		_box(Vector3(size.x + 0.16, cap, size.z + 0.16), Vector3(0, size.y - cap / 2.0, 0), "limestone"),
	]


## A run of individual capping stones: each a little lower, shifted or tipped than the last, with
## thin joints, so a wall top is never one flat slab. The same seed always gives the same stones.
static func _coping_stones(size: Vector3, props: Dictionary) -> Array[Dictionary]:
	var target := clampf(float(props.get("stone_length", 0.9)), 0.4, 2.0)
	var count := maxi(1, roundi(size.x / target))
	var pitch := size.x / count
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(props.get("seed", 0)), count])
	var parts: Array[Dictionary] = []
	for i in count:
		var height := size.y * rng.randf_range(0.8, 1.0)
		var depth := size.z * rng.randf_range(0.94, 1.0)
		var shift := rng.randf_range(-0.02, 0.02)
		var tip := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.5, 1.5))
		parts.append(_box(Vector3(pitch - 0.025, height, depth),
			Vector3(-size.x / 2.0 + pitch * (i + 0.5), height / 2.0, shift), "", tip))
	return parts
