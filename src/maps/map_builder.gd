class_name MapBuilder
extends RefCounted
## Turns MapDocument pieces into scene nodes. The SAME builder is used by the editor and the FPS
## runtime, so what you build is exactly what you play.
##
## Mode EDITOR shows gameplay markers, zones, anchors, hints and light gizmos; mode RUNTIME hides
## them (bombsites keep a faint floor tint). Lights emit in both modes.

enum Mode { EDITOR, RUNTIME }

const STEP_HEIGHT: float = 0.25
const ANCHOR_SHAPES: Dictionary[String, String] = {"plant": "PLANT", "default": "POS", "utility": "UTIL"}
const HINT_LABELS: Dictionary[String, String] = {"ai_cover": "COVER", "ai_hold": "HOLD", "ai_angle": "ANGLE"}

## World triplanar materials allow all solid boxes to share one GPU mesh.
## Only the visual scales. Physics keeps the exact unscaled shape.
static var _unit_box := BoxMesh.new()
static var _zone_materials: Dictionary[Color, StandardMaterial3D] = {}


## Builds every piece of [param doc] under a new Node3D. Each piece node is named by its ID
## and carries meta "piece_id".
static func build(doc: MapDocument, mode: Mode) -> Node3D:
	var root := Node3D.new()
	root.name = "Map"
	MapMaterials.prepare(materials_of(doc))
	var flakes_left := 1600
	for piece: Dictionary in doc.pieces:
		var node := build_piece(piece, mode)
		if node != null:
			root.add_child(node)
			if flakes_left > 0 and piece["type"] in ["floor", "drawn_surface"] and piece.get("material", "") == "alpine_snow" and DisplayServer.get_name() != "headless":
				var size: Vector3 = piece["size"]
				var count := mini(flakes_left, maxi(24, roundi(size.x * size.z * 0.56)))
				_flurry(node, size, count)
				flakes_left -= count
	return root


## Snow stays over the painted outdoor floor. It cannot reach the staff tunnel,
## participate in collision, change footsteps or obscure a player silhouette.
static func _flurry(parent: Node3D, size: Vector3, count: int) -> void:
	var flakes := GPUParticles3D.new()
	flakes.amount = count
	flakes.lifetime = 6.0
	flakes.preprocess = 6.0
	flakes.position.y = size.y + 9.0
	flakes.visibility_aabb = AABB(Vector3(-size.x/2-1, -10, -size.z/2-1), Vector3(size.x+2, 11, size.z+2))
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(size.x/2, 0.05, size.z/2)
	motion.direction = Vector3(0.08,-1,0)
	motion.spread = 5
	motion.initial_velocity_min = 1.32
	motion.initial_velocity_max = 1.5
	motion.gravity = Vector3.ZERO
	motion.scale_min = 0.36
	motion.scale_max = 1.0
	flakes.process_material = motion
	var flake := QuadMesh.new()
	flake.size = Vector2(0.032,0.038)
	var snow := StandardMaterial3D.new()
	snow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow.albedo_color = Color(0.89,0.96,1,0.54)
	snow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flake.material = snow
	flakes.draw_pass_1 = flake
	parent.add_child(flakes)


## Palette ids of every surface [param doc] is drawn with.
static func materials_of(doc: MapDocument) -> Array[String]:
	var used: Dictionary[String, bool] = {}
	for piece: Dictionary in doc.pieces:
		var type := str(piece["type"])
		var own := str(piece.get("material", ""))
		used[own if MapMaterials.has_material(own) else PieceCatalog.default_material(type)] = true
		if PieceCatalog.kind(type) == "compound":
			for part: Dictionary in PieceShapes.parts(type, piece["size"] as Vector3, piece.get("props", {}) as Dictionary):
				used[str(part.get("mat", ""))] = true
	return used.keys()


