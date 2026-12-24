class_name MatchStatistics
extends RefCounted
## Reduces recorded round events into counters. The reducer has no scene or database dependencies.

const EVENT_VERSION: int = 1
const RATING_VERSION: int = 2
## What an average player does in a round (kills, damage, KAST, survival), measured over simulated
## maps between even teams. They make 1.00 the average rating, which the career treats as neutral.
const AVERAGE_KILLS: float = 0.635
const AVERAGE_DAMAGE: float = 70.5
const AVERAGE_KAST: float = 0.72
const AVERAGE_SURVIVAL: float = 0.365
const ASSIST_DAMAGE: int = 40
const TRADE_SECONDS: float = 5.0
const COUNTERS: Array[String] = [
	"rounds", "kills", "deaths", "assists", "kast_rounds", "damage", "shots", "hits",
	"headshot_kills", "first_shots", "first_hits", "opening_kills", "opening_deaths",
	"trade_kills", "traded_deaths", "clutch_attempts", "clutch_wins", "plants", "defuses",
	"utility_thrown", "utility_damage", "enemies_flashed", "flash_assists",
]

## Kinds of round a player's part is counted in separately (a round can be several): [rounds, won, kills, deaths, damage].
const ATTACK: String = "attack"
const DEFENCE: String = "defence"
const PISTOL: String = "pistol"
const SAVE: String = "save"
const POST_PLANT: String = "post_plant"
const RETAKE: String = "retake"
const SITUATIONS: Array[String] = [ATTACK, DEFENCE, PISTOL, SAVE, POST_PLANT, RETAKE]
const SITUATION_COUNTERS: Array[String] = ["rounds", "won", "kills", "deaths", "damage"]
## A team saves when it lost the round before and spends less than this per player.
const SAVE_SPENDING: int = 1500

var _totals: Dictionary[String, Dictionary] = {}
var _teams: Dictionary[String, int] = {}
var _alive: Dictionary[String, bool] = {}
var _contributed: Dictionary[String, bool] = {}
var _damage_to: Dictionary[String, Dictionary] = {}
var _round_shots: Dictionary[String, int] = {}
var _kills: Array[Dictionary] = []
## Victim -> {"by": thrower, "until": match time the blindness ends} for this round's flashes.
var _flashed: Dictionary[String, Dictionary] = {}
var _clutch_players: Dictionary[int, String] = {}
var _clutch_sizes: Dictionary[int, int] = {}
var _round: int
var _live: bool
var _opening_recorded: bool
var _score: Array[int] = [0, 0]
## Rounds in a half (0 = not known), who attacks this round ("" in simulated maps: nobody asks for their situations), what each team spent, who won the round before.
var _half: int
var _attack: String = ""
var _spent: Array[int] = [0, 0]
var _last_winner: int = -1
## Counters of every player when the round began and when the bomb was planted (empty = it was not).
var _at_start: Dictionary[String, Dictionary] = {}
var _at_plant: Dictionary[String, Dictionary] = {}


static func calculate(result: MatchResult) -> Dictionary[String, Dictionary]:
	var reducer := MatchStatistics.new()
	return reducer._reduce(result)


static func empty_counts() -> Dictionary:
	var counts: Dictionary = {}
	for key: String in COUNTERS:
		counts[key] = 0
	return counts


static func ratio(numerator: float, denominator: float) -> float:
	return numerator / denominator if denominator > 0.0 else 0.0


## F2F rating v2: 1.00 is an average player. Weights use rates per round so short and long matches are comparable.
static func rating(counts: Dictionary) -> float:
	var rounds := int(counts["rounds"])
	if rounds <= 0:
		return 0.0
	var kills := ratio(int(counts["kills"]), rounds)
	var damage := ratio(int(counts["damage"]), rounds)
	var kast := ratio(int(counts["kast_rounds"]), rounds)
	var survival := 1.0 - ratio(int(counts["deaths"]), rounds)
	return snappedf(clampf(0.44 * kills / AVERAGE_KILLS + 0.27 * damage / AVERAGE_DAMAGE
		+ 0.19 * kast / AVERAGE_KAST + 0.10 * survival / AVERAGE_SURVIVAL, 0.0, 3.0), 0.001)


