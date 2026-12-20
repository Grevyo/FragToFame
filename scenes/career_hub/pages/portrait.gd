extends RefCounted
## Photograph the actual wardrobe rig once. No animation or viewport runs after capture.
static func add_to(parent: Control, look: CharacterAppearance) -> void:
	if look == null or look.body.is_empty():
		return
	var frame := TextureRect.new()
	frame.name = "PlayerPortrait"
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.custom_minimum_size = Vector2(0, 168)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var view := SubViewport.new()
	view.size = Vector2i(480, 336)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	frame.add_child(view)
	var rig := CharacterRig.new()
	view.add_child(rig)
	rig.apply(look)
	rig.rotation.y = -0.28
	rig.play(&"Idle_Neutral", 0.0)
	if rig.animation_player != null:
		rig.animation_player.seek(0.35, true)
	var height := maxf(1.0, rig.top_height())
	var camera := Camera3D.new()
	camera.fov = 26
	camera.position = Vector3(0, height * 0.865, height * 0.84)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("24384b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bccfe5")
	env.ambient_light_energy = 0.42
	camera.environment = env
	view.add_child(camera)
	preload("res://src/characters/ink.gd").attach(camera)
	for angle: Vector3 in [Vector3(-32, 35, 0), Vector3(-18, -135, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 0.78
		view.add_child(light)
	frame.texture = view.get_texture()
	# Keep the viewport texture on the GPU, release the animated model.
	RenderingServer.frame_post_draw.connect(rig.queue_free, CONNECT_ONE_SHOT)
