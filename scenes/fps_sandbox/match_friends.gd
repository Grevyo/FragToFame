class_name MatchFriends
extends Node
## Puts friends into a match ([MatchDirector]) through a [SharedMatch].
##
## On the computer that runs the match every friend is a [MatchPuppet] the bots and the rules
## treat as any other player: their shots, hits, throws, buys, plants and calls are checked here
## and go through the same match state as everyone's, and whatever happens is told to every
## friend. When a friend leaves, a bot plays on for them.
##
## On a friend's computer everybody else is a puppet. The match state only follows the host's,
## and re-emits what happened there so the director shows it exactly as it shows its own.

const STATE_INTERVAL: float = 1.0 / 30.0
const SNAPSHOT_INTERVAL: float = 1.0 / 20.0
const MIRROR_INTERVAL: float = 0.5
## The host waits this long for the friends' games to load, then bots play for the missing.
const WAIT_SECONDS: float = 90.0
## A shot reported from further than this from where the host sees the shooter is not theirs.
const SHOT_SLACK: float = 6.0

var director: MatchDirector
var link: SharedMatch
var puppets: Dictionary[String, MatchPuppet] = {}
var waiting: bool = false
var wait_left: float = WAIT_SECONDS

## Host: the friends [{"player_id", "name", "team"}] and the host player's own name.
var _friends: Array = []
var _own_name: String = ""
## Friend: everyone in the match, [[id, name, team, is human], ...] in the host's order.
var _people: Array = []
## Host: hold progress per friend, (plant, defuse) seconds.
var _progress: Dictionary[String, Vector2] = {}
var _send_left: float = 0.0
var _mirror_left: float = 0.0


func _init(owner_director: MatchDirector, options: Dictionary) -> void:
	name = "Friends"
	director = owner_director
	link = options["link"] as SharedMatch
	_friends = options.get("list", []) as Array
	_own_name = str(options.get("own_name", ""))
	_people = options.get("people", []) as Array


func is_host() -> bool:
	return director.opponents != MatchDirector.OPPONENTS_FOLLOWED


## Registers the people who play (bots are added after them) and gives them bodies.
func add_people() -> void:
	var state := director.state
	if is_host():
		state.add_player(director.local_player_id, "You", int(_own_team()), true)
		for friend: Dictionary in _friends:
			var id := str(friend["player_id"])
			state.add_player(id, str(friend["name"]), int(friend.get("team", MatchState.HOME)), true)
		for friend: Dictionary in _friends:
			var id := str(friend["player_id"])
			_add_puppet(id)
			director.record_puppet(puppets[id])
		return
	state.following = true
	director.level.utility.shows_only = true
	for row: Array in _people:
		var id := str(row[0])
		state.add_player(id, "You" if id == director.local_player_id else str(row[1]), int(row[2]), bool(row[3]))
	for id: String in state.players:
		if id != director.local_player_id:
			_add_puppet(id)


func _own_team() -> int:
	for entry: Dictionary in director.state.setup.away_lineup:
		if str(entry.get("player_id", "")) == director.local_player_id:
			return MatchState.AWAY
	return MatchState.HOME


## What a friend's game needs to show the match ([method SharedMatch.host] sends it). True
## abilities stay out of it.
static func welcome(setup: MatchSetup, rules: MatchRules, map: MapDocument) -> Dictionary:
	var shown := setup.to_dict()
	for key: String in ["home_lineup", "away_lineup", "home_style", "away_style"]:
		shown.erase(key)
	return {"setup": shown, "rules": rules.to_dict(), "map": map.to_dict()}


## Host: lets the friends' games in. They wait with the first round until everyone has loaded.
func open(port: int, code: String, bind_address: String = "*") -> Error:
	var data := welcome(director.state.setup, director.state.rules, director.document)
	var people: Array = []
	for id: String in director.state.players:
		var player := director.state.get_player(id)
		people.append([id, _own_name if id == director.local_player_id else player.display_name, player.team, player.is_human])
	data["people"] = people
	var allowed: Array[String] = []
	allowed.assign(puppets.keys())
	return link.host(port, allowed, code, data, bind_address)


func _add_puppet(id: String) -> void:
	var player := director.state.get_player(id)
	var colour := director.state.setup.team_colour(player.team, BotSquad.TEAM_COLORS[player.team])
	var puppet := MatchPuppet.new()
	puppet.setup(id, player.display_name, BotSquad.TEAM_KEYS[player.team], colour)
	director.level.add_child(puppet)
	puppets[id] = puppet
	if DevOptions.bot_character_models():
		puppet.wear_appearance(CharacterAvatar.bot_look(hash(id), colour))
	var spawn := director.spawn_for(id)
	puppet.respawn_at(spawn[0] as Vector3, float(spawn[1]))


