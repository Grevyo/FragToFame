class_name AimDirector
extends TrainingDirector
## Runs one of the aim trainer's drills ([AimSession]) in the FPS runtime: shows its targets and tells it what was shot.

const TARGET_COLOUR: Color = Color("ff8a3d")

var _shown: Dictionary[int, Node3D] = {}


func aim() -> AimSession:
	return session as AimSession


func begin(drill: StringName, level: SandboxLevel, player: FirstPersonController, rng: RandomNumberGenerator = null) -> void:
	super(drill, level, player, rng)
	# Counted when it is fired, before what it hits is known: a session has to know which bullet of a burst hit.
	player.weapons.shot_attempted.connect(func(_weapon: StringName) -> void: session.record_shot())


func _on_shot(_origin: Vector3, _end: Vector3, _result: Hitscan.Result) -> void:
	pass


func _make_session(drill: StringName, rng: RandomNumberGenerator) -> TrainingSession:
	return AimSession.new(drill, 0, rng)


func status_text() -> String:
	if session == null or session.phase != TrainingSession.Phase.RUNNING:
		return super()
	var run := aim()
	var title := TrainingDrills.drill_name(drill_id).to_upper()
	var accuracy := roundi(100.0 * run.hits / maxf(run.shots, 1.0))
	match drill_id:
		TrainingDrills.PEEK:
			return "%s · %d of %d · %d hit" % [title, run.rep, int(TrainingDrills.DRILLS[drill_id]["reps"]), run.cleared]
		TrainingDrills.NERVE:
			return "%s · %d cleared · %d %s left" % [title, run.cleared, run.lives, "life" if run.lives == 1 else "lives"]
		TrainingDrills.SPRAY:
			return "%s · %.0f s · %d%% of the late bullets hit" % [title, run.time_left(), roundi(100.0 * run.late_hits / maxf(run.late_shots, 1.0))]
		TrainingDrills.STRAFE:
			if run.targets.is_empty():
				return "%s · %.0f s · run!" % [title, run.time_left()]
	return "%s · %.0f s · %d cleared · %d%% accuracy" % [title, run.time_left(), run.cleared, accuracy]


func _physics_process(delta: float) -> void:
	if session != null:
		aim().speed = _player.horizontal_speed()
	super(delta)
	if session == null:
		return
	# Nobody reloads here: a new magazine is in as soon as the trigger is let go.
	if not _player.weapons.trigger:
		_player.weapons.refill_all()
	_show_targets()


func _show_targets() -> void:
	var up: Dictionary[int, bool] = {}
	for target: AimSession.Target in aim().targets:
		up[target.id] = true
		if not _shown.has(target.id):
			_shown[target.id] = _build(target)
		_shown[target.id].position = target.at
	for id: int in _shown.keys():
		if not up.has(id):
			_shown[id].queue_free()
			_shown.erase(id)


func _build(target: AimSession.Target) -> Node3D:
	var node := Node3D.new()
	var health := Health.new()
	health.max_health = 1000000  # The session decides when it is cleared.
	health.owner_id = str(target.id)
	node.add_child(health)
	var ball := SphereShape3D.new()
	ball.radius = target.radius
	node.add_child(Hitbox.create(DamageModel.ZONE_CHEST, ball, Vector3.ZERO, health))
	var mesh := SphereMesh.new()
	mesh.radius = target.radius
	mesh.height = target.radius * 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = TARGET_COLOUR
	material.emission_enabled = true
	material.emission = TARGET_COLOUR
	material.emission_energy_multiplier = 0.6
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	node.add_child(visual)
	_level.targets_root.add_child(node)
	return node


func _on_hit(_info: DamageInfo, target: Health, _killed: bool) -> void:
	if target.owner_id.is_valid_int() and _shown.has(target.owner_id.to_int()):
		aim().record_target_hit(target.owner_id.to_int())
		# Gone at once, so that the next shot does not hit a target that is no more.
		_show_targets()
