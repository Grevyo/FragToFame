class_name MapBatcher
extends RefCounted
## Joins a built map's meshes into a few large ones for play. A map is hundreds of separate
## boxes, and every one is a draw the processor has to prepare several times a frame (once for the
## view and once for each shadow range). Pieces that share a material and a part of the map are
## drawn together instead; colliders and piece nodes stay exactly as they were.
##
## Runtime only: the editor keeps one mesh per piece so each can be picked and changed.

## Side of the square areas pieces are grouped by (metres): small enough that what is out of view
## is still skipped.
const CELL: float = 24.0


## Batches every opaque mesh under [param map_root]. Returns the number of batches made.
static func batch(map_root: Node3D) -> int:
	var groups: Dictionary[Array, Array] = {}
	for node: Node in map_root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.mesh == null or not instance.visible or not _can_join(instance.material_override):
			continue
		var at := _to_root(instance, map_root)
		var centre := at * instance.mesh.get_aabb().get_center()
		var key := [instance.material_override, floori(centre.x / CELL), floori(centre.z / CELL), instance.cast_shadow]
		if not groups.has(key):
			groups[key] = []
		groups[key].append([instance, at])
	var made := 0
	for key: Array in groups:
		if groups[key].size() < 2:
			continue
		map_root.add_child(_join(groups[key], key[0] as Material, int(key[3])))
		made += 1
	return made


static func _join(members: Array, material: Material, shadow: int) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for member: Array in members:
		var instance := member[0] as MeshInstance3D
		for surface: int in instance.mesh.get_surface_count():
			tool.append_from(_indexed(instance.mesh, surface), 0, member[1] as Transform3D)
		instance.get_parent().remove_child(instance)
		instance.free()
	var joined := MeshInstance3D.new()
	joined.name = "Batch"
	joined.mesh = tool.commit()
	joined.material_override = material
	joined.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
	return joined


## One surface of [param mesh] on its own, with an index list. Drawn surfaces (floors, brushes) have
## none, and once a joined mesh has any indices, vertices nothing points at are never drawn. Boxes and
## cylinders, most of any map, already have one and are used as they are.
static func _indexed(mesh: Mesh, surface: int) -> Mesh:
	if mesh is PrimitiveMesh:
		return mesh
	var tool := SurfaceTool.new()
	tool.create_from(mesh, surface)
	tool.index()
	return tool.commit()


## See-through pieces are drawn back to front one by one, so they stay apart; so does anything
## whose look depends on the piece's own position (only world-mapped materials can be joined).
static func _can_join(material: Material) -> bool:
	var standard := material as StandardMaterial3D
	return standard != null and standard.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and standard.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED


static func _to_root(node: Node3D, root: Node3D) -> Transform3D:
	var at := node.transform
	var parent := node.get_parent_node_3d()
	while parent != null and parent != root:
		at = parent.transform * at
		parent = parent.get_parent_node_3d()
	return at