## Everything in the match exists: listen to it and to the other computers.
func begin() -> void:
	link.ended.connect(_on_link_ended)
	director.match_finished.connect(func(_result: MatchResult) -> void: waiting = false)
	link.shot.connect(_on_shot)
	link.swung.connect(_on_swung)
	link.thrown.connect(_on_thrown)
	director.player.weapons.shot_fired.connect(func(origin: Vector3, end: Vector3, _result: Hitscan.Result) -> void:
		link.send_shot(director.local_player_id, _held(director.player), origin, end))
	director.player.weapons.melee_swung.connect(func(heavy: bool) -> void: link.send_swing(director.local_player_id, heavy))
	director.level.utility.launched.connect(_on_launched)
	if is_host():
		_begin_host()
	else:
		_begin_friend()
	waiting = true
	_show_waiting()


# --- Host --------------------------------------------------------------------------------------

func _begin_host() -> void:
	var state := director.state
	link.friend_ready.connect(func(_id: String) -> void: _show_waiting())
	link.friend_left.connect(_on_friend_left)
	link.friend_state.connect(_on_friend_state)
	link.friend_hit.connect(_on_friend_hit)
	link.friend_wants.connect(_on_friend_wants)
	link.friend_called.connect(func(id: String, index: int) -> void:
		if puppets.has(id):
			director.call_by(id, index))
	state.phase_changed.connect(func(_phase: MatchState.Phase) -> void: link.send_mirror(state.mirror()))
	state.round_started.connect(_on_round_started)
	state.round_ended.connect(_on_round_ended)
	state.sides_switched.connect(func() -> void: _tell(&"sides_switched", []))
	state.bomb_planted.connect(func(id: String) -> void: _tell(&"bomb_planted", [id]))
	state.bomb_dropped.connect(func(at: Vector3) -> void: _tell(&"bomb_dropped", [at]))
	state.bomb_picked_up.connect(func(id: String) -> void: _tell(&"bomb_picked_up", [id]))
	state.player_killed.connect(_on_player_killed)
	state.match_ended.connect(_on_match_ended)
	director.squad.call_made.connect(func(team_index: int, call: TeamCall) -> void:
		_tell(&"called", [team_index, call.caller, director.leader_of_team(team_index), call.label(), call.reason]))
	_watch(director.local_player_id, director.player.health)
	for bot: BotController in director.squad.bots.values():
		_watch_bot(bot)
	for id: String in puppets:
		_watch_puppet(puppets[id])


func _watch(id: String, health: Health) -> void:
	health.damaged.connect(func(info: DamageInfo) -> void:
		link.send_hurt(id, info, health.current, health.armour, health.has_helmet))


func _watch_bot(bot: BotController) -> void:
	_watch(bot.bot_id, bot.health)
	bot.weapons.shot_fired.connect(func(origin: Vector3, end: Vector3, _result: Hitscan.Result) -> void:
		link.send_shot(bot.bot_id, _held(bot), origin, end))
	bot.weapons.melee_swung.connect(func(heavy: bool) -> void: link.send_swing(bot.bot_id, heavy))


func _watch_puppet(puppet: MatchPuppet) -> void:
	_watch(puppet.player_id, puppet.health)
	puppet.blinded.connect(func(seconds: float) -> void: link.send_flash(puppet.player_id, seconds))
	puppet.health.died.connect(func(info: DamageInfo) -> void:
		_progress.erase(puppet.player_id)
		director.state.record_kill(puppet.player_id, info.source_id, info.weapon_id, info.is_headshot(), puppet.global_position))


func _tell(what: StringName, args: Array) -> void:
	link.send_happened(what, args, director.state.mirror())


## Starts the first round: everyone who is not here by now is played by a bot.
func _start_playing() -> void:
	waiting = false
	for id: String in puppets.keys():
		if not link.ready_players().has(id):
			_replace(id)
	for id: String in puppets:
		puppets[id].wear(link.looks.get(id, {}))
	link.looks[director.local_player_id] = _own_look()
	link.send_looks()
	director.hud.show_banner("", 0.0)
	director.state.start()


static func _own_look() -> Dictionary:
	var look := CharacterAvatar.player_look()
	return look.to_dict() if look != null else {}


