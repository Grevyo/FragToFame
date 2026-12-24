class_name MatchViewer
extends CanvasLayer
## Watches simulated rounds in 3D: builds the map, puts ten characters in it and lets them do what the
## [RoundReplay] says happened, with a camera that finds the action. It never decides anything: the round is
## over before it is shown. It knows nothing of the career; whoever opens it hands it rounds ([method play])
## and hears when one has been seen ([signal round_seen]).

signal round_seen()
## The viewer wants to be closed (it hides itself; its owner may show it again).
signal closed()
signal timeout_wanted()

enum View { ACTION, PLAYER, ABOVE, FREE }

const Graphics := preload("res://scenes/fps_sandbox/fps_graphics.gd")
const LAYER: int = 40
const VIEW_NAMES: Array[String] = ["action", "player", "above", "free"]
const SPEEDS: Array[float] = [1.0, 2.0, 4.0, 0.5]
const INTRO: float = 1.6
const OUTRO: float = 3.0
const ROUND_SECONDS: float = 105.0
const BOMB_SECONDS: float = 40.0
## The action camera goes to a fight this long before it, and stays at least this long with someone.
const ACTION_AHEAD: float = 5.0
const STAY: float = 3.0
const THROW_SECONDS: float = 0.8
const SHOT_GAP: float = 0.09

var hud: MatchViewerHud
var map_id: String = ""
var replay: RoundReplay
var motion: RoundChoreographer.Motion
## Seconds into the round; below 0 the round is about to start.
var time: float = 0.0
var speed: int = 0
var paused: bool = false
var view: View = View.ACTION
var subject: int = 0
var team_names: Array[String] = ["", ""]
var colours: Array[Color] = [Color("b8542a"), Color("2e7d8c")]

var _viewport: SubViewport
var _world: Node3D
var _level: SandboxLevel
var _camera: SpectatorCamera
var _fly: EditorFlyCamera
var _fighters: Array[Node3D] = []
var _avatars: Array[CharacterAvatar] = []
var _tags: Array[Label3D] = []
var _who: Array[String] = []
var _health: Array[int] = []
var _bomb: BombDevice
## The navigation map people walk on, and its region.
var _ways: Array[RID] = []
var _next_event: int = 0
var _stayed: float = 0.0
var _running: bool = false
var _told: bool = false
var _exploded: bool = false
var _tracer_mesh := BoxMesh.new()
var _tracer_material := StandardMaterial3D.new()


func _init() -> void:
	layer = LAYER
	name = "MatchViewer"


func _ready() -> void:
	var back := ColorRect.new()
	back.color = F2FTheme.BG
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.audio_listener_enable_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(_viewport)
	hud = MatchViewerHud.new()
	add_child(hud)
	hud.pressed.connect(_on_pressed)
	_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_material.albedo_color = Color(1.0, 0.85, 0.45, 0.9)


## Shows [param next] from its start. [param names]: both teams, in the replay's order. Builds the map first when
## it is another one. Returns "" or why it cannot be shown.
func play(next: RoundReplay, names: Array[String]) -> String:
	_running = false
	visible = true
	team_names = names
	if next.map_id != map_id:
		hud.banner.text = "Going to the match…"
		# Let that reach the screen: building a map takes a moment.
		await get_tree().process_frame
		await get_tree().process_frame
		var problem := await _build_map(next.map_id)
		if not problem.is_empty():
			return problem
	replay = next
	_dress()
	motion = RoundChoreographer.new(_walk, _sees, _ground).work_out(replay)
	_health.clear()
	for index: int in replay.players.size():
		_health.append(100)
	hud.show_players(replay, team_names, colours)
	hud.clear_feed()
	hud.score.text = "%s  %d – %d  %s" % [team_names[0], replay.score[0], replay.score[1], team_names[1]]
	hud.caption.text = "Round %d" % replay.number
	hud.banner.text = "Round %d" % replay.number
	_level.utility.clear()
	_next_event = 0
	_stayed = INF
	_told = false
	_exploded = false
	time = -INTRO
	_running = true
	_place(0.0)
	_choose()
	_aim_camera(0.0, true)
	return ""