func _reduce(result: MatchResult) -> Dictionary[String, Dictionary]:
	if result == null or result.events.size() < 2:
		return {}
	var start := result.events.front() as Dictionary
	var finish := result.events.back() as Dictionary
	if start.get("type") != "match_started" or start.get("fixture_id") != result.fixture_id \
			or finish.get("type") != "match_ended" or not start.get("lineup") is Dictionary:
		return {}
	for player: Variant in start["lineup"]:
		var team := int(start["lineup"][player])
		if team not in [0, 1] or str(player).is_empty():
			return {}
		_teams[str(player)] = team
		var counts := empty_counts()
		counts["weapons"] = {}
		counts["clutches"] = {}
		counts["situations"] = {}
		_totals[str(player)] = counts
	if _teams.is_empty():
		return {}
	_half = int((start.get("rules", {}) as Dictionary).get("max_rounds", 0))

	for event: Dictionary in result.events:
		var type := str(event.get("type", ""))
		var round_number := int(event.get("round", -1))
		match type:
			"round_started":
				if _live or round_number != _round + 1:
					return {}
				_attack = str(event.get("attack", ""))
				_start_round(round_number)
			"round_ended":
				var winner := int(event.get("winner_team", -1))
				if not _live or round_number != _round or winner not in [0, 1]:
					return {}
				_end_round(winner)
				_count_situations(winner, str(event.get("winner", "")))
			_:
				if _live and round_number == _round:
					_apply_event(type, event)

	if _live or _round != result.rounds_played or _score != [result.home_score, result.away_score]:
		return {}
	return _totals


func _start_round(number: int) -> void:
	_round = number
	_live = true
	_opening_recorded = false
	_contributed.clear()
	_damage_to.clear()
	_round_shots.clear()
	_kills.clear()
	_flashed.clear()
	_clutch_players.clear()
	_clutch_sizes.clear()
	_spent = [0, 0]
	_at_start = _tally()
	_at_plant = {}
	for player: String in _teams:
		_alive[player] = true


func _end_round(winner: int) -> void:
	_live = false
	_score[winner] += 1
	for player: String in _teams:
		_add(player, "rounds")
		if _alive[player] or _contributed.has(player):
			_add(player, "kast_rounds")
	var clutch: String = _clutch_players.get(winner, "")
	if not clutch.is_empty() and _alive[clutch]:
		_add(clutch, "clutch_wins")
		_clutch(_counts(clutch), _clutch_sizes[winner])["wins"] += 1


func _apply_event(type: String, event: Dictionary) -> void:
	var actor := str(event.get("player", ""))
	match type:
		"shot":
			if _alive.get(actor, false):
				_add(actor, "shots")
				_weapon(actor, str(event.get("weapon", "")))["shots"] += 1
				_round_shots[actor] = _round_shots.get(actor, 0) + 1
				if _round_shots[actor] == 1:
					_add(actor, "first_shots")
		"damage":
			_record_damage(actor, event)
		"utility_thrown":
			if _alive.get(actor, false):
				_add(actor, "utility_thrown")
		"flashed":
			_record_flash(actor, event)
		"kill":
			_record_kill(event)
		"purchase":
			if _teams.has(actor):
				_spent[_teams[actor]] += int(event.get("cost", 0))
		"bomb_planted", "bomb_defused":
			if type == "bomb_planted":
				_at_plant = _tally()
			if _teams.has(actor):
				_add(actor, "plants" if type == "bomb_planted" else "defuses")


func _tally() -> Dictionary[String, Dictionary]:
	var now: Dictionary[String, Dictionary] = {}
	if _attack.is_empty():
		return now
	for player: String in _teams:
		var counts := _counts(player)
		now[player] = {"kills": counts["kills"], "deaths": counts["deaths"], "damage": counts["damage"]}
	return now


## Which kinds of round this was for each player. After a plant only what happened since counts.
func _count_situations(winner: int, winner_id: String) -> void:
	var lost_before := -1 if _last_winner < 0 else 1 - _last_winner
	_last_winner = winner
	if _attack.is_empty() or winner_id.is_empty():
		return
	var attackers := winner if winner_id == _attack else 1 - winner
	var pistol := _round == 1 or (_half > 0 and _round == _half + 1)
	for player: String in _teams:
		var team := _teams[player]
		var won := team == winner
		_situation(player, ATTACK if team == attackers else DEFENCE, won, _at_start)
		if pistol:
			_situation(player, PISTOL, won, _at_start)
		elif team == lost_before and _spent[team] < SAVE_SPENDING * _teams.values().count(team):
			_situation(player, SAVE, won, _at_start)
		if not _at_plant.is_empty():
			_situation(player, POST_PLANT if team == attackers else RETAKE, won, _at_plant)


func _situation(player: String, kind: String, won: bool, since: Dictionary[String, Dictionary]) -> void:
	var counts := _counts(player)
	var kinds: Dictionary = counts["situations"]
	if not kinds.has(kind):
		kinds[kind] = {"rounds": 0, "won": 0, "kills": 0, "deaths": 0, "damage": 0}
	var line: Dictionary = kinds[kind]
	line["rounds"] += 1
	line["won"] += 1 if won else 0
	for counter: String in ["kills", "deaths", "damage"]:
		line[counter] += int(counts[counter]) - int(since[player][counter])