func _on_round_started(round_number: int) -> void:
	_progress.clear()
	for id: String in puppets:
		var spawn := director.spawn_for(id)
		var me := director.state.get_player(id)
		puppets[id].respawn_at(spawn[0] as Vector3, float(spawn[1]))
		puppets[id].health.armour = me.armour
		puppets[id].health.has_helmet = me.helmet
	_tell(&"round_started", [round_number])


func _on_round_ended(winner: int, reason: StringName) -> void:
	for id: String in puppets:
		var health := puppets[id].health
		if not health.is_dead:
			director.state.set_player_armour(id, health.armour, health.has_helmet)
	_tell(&"round_ended", [winner, String(reason)])


func _on_player_killed(victim_id: String, killer_id: String) -> void:
	var entry: Dictionary = {}
	for i: int in range(director.state.events.size() - 1, -1, -1):
		if director.state.events[i].get("type") == "kill" and director.state.events[i].get("victim") == victim_id:
			entry = director.state.events[i]
			break
	_tell(&"player_killed", [victim_id, killer_id, entry])


func _on_match_ended(result: MatchResult) -> void:
	_tell(&"match_ended", [result.home_score, result.away_score])


func _on_friend_left(id: String) -> void:
	if waiting or not puppets.has(id):
		_show_waiting()
		return
	if director.state.phase == MatchState.Phase.MATCH_END:
		return
	director.sandbox_hud.push_feed("%s left · a bot plays on for them" % director.state.get_player(id).display_name)
	_replace(id)


func _replace(id: String) -> void:
	var puppet := puppets[id]
	puppets.erase(id)
	var bot := director.replace_with_bot(puppet)
	_watch_bot(bot)
	puppet.health.remove_from_group(Health.GROUP)
	puppet.queue_free()
	director.squad.share_enemies()


func _on_friend_state(id: String, round_number: int, state: Array) -> void:
	if puppets.has(id) and round_number == director.state.round_number:
		puppets[id].follow(state, STATE_INTERVAL)


## A friend saw their shot hit. The weapon, the distance and the damage are the host's to say.
func _on_friend_hit(id: String, victim_id: String, info: DamageInfo) -> void:
	var puppet: MatchPuppet = puppets.get(id)
	var victim := health_of(victim_id)
	if puppet == null or victim == null or puppet.health.is_dead:
		return
	if victim_id == id:
		if info.cause == DamageInfo.CAUSE_WORLD:
			victim.kill()  # Fell out of the world.
		return
	var definition := WeaponCatalog.get_definition(info.weapon_id)
	if definition == null or not victim.is_enemy_of(puppet.team) \
			or not director.state.get_player(id).loadout().has(info.weapon_id):
		return
	var distance := puppet.global_position.distance_to(victim.body().global_position)
	if definition.is_melee():
		var heaviest := 0
		for attack: Variant in definition.equipment.values():
			if attack is Dictionary:
				heaviest = maxi(heaviest, int((attack as Dictionary).get("backstab", 0)))
		if distance > SHOT_SLACK:
			return
		info.amount = clampi(info.amount, 0, heaviest)
	elif definition.is_firearm():
		if absf(info.distance - distance) > SHOT_SLACK:
			return
		info.amount = DamageModel.damage_for(definition, info.zone, info.distance)
	else:
		return
	info.source_id = id
	info.cause = DamageInfo.CAUSE_WEAPON
	info.armour_penetration = definition.armour_penetration
	victim.apply_damage(info)


func _on_friend_wants(id: String, item_id: StringName) -> void:
	var puppet: MatchPuppet = puppets.get(id)
	if puppet == null:
		return
	var state := director.state
	var problem := "you are not in your buy zone"
	if MapZones.is_in_buy_zone(director.level.gameplay, String(state.side_of(id)), puppet.global_position):
		problem = state.buy(id, item_id)
	if problem.is_empty():
		puppet.health.armour = state.get_player(id).armour
		puppet.health.has_helmet = state.get_player(id).helmet
		link.send_mirror(state.mirror())
	link.send_bought(id, item_id, problem)


