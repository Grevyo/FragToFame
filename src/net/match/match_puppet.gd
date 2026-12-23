class_name MatchPuppet
extends CombatantMovementBody
## The body of a combatant another computer moves, in a match played together ([SharedMatch]).
##
## It stands where the last states say, can be shot (hitboxes and a [Health]), holds the weapon
## its player holds and makes the sounds they make, so the bots, the hit detection and the sound
## system treat it as any other combatant. It never fires by itself.

## Further than this in one state is a respawn or a correction, not a step.
const JUMP_DISTANCE: float = 3.0

## The host found this body blinded by a flash for so many seconds.
signal blinded(seconds: float)

var player_id: String = ""
var display_name: String = ""
var team: StringName = &""
var body_color: Color = Color.GRAY
var health: Health
var avatar: CharacterAvatar = null
## What the last state said: on the floor, and holding the interact key.
var grounded: bool = true
var interact_held: bool = false

var _look_root: Node3D
var _model: StringName = &""
var _action: int = 0
var _target: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
## Seconds left to reach the target: states are walked through at the pace they arrive.
var _travel_left: float = 0.0
var _heard_from: bool = false


func setup(id: String, name_text: String, team_key: StringName, color: Color) -> void:
	player_id = id
	display_name = name_text
	team = team_key
	body_color = color
	name = "Puppet_%s" % id


func _ready() -> void:
	collision_layer = Hitscan.LAYER_CHARACTERS
	collision_mask = Hitscan.LAYER_WORLD | Hitscan.LAYER_CHARACTERS
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = STAND_HEIGHT
	collision = CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = STAND_HEIGHT / 2.0
	add_child(collision)
	_initialize_movement()
	health = Health.new()
	health.name = "Health"
	health.owner_id = player_id
	health.team = team
	add_child(health)
	health.died.connect(_on_died)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = STAND_EYE
	add_child(head)
	weapons = WeaponController.new()
	weapons.name = "Weapons"
	weapons.shooter_id = player_id
	weapons.team = team
	weapons.set_loadout([WeaponCatalog.DEFAULT_SECONDARY])
	add_child(weapons)
	weapons.eye = head
	weapons.set_physics_process(false)  # Its shots are fired on its player's computer.
	hitboxes = HumanoidRig.build(self, health, true, Color("c9b48a"), body_color).hitboxes
	CombatantSounds.attach(self, health, false)
	# Under a plain node: the avatar then animates from how it moves, not from this body's input.
	_look_root = Node3D.new()
	_look_root.name = "Look"
	add_child(_look_root)


## Shows the player's character look, sanitised against this game's catalog (an empty or
## unwearable one keeps the plain figure).
func wear(look: Dictionary) -> void:
	var appearance := CharacterAppearance.from_dict(look) if not look.is_empty() else null
	if appearance != null:
		CharacterWardrobe.sanitize(CharacterCatalog.shared(), appearance)
	wear_appearance(appearance)


func wear_appearance(appearance: CharacterAppearance) -> void:
	if appearance == null or appearance.body.is_empty():
		return
	if avatar == null:
		avatar = CharacterAvatar.new()
		_look_root.add_child(avatar)
	avatar.apply(appearance)
	for hitbox: Hitbox in hitboxes:
		for part: Node in hitbox.get_children():
			if part is MeshInstance3D:
				(part as MeshInstance3D).visible = false


## Follows a state from its player's computer ([constant SharedMatch.STATE_TYPES]), sent every
## [param interval] seconds.
func follow(state: Array, interval: float) -> void:
	if health.is_dead:
		return
	_target = state[0] as Vector3
	_target_yaw = float(state[1])
	_travel_left = interval
	crouch_amount = clampf(float(state[2]), 0.0, 1.0)
	_apply_crouch_shape()
	head.rotation.x = clampf(float(state[3]), -PI / 2.0, PI / 2.0)
	_hold(StringName(str(state[4])), StringName(str(state[5])), int(state[6]), clampf(float(state[7]), 0.0, 1.0))
	var was_grounded := grounded
	grounded = (int(state[8]) & SharedMatch.GROUNDED) != 0
	interact_held = (int(state[8]) & SharedMatch.INTERACTING) != 0
	if grounded and not was_grounded:
		landed.emit(maxf(-velocity.y, 0.0))
	if not _heard_from or global_position.distance_to(_target) > JUMP_DISTANCE:
		_heard_from = true
		_travel_left = 0.0
		velocity = Vector3.ZERO
		global_position = _target
		rotation.y = _target_yaw


func _hold(weapon_id: StringName, model: StringName, action: int, progress: float) -> void:
	var held := weapons.current()
	if WeaponCatalog.get_definition(weapon_id) != null and (held == null or held.definition.id != weapon_id):
		weapons.set_loadout([weapon_id])
	held = weapons.current()
	if action != _action and held != null:
		if action == CharacterAvatar.Action.RELOAD:
			weapons.reload_started.emit(held)
		elif _action == CharacterAvatar.Action.RELOAD and action == CharacterAvatar.Action.REST:
			weapons.reload_finished.emit(held)
	_action = action
	_model = model
	if avatar != null:
		avatar.crouch = crouch_amount
		avatar.aim_pitch = head.rotation.x
		avatar.set_weapon(CharacterAvatar.held_model(model))
		avatar.set_action(clampi(action, 0, CharacterAvatar.Action.INSPECT), progress)


## What it is seen doing, to pass on: [model, action].
func shown() -> Array:
	return [_model, _action]


func _physics_process(delta: float) -> void:
	blind_left = maxf(blind_left - delta, 0.0)
	if health.is_dead or not _heard_from:
		return
	var before := global_position
	var share := clampf(delta / _travel_left, 0.0, 1.0) if _travel_left > delta else 1.0
	_travel_left = maxf(_travel_left - delta, 0.0)
	global_position = before.lerp(_target, share)
	rotation.y = lerp_angle(rotation.y, _target_yaw, share)
	velocity = velocity.lerp((global_position - before) / delta, 0.4)
	if grounded:
		_count_stride(delta)


## Its player fired: heard by everyone (and by the bots) from where it stands.
func fire(weapon_id: StringName, origin: Vector3, end: Vector3) -> void:
	if WeaponCatalog.get_definition(weapon_id) == null:
		return
	var held := weapons.current()
	if held == null or held.definition.id != weapon_id:
		weapons.set_loadout([weapon_id])  # The shot overtook the state that shows the switch.
	var result := Hitscan.Result.new()
	result.position = end
	weapons.shot_attempted.emit(weapon_id)
	weapons.shot_fired.emit(origin, end, result)


func apply_flash(seconds: float) -> void:
	super.apply_flash(seconds)
	blinded.emit(seconds)


## A new round: alive at its spawn until its player's first state of the round arrives.
func respawn_at(feet_position: Vector3, yaw: float) -> void:
	_reset_movement()
	_heard_from = false
	grounded = true
	interact_held = false
	global_position = feet_position + Vector3(0, 0.05, 0)
	rotation = Vector3(0, yaw, 0)
	head.rotation = Vector3.ZERO
	collision_layer = Hitscan.LAYER_CHARACTERS
	for hitbox: Hitbox in hitboxes:
		hitbox.set_enabled(true)
	health.revive()
	if avatar != null:
		avatar.revive()


func _on_died(_info: DamageInfo) -> void:
	interact_held = false
	velocity = Vector3.ZERO
	collision_layer = 0
	for hitbox: Hitbox in hitboxes:
		hitbox.set_enabled(false)
	if avatar != null:
		avatar.die()