## Builds one piece. Returns null when the piece has no representation in [param mode].
static func build_piece(piece: Dictionary, mode: Mode) -> Node3D:
	var type := str(piece["type"])
	var kind := PieceCatalog.kind(type)
	var size: Vector3 = piece["size"]
	var props: Dictionary = piece.get("props", {})
	var relief := float(props.get("relief", 1.0))
	var surface := MapMaterials.for_piece(type, str(piece.get("material", "")), relief)
	var holder: Node3D
	match kind:
		"block":
			holder = Node3D.new()
			_add_part(holder, {"shape": "box", "size": size, "pos": Vector3(0, size.y / 2.0, 0), "rot": Vector3.ZERO, "mat": ""}, surface, "Body", relief, mode)
			if type == "enamel_sign":
				var lettering := Label3D.new()
				lettering.text = str(props.get("text", "Sign"))
				lettering.font_size = 64
				if str(piece.get("material", "")).begins_with("neon_"):
					lettering.modulate = Color("0a0619")
				lettering.outline_size = 0
				var bounds := ThemeDB.fallback_font.get_multiline_string_size(lettering.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 64)
				lettering.pixel_size = minf(size.x * 0.9 / maxf(bounds.x, 1), size.y * 0.78 / maxf(bounds.y, 1))
				lettering.position = Vector3(0, size.y * 0.5, size.z * 0.5 + 0.005)
				lettering.double_sided = false
				holder.add_child(lettering)
		"compound":
			holder = Node3D.new()
			var parts := PieceShapes.parts(type, size, props)
			for i: int in parts.size():
				_add_part(holder, parts[i], surface, "Part%d" % i, relief, mode, PieceCatalog.is_soft(type) and mode == Mode.RUNTIME)
			if PieceCatalog.is_fixture(type):
				holder.add_child(_fixture_light(type, size, props))
		"surface":
			var mesh: ArrayMesh
			match type:
				"mesh_brush":
					mesh = BrushGeometry.mesh(size, props)
				"ground_mounds":
					mesh = GroundMounds.mesh(size, props)
				_:
					mesh = PolygonSurface.build_mesh(size, props)
			holder = _drawn_surface(mesh, surface, mode)
		"ramp":
			holder = _ramp(size, surface)
		"stairs":
			holder = _stairs(size, surface)
		"marker":
			if mode == Mode.RUNTIME:
				holder = Node3D.new()  # Invisible point; still positioned so runtime can read it.
			else:
				holder = _marker(size, PieceCatalog.color(type))
		"zone":
			holder = _zone(piece, size, mode)
		"light":
			holder = _light(type, props, mode)
		"anchor":
			holder = _point_marker(PieceCatalog.color(type), "%s · %s" % [
				ANCHOR_SHAPES.get(str(props.get("kind", "default")), "POS"), str(props.get("name", ""))], false, mode)
		"hint":
			holder = _point_marker(PieceCatalog.color(type), "%s%s" % [HINT_LABELS.get(type, "HINT"),
				(" " + str(props.get("site", ""))) if not str(props.get("site", "")).is_empty() else ""], true, mode)
		_:
			push_warning("MapBuilder: unknown piece type '%s'" % type)
			return null
	if not str(piece["id"]).is_empty():  # Previews of unplaced pieces have no ID yet.
		holder.name = str(piece["id"])
	holder.set_meta(&"piece_id", piece["id"])
	holder.set_meta(&"piece_type", type)
	var material_id := str(piece.get("material", ""))
	holder.set_meta(&"material_id", material_id if MapMaterials.has_material(material_id) else PieceCatalog.default_material(type))
	holder.position = piece["position"]
	holder.rotation_degrees.y = float(piece["rotation_y"])
	return holder


## Meshes for editor previews. Keep each part's local transform, with no physics, lights or labels.
static func build_preview(pieces: Array[Dictionary], override: Material = null) -> Node3D:
	var root := Node3D.new()
	for piece: Dictionary in pieces:
		var source := build_piece(piece, Mode.EDITOR)
		if source == null:
			continue
		for child: Node in source.find_children("*", "MeshInstance3D", true, false):
			var original := child as MeshInstance3D
			var local := original.transform
			var parent := original.get_parent_node_3d()
			while parent != source:
				local = parent.transform * local
				parent = parent.get_parent_node_3d()
			var visual := MeshInstance3D.new()
			visual.mesh = original.mesh
			visual.material_override = override if override != null else original.material_override
			visual.transform = source.transform * local
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(visual)
		source.free()
	return root


## One solid part: a StaticBody3D holding a mesh and a collider of exactly the same shape. A
## [param soft] part is only the mesh.
static func _add_part(parent: Node3D, part: Dictionary, surface: Material, part_name: String, relief: float, mode: Mode, soft: bool = false) -> void:
	var body: Node3D = Node3D.new() if soft else StaticBody3D.new()
	body.name = part_name
	body.position = part["pos"]
	body.rotation_degrees = part["rot"]
	var size: Vector3 = part["size"]
	var mesh: PrimitiveMesh
	var shape: Shape3D
	if part["shape"] == "cylinder":
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = size.x * 0.5 * float(part.get("top_radius_scale", 1.0))
		cylinder.bottom_radius = size.x * 0.5 * float(part.get("bottom_radius_scale", 1.0))
		cylinder.height = size.y
		cylinder.radial_segments = 16
		cylinder.rings = 1
		mesh = cylinder
		if is_equal_approx(cylinder.top_radius, cylinder.bottom_radius):
			var cylinder_shape := CylinderShape3D.new()
			cylinder_shape.radius = cylinder.top_radius
			cylinder_shape.height = size.y
			shape = cylinder_shape
		else:
			shape = cylinder.create_convex_shape()
	else:
		if mode == Mode.RUNTIME:
			mesh = _unit_box
		else:
			var box := BoxMesh.new()
			box.size = size
			mesh = box
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape = box_shape
	var instance := MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	if mesh == _unit_box:
		instance.scale = size
	var fixed := MapMaterials.material(str(part.get("mat", "")), relief)
	instance.material_override = fixed if fixed != null else surface
	body.add_child(instance)
	parent.add_child(body)
	if soft:
		return
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	body.add_child(collision)