## Something to read in the middle while nothing plays (a break).
func say(text: String) -> void:
	hud.banner.text = text


func is_playing() -> bool:
	return _running


# --- The map -----------------------------------------------------------------------------------

func _build_map(id: String) -> String:
	var doc := OfficialMaps.find_map(id, MapStorage.new())
	if doc == null:
		return "This map cannot be shown."
	if _world != null:
		_viewport.remove_child(_world)
		_world.queue_free()
	_fighters.clear()
	_avatars.clear()
	_tags.clear()
	_who.clear()
	_world = Node3D.new()
	_world.name = "Watched"
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	_world.add_child(sun)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_SKY
	surroundings.environment.sky = Sky.new()
	surroundings.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	surroundings.environment.ssao_enabled = true
	_world.add_child(surroundings)
	_level = SandboxLevel.new()
	_world.add_child(_level)
	_viewport.add_child(_world)
	_level.load_map(doc, false)
	# The field goes at the pace of the picture.
	_level.utility.set_physics_process(false)
	MapLighting.apply_atmosphere(doc.lighting, sun, surroundings.environment)
	MapLighting.apply(doc.lighting, sun, surroundings.environment)
	var light := surroundings.environment
	Graphics.fill_shadows(light, VideoSettings.DEFAULTS["shadow"], VideoSettings.DEFAULTS["exposure"], light.ambient_light_color, light.ambient_light_energy)
	_camera = SpectatorCamera.new()
	_world.add_child(_camera)
	preload("res://src/characters/ink.gd").attach(_camera)
	_fly = EditorFlyCamera.new()
	_world.add_child(_fly)
	_bomb = BombDevice.new()
	_world.add_child(_bomb)
	_camera.make_current()
	_free_ways()
	_ways = NavigationBuilder.make_map(NavigationBuilder.bake_mesh(_level.map_root))
	# Collisions are there after the next physics steps.
	for step: int in 2:
		await get_tree().physics_frame
	map_id = id
	return ""


func _free_ways() -> void:
	for rid: RID in _ways:
		NavigationServer3D.free_rid(rid)
	_ways.clear()


func _exit_tree() -> void:
	_free_ways()


func _walk(from: Vector3, to: Vector3) -> PackedVector3Array:
	var way := NavigationServer3D.map_get_path(_ways[0], from, to, true)
	return way if way.size() >= 2 and way[-1].distance_to(to) < 2.0 else PackedVector3Array([from, to])


func _sees(from: Vector3, to: Vector3) -> bool:
	return _world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Hitscan.LAYER_WORLD)).is_empty()


func _ground(point: Vector3) -> Vector3:
	var near := NavigationServer3D.map_get_closest_point(_ways[0], point)
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(near + Vector3(0, 0.9, 0),
		near - Vector3(0, 1.2, 0), Hitscan.LAYER_WORLD))
	return hit["position"] if not hit.is_empty() else near


# --- The players -------------------------------------------------------------------------------

## The ten of this round, each keeping their looks from round to round.
func _dress() -> void:
	var now: Array[String] = []
	for player: Dictionary in replay.players:
		now.append(str(player["id"]))
	if now != _who:
		for fighter: Node3D in _fighters:
			fighter.queue_free()
		_fighters.clear()
		_avatars.clear()
		_tags.clear()
		for player: Dictionary in replay.players:
			_add_fighter(player)
		_who = now
	for index: int in _avatars.size():
		if _avatars[index] != null:
			_avatars[index].revive()
			_avatars[index].set_weapon(CharacterAvatar.held_model(StringName(str(replay.players[index]["weapon"]))))
		_fighters[index].rotation = Vector3.ZERO
		_tags[index].visible = true


