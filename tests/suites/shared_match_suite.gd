class_name SharedMatchSuite
extends TestSuite
## Milestone 15: a match friends play together. Two complete FPS runtimes in one process, each in
## its own 3D world, joined over loopback: joining, buying, moving, shooting, dying, grenades,
## planting, team calls, the final score and a friend leaving.

const FPS_SANDBOX_SCENE: PackedScene = preload("res://scenes/fps_sandbox/fps_sandbox.tscn")
const PORT: int = 24671
const HOST_ID: String = "ply_host"
const FRIEND_ID: String = "ply_friend"
const CODE: String = "word"

var _app: Node
var _views: Array[SubViewport] = []


func suite_name() -> String:
	return "Shared match (Milestone 15)"


func run() -> void:
	_app = tree.root.get_node("App")
	await _test_refusal()
	await _test_match(MatchState.HOME)
	await _test_opponents_and_leaving()


func _setup(friend_team: int) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.fixture_id = "shared_test"
	setup.competition = "Friendly"
	setup.home_team_id = "team_a"
	setup.home_team_name = "Alphas"
	setup.away_team_id = "team_b"
	setup.away_team_name = "Betas"
	setup.home_lineup = [{"player_id": HOST_ID, "name": "Hosty", "is_human": true, "abilities": {}}]
	var friend := {"player_id": FRIEND_ID, "name": "Pal", "is_human": true, "abilities": {}}
	(setup.home_lineup if friend_team == MatchState.HOME else setup.away_lineup).append(friend)
	setup.max_rounds = 2
	return setup


func _rules() -> MatchRules:
	var rules := MatchRules.practice(2)
	rules.team_size = 2
	rules.freeze_time = 1.0
	rules.round_time = 60.0
	rules.round_end_delay = 0.6
	rules.plant_time = 0.4
	rules.bomb_timer = 1.5
	return rules


func _spawn() -> Node:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(320, 180)
	tree.root.add_child(view)
	_views.append(view)
	var sandbox := FPS_SANDBOX_SCENE.instantiate()
	view.add_child(sandbox)
	(sandbox.get_node("Player") as FirstPersonController).input_enabled = false
	return sandbox


func _host(friend_team: int) -> Node:
	var map := MapTemplates.sandbox_arena()
	var setup := _setup(friend_team)
	setup.map_id = map.map_id
	_app.set("pending_match_setup", setup)
	_app.set("pending_match_rules", _rules())
	_app.set("pending_match_map", map)
	_app.set("pending_match_options", {"opponents": "bots", "skill": "easy", "shared": {"own_name": "Hosty", "port": PORT,
		"code": CODE, "bind": "127.0.0.1", "friends": [{"player_id": FRIEND_ID, "name": "Pal", "team": friend_team}]}})
	return _spawn()


func _join() -> Node:
	_app.set("pending_shared", {"address": "127.0.0.1", "port": PORT, "code": CODE, "player_id": FRIEND_ID})
	return _spawn()


func _clear() -> void:
	for view: SubViewport in _views:
		view.queue_free()
	_views.clear()
	await wait_frames(3)


func _director(sandbox: Node) -> MatchDirector:
	return sandbox.get("match_director") as MatchDirector


## Bots stand still so that only what the test does happens.
func _calm(director: MatchDirector) -> void:
	for bot: BotController in director.squad.bots.values():
		bot.process_mode = Node.PROCESS_MODE_DISABLED