## The bomb in the hands of a friend: the same rules and times as for the host's own player.
func _work_bomb(delta: float) -> void:
	var state := director.state
	if state.phase != MatchState.Phase.LIVE:
		_progress.clear()
		return
	for id: String in puppets:
		var puppet := puppets[id]
		if puppet.health.is_dead:
			continue
		var feet := puppet.global_position
		var attacks := state.side_of(id) == MatchRules.SIDE_ATTACK
		if attacks and state.is_bomb_dropped and feet.distance_to(state.bomb_position) <= MatchDirector.BOMB_PICKUP_RADIUS:
			state.pick_up_bomb(id)
		var plants := puppet.interact_held and puppet.grounded and state.bomb_carrier_id == id \
			and not state.is_bomb_planted and not MapZones.bombsite_at(director.level.gameplay, feet).is_empty()
		var defuses := puppet.interact_held and not attacks and state.is_bomb_planted \
			and feet.distance_to(state.bomb_position) <= MatchDirector.DEFUSE_RADIUS
		var held: Vector2 = _progress.get(id, Vector2.ZERO)
		held = Vector2(held.x + delta if plants else 0.0, held.y + delta if defuses else 0.0)
		_progress[id] = held
		if held.x >= state.rules.plant_time:
			_progress.erase(id)
			state.plant_bomb(id, feet)
		elif held.y >= state.defuse_duration(id):
			_progress.erase(id)
			state.defuse_bomb(id)
			return


func _states() -> Dictionary:
	var states: Dictionary = {}
	if not director.player.health.is_dead:
		states[director.local_player_id] = _own_state()
	for bot: BotController in director.squad.bots.values():
		if bot.is_alive():
			states[bot.bot_id] = _state(bot, CharacterAvatar.held_model(_held(bot)), bot.is_on_floor(), bot.interact_held)
	for id: String in puppets:
		var puppet := puppets[id]
		if not puppet.health.is_dead:
			var shown := puppet.shown()
			states[id] = SharedMatch.state_of(puppet, shown[0] as StringName, int(shown[1]), 0.0, puppet.grounded, false)
	return states


# --- Friend ------------------------------------------------------------------------------------

func _begin_friend() -> void:
	link.looks_known.connect(func(looks: Dictionary) -> void:
		for id: String in puppets:
			if looks.has(id):
				puppets[id].wear(looks[id] as Dictionary))
	link.snapshot.connect(_on_snapshot)
	link.mirrored.connect(func(data: Dictionary) -> void: director.state.follow(data))
	link.happened.connect(_on_happened)
	link.hurt.connect(_on_hurt)
	link.flashed.connect(func(seconds: float) -> void: director.player.apply_flash(seconds))
	link.bought.connect(func(item: StringName, problem: String) -> void: director.on_bought(item, problem))
	director.player.health.decided_elsewhere = func(info: DamageInfo) -> void: link.send_hit(director.local_player_id, info)
	for id: String in puppets:
		puppets[id].health.decided_elsewhere = func(info: DamageInfo) -> void: link.send_hit(id, info)
	link.say_ready()


func _on_snapshot(round_number: int, states: Dictionary) -> void:
	if round_number != director.state.round_number:
		return
	for id: String in puppets:
		var state: Variant = states.get(id)
		if state is Array and SharedMatch.is_state(state as Array):
			puppets[id].follow(state as Array, SNAPSHOT_INTERVAL)


## Something happened on the host's computer: the state says so here too, in the same words.
func _on_happened(what: StringName, args: Array, mirror: Dictionary) -> void:
	var state := director.state
	state.follow(mirror)
	match what:
		&"round_started":
			waiting = false
			for id: String in puppets:
				var spawn := director.spawn_for(id)
				puppets[id].respawn_at(spawn[0] as Vector3, float(spawn[1]))
				puppets[id].visible = true
			state.round_started.emit(int(args[0]))
		&"round_ended":
			state.round_ended.emit(int(args[0]), StringName(str(args[1])))
		&"sides_switched":
			state.sides_switched.emit()
		&"bomb_planted":
			director.plant_progress = 0.0
			state.bomb_planted.emit(str(args[0]))
		&"bomb_dropped":
			state.bomb_dropped.emit(args[0] as Vector3)
		&"bomb_picked_up":
			state.bomb_picked_up.emit(str(args[0]))
		&"player_killed":
			state.events.append(args[2] as Dictionary)
			if str(args[1]) == director.local_player_id:
				SoundPlayer.play_flat(self, &"kill_confirm", &"UI")
			state.player_killed.emit(str(args[0]), str(args[1]))
		&"called":
			director.show_call(int(args[0]), str(args[1]), str(args[2]), str(args[3]), str(args[4]))
		&"match_ended":
			var result := MatchResult.create(state.setup.fixture_id, int(args[0]), int(args[1]), MatchResult.SOURCE_FPS_RUNTIME)
			result.map_id = state.setup.map_id
			state.match_ended.emit(result)


func _on_hurt(victim_id: String, info: DamageInfo, health: int, armour: int, helmet: bool) -> void:
	var victim := health_of(victim_id)
	if victim != null:
		victim.take(info, health, armour, helmet)


# --- Both --------------------------------------------------------------------------------------