func _add_fighter(player: Dictionary) -> void:
	var colour := colours[int(player["team"])]
	var fighter := Node3D.new()
	_world.add_child(fighter)
	var look := CharacterAvatar.bot_look(hash(str(player["id"])), colour)
	var avatar: CharacterAvatar = null
	if look != null:
		avatar = CharacterAvatar.new()
		fighter.add_child(avatar)
		avatar.apply(look)
	else:
		fighter.add_child(_plain_body(colour))
	var tag := Label3D.new()
	tag.text = str(player["name"])
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = true
	tag.pixel_size = 0.0011
	tag.font_size = 24
	tag.outline_size = 8
	tag.modulate = colour.lightened(0.45)
	tag.position.y = 2.1
	fighter.add_child(tag)
	_fighters.append(fighter)
	_avatars.append(avatar)
	_tags.append(tag)


## Without installed characters: a capsule in the team's colour, as bots have.
static func _plain_body(colour: Color) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.8
	body.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	body.material_override = material
	body.position.y = 0.9
	return body


func _place(at: float) -> void:
	for index: int in _fighters.size():
		_fighters[index].global_position = motion.position_of(index, at)
		_fighters[index].rotation.y = motion.yaw_of(index, at)


# --- Playing -----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if visible and _running and not paused and _level != null:
		_level.utility.step(delta * SPEEDS[speed])


func _process(delta: float) -> void:
	if not visible or not _running:
		return
	var passed := 0.0 if paused else delta * SPEEDS[speed]
	time += passed
	if time >= 0.0 and time - passed < 0.0:
		hud.banner.text = ""
	var shown := clampf(time, 0.0, motion.seconds)
	_place(shown)
	while _next_event < motion.events.size() and float(motion.events[_next_event]["at"]) <= time:
		_happen(motion.events[_next_event])
		_next_event += 1
	_show_bomb(shown)
	_show_clock(shown)
	_stayed += passed
	_choose()
	_aim_camera(delta)
	if time >= motion.seconds and not _told:
		_told = true
		_end()
	if time >= motion.seconds + OUTRO:
		_running = false
		round_seen.emit()


func _end() -> void:
	var after: Array[int] = replay.score.duplicate()
	after[replay.winner] += 1
	hud.score.text = "%s  %d – %d  %s" % [team_names[0], after[0], after[1], team_names[1]]
	hud.banner.text = "%s win the round: %s" % [team_names[replay.winner], MatchTimeline.how_text(replay.how)]
	if replay.how == "detonated" and not _exploded:
		_exploded = true
		UtilityVisuals.burst(_level.utility, _bomb.global_position + Vector3(0, 1, 0), Color(1.0, 0.6, 0.3), 14.0, 26.0, 0.9, 1.0)
		SoundPlayer.play_at(_world, &"bomb_explode", _bomb.global_position, &"explosion")


func _happen(event: Dictionary) -> void:
	var by := int(event["by"])
	var on := int(event["to"])
	match str(event["kind"]):
		"burst":
			if by >= 0 and on >= 0:
				for shot: int in int(event["rounds"]):
					get_tree().create_timer(shot * SHOT_GAP / SPEEDS[speed]).timeout.connect(_shot.bind(by, on, StringName(str(event["weapon"])), _who))
		"damage":
			_health[on] = maxi(_health[on] - int(event["hp"]), 0)
			hud.set_health(on, _health[on])
		"kill":
			_health[on] = 0
			hud.set_health(on, 0)
			_tags[on].visible = false
			if _avatars[on] != null:
				_avatars[on].die()
			else:
				_fighters[on].rotation.x = -PI / 2.0
			hud.add_kill("%s  [%s%s]  %s" % [_name(by), MatchTimeline.weapon_name(str(event["weapon"])), ", headshot" if bool(event["headshot"]) else "", _name(on)])
		"throw":
			_throw(by, StringName(str(event["item"])), int(event["place"]), bool(event["good"]))
		"planted":
			hud.add_kill("%s planted the bomb" % _name(by))
			_bomb.global_position = motion.position_of(by, time)
			SoundPlayer.play_at(_world, &"bomb_planted", _bomb.global_position, &"bomb")
		"defused":
			hud.add_kill("%s defused the bomb" % _name(by))
			SoundPlayer.play_at(_world, &"bomb_defused", _bomb.global_position, &"bomb")


