extends RefCounted
## Build a rigid magazine from a weapon's existing mesh or weighted triangles.
## Never modify imported meshes. Cache the split once per model for all players.
const ROOTS := {
	&"wpn_ak47": "Cube_008", &"wpn_m4a1": "Magazine", &"wpn_m14_ebr": "Object_16",
	&"wpn_mk23": "magazine_11", &"wpn_sks": "sks_AC_LOW_blinn1_0",
}
const JOINTS := {
	&"wpn_desert_eagle": "MAG_02", &"wpn_g17": "mag_Armature",
	&"wpn_m1911": "mag_03", &"wpn_l118a1": "mag_01",
}
## Hand-made parts' materials by colour, shared by every copy.
static var _finishes: Dictionary[Color, StandardMaterial3D] = {}
static var _splits: Dictionary[String, Array] = {}


static func build(id: StringName, model: Node3D, gun: Node3D) -> Node3D:
	var group := Node3D.new()
	group.name = "MagazineAssembly"
	gun.add_child(group)
	if ROOTS.has(id):
		var part := model.find_child(ROOTS[id], true, false) as Node3D
		if part != null:
			var at := WeaponVisual._local_transform(part, gun)
			part.owner = null
			part.reparent(group, false)
			part.transform = at
	elif JOINTS.has(id):
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var instance := node as MeshInstance3D
			if instance.skin == null:
				continue
			var key := String(id) + "/" + String(instance.name)
			if not _splits.has(key):
				_splits[key] = _split(instance, gun, JOINTS[id])
			var parts := _splits[key]
			if parts.is_empty():
				continue
			if parts[0] == null:
				instance.visible = false
			else:
				instance.mesh = parts[0]
			var moving := MeshInstance3D.new()
			moving.mesh = parts[1]
			group.add_child(moving)
	elif id == &"wpn_m24":
		# This asset has only a solid stock. Add a detachable box below the receiver.
		_box(group, Vector3(-0.009, -0.039, 0.145), Vector3(0.024, 0.102, 0.082), Color("363a39"))
		_box(group, Vector3(-0.009, -0.089, 0.145), Vector3(0.029, 0.009, 0.087), Color("191d21"))
		for z: float in [0.122, 0.162]:
			_box(group, Vector3(-0.009, -0.042, z), Vector3(0.026, 0.075, 0.006), Color("252a2d"))
	if group.get_child_count() == 0:
		group.free()
		return null
	return group


static func _box(group: Node3D, at: Vector3, size: Vector3, colour: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	if not _finishes.has(colour):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = colour
		finish.metallic = 0.45
		finish.roughness = 0.6
		_finishes[colour] = finish
	box.material = _finishes[colour]
	var part := MeshInstance3D.new()
	part.mesh = box
	part.position = at
	group.add_child(part)


## Keep material slots and source vertex weights on the stationary part. Bake the
## moving triangles in weapon space, including their original Coat coordinates.
static func _split(instance: MeshInstance3D, gun: Node3D, joint: String) -> Array:
	var skeleton := instance.get_node_or_null(instance.skeleton) as Skeleton3D
	if skeleton == null:
		return []
	var root := skeleton.find_bone(joint)
	if root < 0:
		return []
	var moving_binds: Dictionary[int, bool] = {}
	for i: int in instance.skin.get_bind_count():
		var b := instance.skin.get_bind_bone(i)
		if b < 0:
			b = skeleton.find_bone(instance.skin.get_bind_name(i))
		while b >= 0:
			if b == root:
				moving_binds[i] = true
				break
			b = skeleton.get_bone_parent(b)
	var stationary := ArrayMesh.new()
	var moving := ArrayMesh.new()
	var geometry := WeaponVisual.mesh_geometry(instance, gun)
	var points: PackedVector3Array = geometry[0]
	var uvs: PackedVector2Array = geometry[1]
	var offset := 0
	for surface: int in instance.mesh.get_surface_count():
		var arrays := instance.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var order := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			order = arrays[Mesh.ARRAY_INDEX]
		if order.is_empty():
			order = PackedInt32Array(range(vertices.size()))
		var width := int(float(bones.size()) / vertices.size())
		var keep := PackedInt32Array()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		var mat := instance.mesh.surface_get_material(surface)
		for f: int in range(0, order.size(), 3):
			var weight := 0.0
			for j: int in 3:
				var start := order[f+j] * width
				for k: int in width:
					if moving_binds.has(bones[start+k]):
						weight += weights[start+k]
			for j: int in 3:
				if weight > 1.5:
					tool.set_uv(uvs[offset+f+j])
					tool.add_vertex(points[offset+f+j])
				else:
					keep.append(order[f+j])
		offset += order.size()
		if keep.size() < order.size():
			tool.set_material(mat)
			tool.generate_normals()
			tool.generate_tangents()
			tool.commit(moving)
		if not keep.is_empty():
			arrays[Mesh.ARRAY_INDEX] = keep
			stationary.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			stationary.surface_set_material(stationary.get_surface_count()-1, mat)
	if moving.get_surface_count() == 0:
		return []
	return [stationary if stationary.get_surface_count() > 0 else null, moving]