## Uses the same triangulated solid in the editor and runtime.
static func _drawn_surface(mesh: ArrayMesh, material: Material, mode: Mode) -> Node3D:
	var root := Node3D.new()
	if mesh == null:
		return root
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	if mode == Mode.EDITOR:
		root.set_meta(&"pick_faces", mesh.get_faces())
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(instance)
	body.add_child(collision)
	root.add_child(body)
	return root


## A wedge rising toward local -Z: mesh and (optionally) a convex collider of the same shape.
static func _wedge(parent: Node3D, size: Vector3, surface: Material, visible: bool, body_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	var mesh := PrismMesh.new()
	# PrismMesh slopes along X (apex at -X when left_to_right = 0). Build it rotated so the
	# slope runs along local Z with the high side at -Z.
	mesh.size = Vector3(size.z, size.y, size.x)
	mesh.left_to_right = 0.0
	if visible:
		var instance := MeshInstance3D.new()
		instance.name = "Mesh"
		instance.mesh = mesh
		instance.material_override = surface
		instance.position.y = size.y / 2.0
		instance.rotation_degrees.y = -90.0
		body.add_child(instance)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = mesh.create_convex_shape()
	collision.position.y = size.y / 2.0
	collision.rotation_degrees.y = -90.0
	body.add_child(collision)
	parent.add_child(body)
	return body


static func _ramp(size: Vector3, surface: Material) -> Node3D:
	var root := Node3D.new()
	_wedge(root, size, surface, true, "Body")
	return root


static func _stairs(size: Vector3, surface: Material) -> Node3D:
	var root := Node3D.new()
	var steps := maxi(1, roundi(size.y / STEP_HEIGHT))
	var rise := size.y / float(steps)
	var run := size.z / float(steps)
	for i: int in steps:
		var top := rise * float(i + 1)
		# Step i sits at the low (+Z) end for i = 0 and climbs toward -Z.
		var z := size.z / 2.0 - run * (float(i) + 0.5)
		var box := BoxMesh.new()
		box.size = Vector3(size.x, top, run)
		var step := MeshInstance3D.new()
		step.name = "Step%d" % i
		step.mesh = box
		step.material_override = surface
		step.position = Vector3(0, top / 2.0, z)
		root.add_child(step)
	# CharacterBody3D does not auto-step, so walking uses a solid wedge whose top runs from the
	# floor at +Z to the top of the last step at -Z. Solid (not a thin sheet) so nothing can
	# walk or shoot through the space under the steps.
	var slope := _wedge(root, size, surface, false, "Slope")
	slope.set_meta(&"is_walk_slope", true)
	return root


static func _marker(size: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = size.x / 2.0
	body_mesh.height = size.y
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = material
	body.position.y = size.y / 2.0
	root.add_child(body)
	root.add_child(_arrow(material))
	return root


## Facing arrow along -Z.
static func _arrow(material: Material) -> MeshInstance3D:
	var arrow_mesh := PrismMesh.new()
	arrow_mesh.size = Vector3(0.5, 0.6, 0.05)
	var arrow := MeshInstance3D.new()
	arrow.mesh = arrow_mesh
	arrow.material_override = material
	arrow.position = Vector3(0, 0.05, -0.7)
	arrow.rotation_degrees = Vector3(-90, 0, 0)
	return arrow


## Editor-only diamond with a caption (anchors and AI hints). Invisible point at runtime.
static func _point_marker(color: Color, caption: String, with_arrow: bool, mode: Mode) -> Node3D:
	var root := Node3D.new()
	if mode == Mode.RUNTIME:
		return root
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh.radial_segments = 4
	mesh.rings = 2
	var gem := MeshInstance3D.new()
	gem.mesh = mesh
	gem.material_override = material
	gem.position.y = 0.3
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gem)
	if with_arrow:
		root.add_child(_arrow(material))
	root.add_child(_caption(caption, 0.75, 36, color))
	return root


static func _caption(text: String, height: float, font_size: int, color: Color = Color.WHITE) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = font_size
	label.pixel_size = 0.01
	label.modulate = color
	label.position.y = height
	label.no_depth_test = true
	return label


static func _light(type: String, props: Dictionary, mode: Mode) -> Node3D:
	var root := Node3D.new()
	var color := Color.from_string(str(props.get("color", "ffffff")), Color.WHITE)
	var light: Light3D
	if type == "light_spot":
		var spot := SpotLight3D.new()
		spot.spot_range = clampf(float(props.get("range", 10.0)), 1.0, 60.0)
		spot.spot_angle = clampf(float(props.get("angle", 40.0)), 5.0, 85.0)
		spot.rotation_degrees.x = -90.0
		light = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = clampf(float(props.get("range", 8.0)), 1.0, 60.0)
		light = omni
	light.name = "Light"
	light.light_color = color
	light.light_energy = clampf(float(props.get("energy", 1.5)), 0.0, 16.0)
	root.add_child(light)
	if mode == Mode.EDITOR:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mesh := SphereMesh.new()
		mesh.radius = 0.15
		mesh.height = 0.3
		var bulb := MeshInstance3D.new()
		bulb.mesh = mesh
		bulb.material_override = material
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bulb)
	return root