func _name(player: int) -> String:
	return str(replay.players[player]["name"]) if player >= 0 else "—"


## [param of] is who was playing when the shot was fired: another round may have begun since.
func _shot(by: int, on: int, weapon: StringName, of: Array[String]) -> void:
	if of != _who or not _running or by >= _fighters.size():
		return
	var from := _fighters[by].global_position + _fighters[by].basis * Vector3(0.12, 1.42, -0.75)
	var to := _fighters[on].global_position + Vector3(randf_range(-0.25, 0.25), randf_range(0.9, 1.6), randf_range(-0.25, 0.25))
	var slot := SoundCatalog.shot_for(weapon)
	if not slot.is_empty():
		SoundPlayer.play_at(_world, slot, from, &"shot")
	var length := from.distance_to(to)
	if length < 0.5:
		return
	var tracer := MeshInstance3D.new()
	tracer.mesh = _tracer_mesh
	tracer.material_override = _tracer_material
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(tracer)
	tracer.global_position = from.lerp(to, 0.5)
	tracer.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	tracer.scale = Vector3(0.018, 0.018, length)
	get_tree().create_timer(0.07).timeout.connect(tracer.queue_free)


## A grenade lobbed to the place it is meant for; a bad one falls short.
func _throw(by: int, item: StringName, place: int, good: bool) -> void:
	if place < 0:
		return
	var from := _fighters[by].global_position + Vector3(0, 1.6, 0)
	var to := _ground(replay.places[place]["centre"])
	if not good:
		to = _ground(from.lerp(to, 0.55))
	var model := UtilityModels.build(item)
	if model == null:
		model = Node3D.new()
	_world.add_child(model)
	model.global_position = from
	var arc := maxf(from.distance_to(to) * 0.22, 1.2)
	var flight := model.create_tween()
	flight.tween_method(func(share: float) -> void:
		model.global_position = from.lerp(to, share) + Vector3(0, 4.0 * arc * share * (1.0 - share), 0)
		model.rotation = Vector3(share * 9.0, share * 5.0, 0), 0.0, 1.0, THROW_SECONDS / SPEEDS[speed])
	var round_number := replay.number
	flight.finished.connect(func() -> void:
		model.queue_free()
		if _running and replay.number == round_number:
			_level.utility.show_effect(item, to + Vector3(0, 0.15, 0)))


func _show_bomb(shown: float) -> void:
	if time >= motion.planted_at:
		_bomb.visible = true
		var left := maxf(BOMB_SECONDS - (time - motion.planted_at), 0.0)
		if time >= motion.seconds:
			_bomb.planted = false
		else:
			_bomb.set_planted(left, BOMB_SECONDS)
		return
	_bomb.planted = false
	var carrier := _carrier(int(shown))
	_bomb.visible = carrier < 0
	if carrier >= 0:
		_bomb.global_position = motion.position_of(carrier, shown)


## Who carries the bomb in that second, or -1 when it lies on the ground.
func _carrier(second: int) -> int:
	for index: int in replay.flags.size():
		if replay.flags[index][mini(second, replay.flags[index].size() - 1)] & RoundReplay.BOMB:
			return index
	return -1


func _show_clock(shown: float) -> void:
	var planted := time >= motion.planted_at
	var left := ceili(maxf(BOMB_SECONDS - (shown - motion.planted_at) if planted else ROUND_SECONDS - shown, 0.0))
	@warning_ignore("integer_division")
	hud.clock.text = "%s%d:%02d" % ["Bomb " if planted else "", left / 60, left % 60]