func _test_refusal() -> void:
	section("Shared match: who is let in")
	var link := SharedMatch.new()
	tree.root.add_child(link)
	var friends: Array[String] = [FRIEND_ID]
	check(link.host(PORT, friends, CODE, {}, "127.0.0.1") == OK, "the match opens")
	for attempt: Array in [["wrong", FRIEND_ID], [CODE, "ply_stranger"]]:
		var stranger := SharedMatch.new()
		tree.root.add_child(stranger)
		var reasons: Array[String] = []
		stranger.ended.connect(func(reason: String) -> void: reasons.append(reason))
		stranger.join("127.0.0.1", PORT, attempt[0] as String, attempt[1] as String)
		await wait_until(func() -> bool: return not reasons.is_empty(), 5.0)
		check(not reasons.is_empty() and reasons[0].contains("not yours"), "refused: %s" % [attempt])
		stranger.queue_free()
	link.queue_free()
	await wait_frames(2)
	check(not SharedMatch.is_state([Vector3.ZERO]) and not SharedMatch.is_state([Vector3(NAN, 0, 0), 0.0, 0.0, 0.0, "", "", 0, 0.0, 0]),
		"a state of the wrong shape or with odd numbers is dropped")
	var info := DamageInfo.new()
	info.amount = 27
	info.weapon_id = WeaponCatalog.AK47
	info.zone = DamageModel.ZONE_HEAD
	var copy := DamageInfo.from_array(info.to_array())
	check(copy != null and copy.amount == 27 and copy.weapon_id == WeaponCatalog.AK47 and copy.is_headshot()
		and DamageInfo.from_array([1, 2]) == null, "damage survives the trip; anything else does not")