## The light inside a lamp fixture. It casts no shadow, so the fixture's own glass never darkens it.
static func _fixture_light(type: String, size: Vector3, props: Dictionary) -> OmniLight3D:
	var defaults := PieceCatalog.fixture_light(type)
	var omni := OmniLight3D.new()
	omni.name = "Light"
	omni.position = PieceCatalog.fixture_light_position(type, size)
	omni.omni_range = clampf(float(props.get("range", defaults.get("range", 8.0))), 1.0, 60.0)
	omni.light_energy = clampf(float(props.get("energy", defaults.get("energy", 1.5))), 0.0, 16.0)
	omni.light_color = Color.from_string(str(props.get("color", defaults.get("color", "ffffff"))), Color.WHITE)
	return omni


static func _zone(piece: Dictionary, size: Vector3, mode: Mode) -> Node3D:
	var root := Node3D.new()
	var type := str(piece["type"])
	var props: Dictionary = piece.get("props", {})
	if mode == Mode.RUNTIME:
		if type == "bombsite":
			# Faint painted floor so players can see the site boundary.
			var paint := MeshInstance3D.new()
			var paint_mesh := BoxMesh.new()
			paint_mesh.size = Vector3(size.x, 0.02, size.z)
			paint.mesh = paint_mesh
			paint.material_override = _zone_material(Color(0.95, 0.3, 0.3, 0.18))
			paint.position.y = 0.011
			root.add_child(paint)
		elif type.begins_with("course_"):
			# Movement course pads stay visible in play: a coloured floor and a caption.
			var pad := MeshInstance3D.new()
			var pad_mesh := BoxMesh.new()
			pad_mesh.size = Vector3(size.x, 0.03, size.z)
			pad.mesh = pad_mesh
			var pad_color := PieceCatalog.color(type)
			pad.material_override = _zone_material(Color(pad_color.r, pad_color.g, pad_color.b, 0.45))
			pad.position.y = 0.016
			root.add_child(pad)
			root.add_child(_caption(_course_caption(type, props), 2.4, 64))
		return root
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.material_override = _zone_material(PieceCatalog.color(type))
	box.position.y = size.y / 2.0
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(box)
	var text := ""
	match type:
		"bombsite":
			text = "SITE %s" % props.get("site", "?")
		"buy_zone":
			text = "BUY (%s)" % props.get("team", "?")
		"callout":
			text = str(props.get("name", "Callout"))
		"course_start", "course_checkpoint", "course_finish":
			text = _course_caption(type, props)
	root.add_child(_caption(text, size.y + 0.3, 64))
	return root


static func _course_caption(type: String, props: Dictionary) -> String:
	match type:
		"course_start":
			return "START"
		"course_checkpoint":
			return "CHECKPOINT %d" % int(props.get("order", 1))
	return "FINISH"


static func _zone_material(color: Color) -> StandardMaterial3D:
	if _zone_materials.has(color):
		return _zone_materials[color]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = false
	_zone_materials[color] = material
	return material


## Spawn points of a team ("attack" / "defence") as [position, yaw_radians] pairs.
static func spawn_points(doc: MapDocument, team: String) -> Array[Array]:
	var list: Array[Array] = []
	for piece: Dictionary in doc.pieces:
		if PieceCatalog.kind(str(piece["type"])) == "marker" and piece.get("props", {}).get("team", "") == team:
			list.append([piece["position"], deg_to_rad(float(piece["rotation_y"]))])
	return list