# --- Cameras -----------------------------------------------------------------------------------

## Who the camera is with. The action camera knows what is about to happen and goes there in time.
func _choose() -> void:
	if view != View.ACTION:
		return
	if _stayed < STAY and time < motion.died[subject] + 1.2:
		return
	var best := -1
	for index: int in range(_next_event, motion.events.size()):
		var event := motion.events[index]
		if float(event["at"]) > time + ACTION_AHEAD:
			break
		if str(event["kind"]) in ["kill", "planted", "defused"] and int(event["by"]) >= 0 and time < motion.died[int(event["by"])]:
			best = int(event["by"])
			break
	if best < 0 and time < motion.died[subject]:
		return
	if best < 0:
		best = _carrier(int(clampf(time, 0.0, motion.seconds)))
	if best < 0 or time >= motion.died[best]:
		best = _living(subject, 1)
	if best != subject:
		subject = best
		_stayed = 0.0


## The next player still alive from [param from] on.
func _living(from: int, step: int) -> int:
	var count := _fighters.size()
	for offset: int in range(1, count + 1):
		var index := posmod(from + offset * step, count)
		if time < motion.died[index]:
			return index
	return from


func _aim_camera(delta: float, at_once: bool = false) -> void:
	hud.watching.text = {View.ACTION: "Watching %s" % _name(subject), View.PLAYER: "Watching %s" % _name(subject),
		View.ABOVE: "From above: hold the right mouse button and move, wheel to zoom",
		View.FREE: "Free camera: hold the right mouse button to look, WASD and Q/E to fly"}[view]
	if view != View.ACTION and view != View.PLAYER:
		return
	if view == View.PLAYER and time > motion.died[subject] + 1.5:
		subject = _living(subject, 1)
	_camera.follow(_fighters[subject].global_position, _fighters[subject].rotation.y, delta, at_once)


func set_view(next: View) -> void:
	view = next
	hud.buttons[&"camera"].text = "Camera: %s" % VIEW_NAMES[view]
	if _camera == null:
		return
	match view:
		View.ACTION, View.PLAYER:
			_camera.make_current()
		View.ABOVE:
			_fly.set_overhead(true, _middle())
			_fly.make_current()
		View.FREE:
			_fly.set_overhead(false)
			_fly.set_view(_camera.global_transform)
			_fly.make_current()


func _middle() -> Vector3:
	var sum := Vector3.ZERO
	for place: Dictionary in replay.places:
		sum += place["centre"]
	return sum / maxi(replay.places.size(), 1)


# --- Controls ----------------------------------------------------------------------------------

func _on_pressed(what: StringName) -> void:
	match what:
		&"pause":
			paused = not paused
			hud.buttons[&"pause"].text = "Play" if paused else "Pause"
		&"speed":
			speed = (speed + 1) % SPEEDS.size()
			hud.buttons[&"speed"].text = "Speed %sx" % String.num(SPEEDS[speed])
		&"camera":
			set_view(((view + 1) % View.size()) as View)
		&"next", &"previous":
			if _running:
				subject = _living(subject, 1 if what == &"next" else -1)
				set_view(View.PLAYER)
		&"skip":
			if _running:
				_running = false
				round_seen.emit()
		&"timeout":
			timeout_wanted.emit()
		&"close":
			close()


## Hides the viewer. The map stays built, so coming back is quick.
func close() -> void:
	_running = false
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or key == null or not key.pressed or key.echo:
		return
	var what: StringName = {KEY_SPACE: &"pause", KEY_TAB: &"next", KEY_C: &"camera", KEY_ESCAPE: &"close"}.get(key.keycode, &"")
	if not what.is_empty():
		get_viewport().set_input_as_handled()
		_on_pressed(what)
