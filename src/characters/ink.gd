extends RefCounted
## One depth-only ink overlay for the whole camera, before glass, smoke and HUD.
## No per-mesh outline passes or colour-buffer copy.
static func attach(camera: Camera3D) -> void:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://src/characters/ink.gdshader")
	ink.render_priority = Material.RENDER_PRIORITY_MIN
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.material = ink
	var layer := MeshInstance3D.new()
	layer.name = "Ink"
	layer.mesh = quad
	layer.position.z = -1.0
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.ignore_occlusion_culling = true
	camera.add_child(layer)