func _test_match(friend_team: int) -> void:
	section("Shared match: starting together")
	var host_scene := _host(friend_team)
	await wait_physics_frames(3)
	var host := _director(host_scene)
	check(host != null and host.friends != null and host.state.phase == MatchState.Phase.WAITING, "the host waits for the friend")
	check(host.hud.banner_text().contains("PAL"), "and says who is missing")
	check(host.squad.bots.size() == 2, "two people on one side: bots fill only the other")
	var friend_scene := _join()
	var began := await wait_until(func() -> bool:
		var there := _director(friend_scene)
		return there != null and there.state.round_number == 1 and host.state.round_number == 1, 15.0)
	check(began, "round 1 begins in both games")
	if not began:
		await _clear()
		return
	_calm(host)
	var friend := _director(friend_scene)
	host.player.input_enabled = false
	friend.player.input_enabled = false
	check(friend.state.following and friend.state.players.size() == 4, "the friend's game follows and knows everyone")
	check(friend.state.get_player(HOST_ID).display_name == "Hosty" and friend.state.get_player(FRIEND_ID).display_name == "You",
		"names read right on both sides")
	check(friend.document.pieces_of_type("bombsite").size() == host.document.pieces_of_type("bombsite").size()
		and not friend.state.setup.to_dict()["home_lineup"], "the map came along; abilities did not")
	for director: MatchDirector in [host, friend]:
		var place := director.spawn_for(director.local_player_id)[0] as Vector3
		check(director.player.global_position.distance_to(place) < 0.3, "everyone starts on their own spot (%s, %s)" % [director.player.global_position, place])
	check(absf(host.player.global_position.x - friend.player.global_position.x) + absf(host.player.global_position.z - friend.player.global_position.z) > 0.5,
		"teammates start on different spots")

	section("Shared match: money and movement")
	check(friend.try_buy(ShopCatalog.ARMOUR_VEST) == "", "the friend asks to buy")
	await wait_until(func() -> bool: return friend.player.health.armour == 100, 3.0)
	check(friend.player.health.armour == 100 and host.state.get_player(FRIEND_ID).money == 250
		and host.friends.puppets[FRIEND_ID].health.armour == 100 and friend.human().money == 250, "bought once, on the host's account of it")
	friend.try_buy(WeaponCatalog.AK47)
	await wait_until(func() -> bool: return friend.last_buy_message.contains("not enough"), 3.0)
	check(friend.last_buy_message.contains("not enough") and not friend.player.weapons.has_weapon(WeaponCatalog.AK47), "and refused when too dear")
	await wait_until(func() -> bool: return host.state.phase == MatchState.Phase.LIVE and friend.state.phase == MatchState.Phase.LIVE, 4.0)
	await wait_physics_frames(2)
	check(friend.state.phase == MatchState.Phase.LIVE and not friend.player.frozen, "the round goes live for both")
	var puppet := host.friends.puppets[FRIEND_ID]
	friend.player.global_position += Vector3(1.0, 0, 0)
	friend.player.rotation.y = 0.7
	var moved := await wait_until(func() -> bool:
		return puppet.global_position.distance_to(friend.player.global_position) < 0.1 and absf(puppet.rotation.y - 0.7) < 0.05, 3.0)
	check(moved, "the host sees the friend move and turn")
	var seen := friend.friends.puppets[HOST_ID]
	host.player.global_position += Vector3(0, 0, 0.8)
	check(await wait_until(func() -> bool: return seen.global_position.distance_to(host.player.global_position) < 0.1, 3.0),
		"the friend sees the host move")

	section("Shared match: shooting")
	var bot: BotController = host.squad.bots.values()[0]
	var bot_puppet := friend.friends.puppets[bot.bot_id]
	var at := friend.player.global_position + Vector3(0, 0, -4.0)
	bot.global_position = at
	check(await wait_until(func() -> bool: return bot_puppet.global_position.distance_to(at) < 0.1, 3.0), "the friend sees the bot")
	await wait_until(func() -> bool: return friend.player.weapons.draw_remaining <= 0.0, 3.0)
	friend.player.face_point(bot_puppet.health.aim_point(false))
	await wait_physics_frames(3)
	friend.player.weapons.trigger = true
	await wait_physics_frames(2)
	friend.player.weapons.trigger = false
	var hurt := await wait_until(func() -> bool: return bot.health.current < 100 and bot_puppet.health.current == bot.health.current, 3.0)
	check(hurt, "a hit seen by the friend hurts the bot on the host and is shown back")
	check(host.state.events.any(func(event: Dictionary) -> bool:
		return event["type"] == "shot" and event.get("player") == FRIEND_ID) and host.state.events.any(func(event: Dictionary) -> bool:
		return event["type"] == "damage" and event.get("player") == FRIEND_ID), "the shot and the damage are in the record")
	var kill := DamageInfo.new()
	kill.weapon_id = WeaponCatalog.AK47
	kill.zone = DamageModel.ZONE_HEAD
	kill.distance = bot.global_position.distance_to(puppet.global_position)
	kill.amount = 500
	var before := bot.health.current
	bot_puppet.health.apply_damage(kill)
	await wait_frames(10)
	check(bot.health.current == before, "a hit with a gun the friend does not have is ignored")
	host.player.health.apply_damage(_hit(bot.bot_id, 30))
	check(await wait_until(func() -> bool: return seen.health.current == host.player.health.current, 3.0), "the friend sees the host hurt")
	puppet.health.apply_damage(_hit(bot.bot_id, 20))
	check(await wait_until(func() -> bool: return friend.player.health.current == puppet.health.current and puppet.health.current < 100, 3.0),
		"a bot's hit reaches the friend")

	section("Shared match: grenades")
	host.state.get_player(FRIEND_ID).utility.append(EquipmentCatalog.SMOKE)
	friend.player.weapons.give_utility(EquipmentCatalog.SMOKE)
	friend.player.weapons.select_slot(EquipmentCatalog.UTILITY_SLOT)
	friend.player.weapons.throw_current(5.0)
	check(await wait_until(func() -> bool: return host.level.utility.smokes.size() == 1 and friend.level.utility.smokes.size() == 1, 8.0),
		"a smoke thrown by the friend goes off in both games")
	check(host.state.get_player(FRIEND_ID).utility.is_empty(), "and is no longer carried")
	puppet.apply_flash(1.5)
	check(await wait_until(func() -> bool: return friend.player.blind_left > 0.5, 3.0), "a flash that catches the friend blinds them")

	section("Shared match: the bomb and the score")
	host.state.bomb_carrier_id = FRIEND_ID
	friend.player.global_position = Vector3(-18, 0.05, -18)
	await wait_until(func() -> bool: return puppet.global_position.distance_to(friend.player.global_position) < 0.1, 3.0)
	await wait_until(func() -> bool: return friend.state.bomb_carrier_id == FRIEND_ID, 3.0)
	friend.interact_held = true
	var planted := await wait_until(func() -> bool: return host.state.is_bomb_planted and friend.state.is_bomb_planted, 4.0)
	check(planted, "the friend plants")
	friend.interact_held = false
	check(friend.bomb != null and friend.bomb.planted and host.bomb != null, "and both see the bomb")
	check(await wait_until(func() -> bool: return friend.state.teams[MatchState.HOME].score == 1, 5.0)
		and friend.state.last_round_reason == MatchRules.REASON_DETONATED, "the round is won in both games")
	check(await wait_until(func() -> bool: return friend.state.round_number == 2, 5.0) and friend.player.health.current == 100
		and not friend.player.health.is_dead, "round 2 starts fresh for the friend")
	_calm(host)
	await wait_until(func() -> bool: return friend.state.phase == MatchState.Phase.LIVE, 4.0)
	puppet.health.kill()
	check(await wait_until(func() -> bool: return friend.player.health.is_dead, 3.0) and not friend.state.get_player(FRIEND_ID).alive,
		"the friend dies when the host says so")
	host.player.health.kill()
	check(await wait_until(func() -> bool: return friend.state.teams[MatchState.AWAY].score == 1, 4.0), "with both dead the round is lost")
	host.state.teams[MatchState.HOME].score = 2
	await wait_until(func() -> bool: return host.state.phase == MatchState.Phase.LIVE, 5.0)
	_calm(host)
	for enemy: BotController in host.squad.bots.values():
		enemy.health.kill()
	check(await wait_until(func() -> bool: return friend.state.phase == MatchState.Phase.MATCH_END, 6.0)
		and friend.hud.end_panel.visible, "the match ends in both games")
	check(host.state.match_winner() == MatchState.HOME, "with the same winner")
	await _clear()