func _record_damage(actor: String, event: Dictionary) -> void:
	var victim := str(event.get("victim", ""))
	var hp := int(event.get("hp", 0))
	var utility := bool(event.get("utility", false))
	# A grenade keeps hurting after its thrower dies (fire burning on); a bullet needs a live shooter.
	if not _alive.get(victim, false) or not _teams.has(actor) or not (_alive.get(actor, false) or utility) \
			or _teams[actor] == _teams[victim] or hp <= 0:
		return
	_add(actor, "damage", hp)
	if utility:
		_add(actor, "utility_damage", hp)
	elif _round_shots.get(actor, 0) > 0:
		_add(actor, "hits")
		_weapon(actor, str(event.get("weapon", "")))["hits"] += 1
		if _round_shots[actor] == 1:
			_add(actor, "first_hits")
	if not _damage_to.has(victim):
		_damage_to[victim] = {}
	var contributors := _damage_to[victim]
	contributors[actor] = int(contributors.get(actor, 0)) + hp


func _record_kill(event: Dictionary) -> void:
	var victim := str(event.get("victim", ""))
	var killer := str(event.get("killer", ""))
	if not _alive.get(victim, false):
		return
	_alive[victim] = false
	_add(victim, "deaths")
	if _teams.has(killer) and _teams[killer] != _teams[victim]:
		_add(killer, "kills")
		_contributed[killer] = true
		_weapon(killer, str(event.get("weapon", "")))["kills"] += 1
		if bool(event.get("headshot", false)):
			_add(killer, "headshot_kills")
		if not _opening_recorded:
			_opening_recorded = true
			_add(killer, "opening_kills")
			_add(victim, "opening_deaths")
		_credit_assist(killer, victim)
		_credit_flash_assist(killer, victim, float(event.get("t", 0.0)))
		_credit_trade(killer, victim, float(event.get("t", 0.0)))
		_kills.append({"killer": killer, "victim": victim, "t": event.get("t", 0.0), "traded": false})
	_track_clutches()


func _credit_assist(killer: String, victim: String) -> void:
	var contributors: Dictionary = _damage_to.get(victim, {})
	var best := ASSIST_DAMAGE - 1
	var assister := ""
	for player: String in contributors:
		var amount := int(contributors[player])
		if player != killer and (amount > best or (amount == best and not assister.is_empty() and player < assister)):
			best = amount
			assister = player
	if not assister.is_empty():
		_add(assister, "assists")
		_contributed[assister] = true


## Blinding an enemy counts when the flash came from an enemy of the victim and they were alive.
func _record_flash(actor: String, event: Dictionary) -> void:
	var victim := str(event.get("victim", ""))
	if not _teams.has(actor) or not _alive.get(victim, false) or _teams[actor] == _teams.get(victim, -1):
		return
	_add(actor, "enemies_flashed")
	var until := float(event.get("t", 0.0)) + float(event.get("seconds", 0.0))
	var prior: Dictionary = _flashed.get(victim, {})
	if prior.is_empty() or float(prior["until"]) < until:
		_flashed[victim] = {"by": actor, "until": until}


## A teammate of the killer who blinded the victim, still blind at the kill, gets a flash
## assist (and KAST credit for the round).
func _credit_flash_assist(killer: String, victim: String, time: float) -> void:
	var flash: Dictionary = _flashed.get(victim, {})
	if flash.is_empty() or time > float(flash["until"]):
		return
	var by := str(flash["by"])
	if by != killer and _teams.get(by, -1) == _teams[killer]:
		_add(by, "flash_assists")
		_contributed[by] = true


func _credit_trade(killer: String, victim: String, time: float) -> void:
	var trade := false
	for prior: Dictionary in _kills:
		var teammate := str(prior["victim"])
		if not bool(prior["traded"]) and prior["killer"] == victim and _teams[teammate] == _teams[killer] \
				and time - float(prior["t"]) <= TRADE_SECONDS:
			prior["traded"] = true
			_add(teammate, "traded_deaths")
			_contributed[teammate] = true
			trade = true
	if trade:
		_add(killer, "trade_kills")


func _track_clutches() -> void:
	var survivors := [[], []]
	for player: String in _teams:
		if _alive[player]:
			survivors[_teams[player]].append(player)
	for team: int in 2:
		var opponents: int = survivors[1 - team].size()
		if not _clutch_players.has(team) and survivors[team].size() == 1 and opponents > 0:
			var player: String = survivors[team][0]
			_clutch_players[team] = player
			_clutch_sizes[team] = opponents
			_add(player, "clutch_attempts")
			_clutch(_counts(player), opponents)["attempts"] += 1


func _add(player: String, counter: String, amount: int = 1) -> void:
	var counts := _counts(player)
	counts[counter] = int(counts[counter]) + amount


func _counts(player: String) -> Dictionary:
	return _totals[player]


func _weapon(player: String, id: String) -> Dictionary:
	var weapons: Dictionary = _counts(player)["weapons"]
	if not weapons.has(id):
		weapons[id] = {"shots": 0, "hits": 0, "kills": 0}
	return weapons[id]


static func _clutch(counts: Dictionary, opponent_count: int) -> Dictionary:
	var sizes: Dictionary = counts["clutches"]
	var key := str(opponent_count)
	if not sizes.has(key):
		sizes[key] = {"attempts": 0, "wins": 0}
	return sizes[key]