## The health of anyone in the match (null when unknown).
func health_of(id: String) -> Health:
	if id == director.local_player_id:
		return director.player.health
	if puppets.has(id):
		return puppets[id].health
	if director.squad != null and director.squad.bots.has(id):
		return director.squad.bots[id].health
	return null


static func _held(body: CombatantMovementBody) -> StringName:
	var held := body.weapons.current()
	return held.definition.id if held != null else &""


func _own_state() -> Array:
	var held := _held(director.player)
	var model := CosmeticProfile.current().model_for(held) if held != &"" else &""
	return _state(director.player, model, director.player.is_on_floor(), director.interact_held)


static func _state(body: CombatantMovementBody, model: StringName, grounded: bool, interacting: bool) -> Array:
	var action := CharacterAvatar.Action.REST
	var progress := 0.0
	var current := body.weapons.current()
	if current != null and current.is_reloading():
		action = CharacterAvatar.Action.RELOAD
		progress = current.reload_progress()
	elif current != null and body.weapons.draw_remaining > 0.0:
		action = CharacterAvatar.Action.DRAW
		progress = 1.0 - body.weapons.draw_remaining / maxf(0.001, current.definition.draw_time)
	return SharedMatch.state_of(body, model, action, progress, grounded, interacting)


func _on_shot(id: String, weapon_id: StringName, origin: Vector3, end: Vector3) -> void:
	var puppet: MatchPuppet = puppets.get(id)
	if puppet == null or puppet.health.is_dead:
		return
	puppet.fire(weapon_id, origin, end)
	if is_host():
		link.send_shot(id, weapon_id, origin, end, id)


func _on_swung(id: String, heavy: bool) -> void:
	var puppet: MatchPuppet = puppets.get(id)
	if puppet == null or puppet.health.is_dead:
		return
	puppet.weapons.melee_swung.emit(heavy)
	if is_host():
		link.send_swing(id, heavy, id)


## Someone here threw a grenade (or, on the host, a friend's was launched here): it flies on
## every computer.
func _on_launched(id: String, utility_id: StringName, origin: Vector3, velocity: Vector3) -> void:
	if is_host():
		link.send_throw(id, utility_id, origin, velocity, id if puppets.has(id) else "")
	elif id == director.local_player_id:
		link.send_throw(id, utility_id, origin, velocity)


func _on_thrown(id: String, utility_id: StringName, origin: Vector3, velocity: Vector3) -> void:
	var puppet: MatchPuppet = puppets.get(id)
	if puppet == null:
		return
	if is_host() and (puppet.health.is_dead or director.state.get_player(id).utility_count(utility_id) == 0
			or origin.distance_to(puppet.global_position) > SHOT_SLACK):
		return
	var own: Array[RID] = [puppet.get_rid()]
	for hitbox: Hitbox in puppet.hitboxes:
		own.append(hitbox.get_rid())
	director.level.utility.throw(utility_id, origin, velocity, id, puppet.team, own)
	puppet.weapons.utility_thrown.emit(utility_id)


func _physics_process(delta: float) -> void:
	if not is_host() or director.state.phase == MatchState.Phase.MATCH_END:
		return
	if waiting:
		wait_left -= delta
		if wait_left <= 0.0 or puppets.keys().all(func(id: String) -> bool: return link.ready_players().has(id)):
			_start_playing()
		return
	_work_bomb(delta)


func _process(delta: float) -> void:
	if waiting or link.role == SharedMatch.Role.NONE:
		return
	_send_left -= delta
	_mirror_left -= delta
	if _send_left <= 0.0:
		_send_left = SNAPSHOT_INTERVAL if is_host() else STATE_INTERVAL
		if is_host():
			link.send_snapshot(director.state.round_number, _states())
		elif not director.player.health.is_dead:
			link.send_state(director.state.round_number, _own_state())
	if is_host() and _mirror_left <= 0.0:
		_mirror_left = MIRROR_INTERVAL
		link.send_mirror(director.state.mirror())


func _show_waiting() -> void:
	if not waiting:
		return
	var text := "WAITING FOR THE HOST"
	if is_host():
		var missing: Array[String] = []
		for id: String in puppets:
			if not link.ready_players().has(id):
				missing.append(director.state.get_player(id).display_name)
		text = "WAITING FOR %s" % ", ".join(missing).to_upper()
	director.hud.show_banner(text, WAIT_SECONDS)


## The connection is gone. For a friend that ends the match; the host's goes on without them.
func _on_link_ended(reason: String) -> void:
	if is_host() or director.state.phase == MatchState.Phase.MATCH_END:
		return
	director.on_match_lost(reason)