func _hit(source: String, amount: int) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = amount
	info.zone = DamageModel.ZONE_LEGS
	info.weapon_id = WeaponCatalog.G17
	info.source_id = source
	return info


func _test_opponents_and_leaving() -> void:
	section("Shared match: friends against each other, and leaving")
	var host_scene := _host(MatchState.AWAY)
	await wait_physics_frames(3)
	var host := _director(host_scene)
	check(host.squad.bots.size() == 2, "one bot beside each person")
	var friend_scene := _join()
	var began := await wait_until(func() -> bool:
		return _director(friend_scene) != null and _director(friend_scene).state.phase == MatchState.Phase.LIVE, 15.0)
	check(began, "the match starts")
	if not began:
		await _clear()
		return
	_calm(host)
	var friend := _director(friend_scene)
	host.player.input_enabled = false
	friend.player.input_enabled = false
	check(friend.local_team() == MatchState.AWAY and friend.human_side() == MatchRules.SIDE_DEFENCE
		and friend.player.health.team == &"away", "the friend plays for the other side")
	check(friend.can_call() and friend.make_call(friend.call_options().size() - 1), "the friend calls for their own team")
	check(await wait_until(func() -> bool: return host.squad.calls.any(func(entry: Dictionary) -> bool:
		return int(entry["team"]) == MatchState.AWAY and (entry["call"] as TeamCall).caller == FRIEND_ID), 3.0), "and their bots hear it")
	var puppet := host.friends.puppets[FRIEND_ID]
	host.player.health.current = 100
	puppet.health.apply_damage(_hit(HOST_ID, 15))
	check(await wait_until(func() -> bool: return friend.player.health.current == 85, 3.0), "the host can hurt the friend")
	friend_scene.queue_free()
	check(await wait_until(func() -> bool: return host.squad.bots.has(FRIEND_ID), 8.0), "a bot plays on for a friend who leaves")
	check(host.friends.puppets.is_empty() and not host.state.get_player(FRIEND_ID).is_human
		and host.squad.bots[FRIEND_ID].health.current == 85, "from where they were, as hurt as they were")
	host.player.health.kill()
	for id: String in host.state.teams[MatchState.HOME].player_ids:
		if host.squad.bots.has(id):
			host.squad.bots[id].health.kill()
	check(await wait_until(func() -> bool: return host.state.round_number == 2 and host.state.phase == MatchState.Phase.LIVE, 6.0),
		"the match goes on")
	await wait_physics_frames(30)
	check(host.squad.tactics[MatchState.AWAY] == null or host.squad.tactics[MatchState.AWAY].players.has(FRIEND_ID),
		"and the team's leader counts the newcomer in")
	await _clear()
