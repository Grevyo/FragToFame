class_name AttackPlay
extends RefCounted
## How a team of attacking bots takes a site this round: who gathers where, who throws what and
## when, and who pushes first. Several styles, so rounds do not all look alike:
##
## - RUSH: everyone runs in at once (no utility).
## - DEFAULT: spread out on the way in; at the entrance one player flashes off the cuff and a
##   teammate peeks off it.
## - EXECUTE: gather, smokes in parallel, the flash once they bloom, then everyone goes.
## - EXECUTE_TOGETHER: gather, everybody throws at once and pushes as they throw (hurried
##   throws: they miss more).
## - SUPPORTED_ENTRY: supports throw from the gathering spot while an entry pair goes in off the
##   first flash; the supports follow.
## - SPLIT: two groups gather at two entrances and push at the same moment.
## - FAKE: the fakers gather at the other site and throw their utility there; the rest wait for
##   it, then execute the real site while the fakers rotate in behind.
##
## A plan from the team's leader ([BotTactics]) adds the rest: who is entry and trade, a lurker
## holding the far side, and on a default round the map-control spots the team takes first
## (the squad calls the hit with [method start_approach], on the site the leader chooses).
##
## In every style the first two in form an entry pair: the trader walks shoulder to shoulder with
## the entry so they peek the entrance together (a double peek). Throws are solved against the map
## ([UtilityLineup]) and thrown by the bots; one that cannot be made from the gathering spot is
## tried from the doorway. FPS runtime only (bots and physics), no career data; Milestone 7 C's
## next part maps the career round plans (default, execute, split, rush) onto these styles.

enum Style { RUSH, DEFAULT, EXECUTE, EXECUTE_TOGETHER, SUPPORTED_ENTRY, SPLIT, FAKE }
enum Phase { APPROACH, GATHER, UTILITY, GO, MAP_CONTROL }

const STYLE_NAMES: Dictionary[Style, String] = {
	Style.RUSH: "rush", Style.DEFAULT: "default", Style.EXECUTE: "execute",
	Style.EXECUTE_TOGETHER: "execute together", Style.SUPPORTED_ENTRY: "supported entry", Style.SPLIT: "split", Style.FAKE: "fake",
}
## How hurried each style's throws are (1 = the thrower's own pace; lower = faster and wider).
const HURRY: Dictionary[Style, float] = {
	Style.RUSH: 0.4, Style.DEFAULT: 0.6, Style.EXECUTE: 1.0, Style.EXECUTE_TOGETHER: 0.5,
	Style.SUPPORTED_ENTRY: 0.85, Style.SPLIT: 0.9, Style.FAKE: 0.8,
}
const GATHERED_RADIUS: float = 6.0
const GATHER_LIMIT: float = 14.0
## Utility time allowed: this much plus a multiple of the slowest thrower's line-up time.
const UTILITY_BASE: float = 6.0
const UTILITY_PER_LINEUP: float = 2.5
## The field reports actual detonation, including late bounces. A missing
## notification must never keep the team at the entrance indefinitely.
const EVENT_GRACE: float = 0.15
## A lane on DEFAULT flashes once its lead is this close to the entrance, with a flasher this close.
const PEEK_RANGE: float = 9.0
const FLASHER_RANGE: float = 16.0
const DEFAULT_PEEK_LIMIT: float = 7.0
## A doorway thrower gives up walking after this long, plus a second for every 3 m it has to go.
const WALK_LIMIT: float = 6.0
const LINEUP_TOLERANCE: float = 2.5
## The trader walks this far to the side of the entry.
const PAIR_OFFSET: float = 1.3
## The real lane of a fake waits this long for the fake before executing anyway.
const FAKE_WAIT: float = 20.0


class Lane extends RefCounted:
	var plan: SiteExecute
	var bots: Array[BotController] = []
	var phase: Phase = Phase.GATHER
	var phase_time: float = 0.0
	## Throws still to hand out: {utility, target}; bot ID -> throw it walks to the doorway for.
	var throws: Array[Dictionary] = []
	var walkers: Dictionary[String, Dictionary] = {}
	## Bots let go to push (bot ID -> true) and which bot ID threw which pending throw.
	var released: Dictionary[String, bool] = {}
	var smoke_deadlines: Dictionary[String, float] = {}
	var flash_ready_by: float = 0.0
	var flash_owner: String = ""
	var flash_popped: bool = false
	var flashed_at: float = -1.0
	var flasher_id: String = ""
	var style: Style = Style.EXECUTE
	var entry: BotController = null
	var trader: BotController = null
	## Bots that have reached this lane's entrance.
	var through: Dictionary[String, bool] = {}

	func living() -> Array[BotController]:
		return bots.filter(func(bot: BotController) -> bool: return bot.is_alive())


var style: Style = Style.EXECUTE
var lanes: Array[Lane] = []
var site: String = ""
## Bot ID of the bomb carrier (kept off the entry: the bomb goes in behind the first two).
var carrier_id: String = ""
var rng: RandomNumberGenerator = null
## Planned jobs (bot ID -> RoundPlan job), lurkers (bot ID -> [spot, watch]) and default-round
## map-control spots (bot ID -> position).
var jobs: Dictionary[String, StringName] = {}
var lurkers: Dictionary[String, Array] = {}
var spots: Dictionary[String, Vector3] = {}


## A style for this round, weighed from what the team has: no utility means a rush or a default;
## a split needs four players and a second way in.
static func choose_style(dice: RandomNumberGenerator, attackers: int, utility: int, flashes: int, entrances: int) -> Style:
	var weights: Dictionary[Style, float] = {Style.RUSH: 1.0, Style.DEFAULT: 2.0}
	if utility >= 2:
		weights[Style.EXECUTE] = 3.0
		weights[Style.EXECUTE_TOGETHER] = 2.0
		weights[Style.SUPPORTED_ENTRY] = 2.0 if attackers >= 3 else 0.0
		weights[Style.SPLIT] = 2.0 if attackers >= 4 and entrances >= 2 else 0.0
	if flashes == 0:
		weights[Style.DEFAULT] = 1.0
	var total := 0.0
	for weight: float in weights.values():
		total += weight
	var roll := dice.randf() * total
	for key: Style in weights:
		roll -= weights[key]
		if roll <= 0.0:
			return key
	return Style.DEFAULT


## The play of [param chosen] on site [param letter] for [param attackers]. Null when the map has
## no plan for the site (no simulation graph): the squad then walks straight in.
## [param details] (all optional) carries the leader's plan: "jobs" (bot ID -> job), "lurkers"
## (bot ID -> [spot, watch]), "spots" (bot ID -> map-control position), "fake_site" and
## "fake_holds" for a fake, and "from" (the place the attack starts from; default attack spawn,
## a retake starts from the defence spawn).
static func create(chosen: Style, map: SimMap, letter: String, holds: Array, attackers: Array[BotController],
		dice: RandomNumberGenerator, bomb_carrier: String = "",
		details: Dictionary = {}) -> AttackPlay:
	var from := str(details.get("from", ""))
	var main := SiteExecute.plan(map, letter, holds, "", from)
	if main == null or attackers.is_empty():
		return null
	var play := AttackPlay.new()
	play.style = chosen
	play.site = letter
	play.rng = dice
	play.carrier_id = bomb_carrier
	play.jobs.assign(details.get("jobs", {}))
	play.lurkers.assign(details.get("lurkers", {}))
	play.spots.assign(details.get("spots", {}))
	# Lurkers play their own game: they are no lane's.
	var members: Array[BotController] = attackers.filter(func(bot: BotController) -> bool:
		return not play.lurkers.has(bot.bot_id))
	if members.is_empty():
		members = attackers
		play.lurkers.clear()
	var second: SiteExecute = null
	if chosen == Style.SPLIT:
		for other: String in play._other_entrances(map, letter, main.entrance_id, from):
			second = SiteExecute.plan(map, letter, holds, other, from)
			if second != null:
				break
		if second == null or members.size() < 2:
			play.style = Style.EXECUTE
	var fake: SiteExecute = null
	var fakers: Array[BotController] = []
	if chosen == Style.FAKE:
		fake = SiteExecute.plan(map, str(details.get("fake_site", "")), details.get("fake_holds", []) as Array, "", from)
		fakers = members.filter(func(bot: BotController) -> bool: return play.jobs.get(bot.bot_id, &"") == RoundPlan.FAKER)
		if fakers.is_empty() and members.size() >= 3:
			fakers = members.slice(members.size() - 1)
		if fake == null or fakers.is_empty() or fakers.size() >= members.size():
			play.style = Style.EXECUTE
	match play.style:
		Style.SPLIT:
			var half := ceili(members.size() / 2.0)
			play._add_lane(main, members.slice(0, half), Style.SPLIT)
			play._add_lane(second, members.slice(half), Style.SPLIT)
		Style.FAKE:
			play._add_lane(main, members.filter(func(bot: BotController) -> bool: return not fakers.has(bot)), Style.EXECUTE)
			play._add_lane(fake, fakers, Style.FAKE)
		_:
			play._add_lane(main, members, play.style)
	return play


## The real lane of a fake waits while the fake lane has not thrown yet.
func _fake_pending(lane: Lane) -> bool:
	if style != Style.FAKE or lane.style == Style.FAKE:
		return false
	return lanes.any(func(other: Lane) -> bool:
		return other.style == Style.FAKE and other.phase != Phase.GO and not other.living().is_empty())


## A default round: the team leaves its map-control spots and moves up on the site.
func start_approach() -> void:
	for lane: Lane in lanes:
		if lane.phase == Phase.MAP_CONTROL:
			lane.phase = Phase.APPROACH
			lane.phase_time = 0.0


func in_map_control() -> bool:
	return lanes.any(func(lane: Lane) -> bool: return lane.phase == Phase.MAP_CONTROL)


## The site's other ways in, nearest to the start place first.
func _other_entrances(map: SimMap, letter: String, taken: String, from: String = "") -> Array[String]:
	var spawn := map.spawn("attack") if from.is_empty() else from
	var list: Array[String] = []
	for id: String in map.entrances("site_" + letter):
		if id != taken and map.distance(spawn, id) >= 0.0:
			list.append(id)
	list.sort_custom(func(x: String, y: String) -> bool: return map.distance(spawn, x) < map.distance(spawn, y))
	return list


func _add_lane(take: SiteExecute, members: Array[BotController], lane_style: Style) -> void:
	var lane := Lane.new()
	lane.style = lane_style
	lane.plan = take
	lane.bots = members
	match lane.style:
		Style.RUSH:
			lane.phase = Phase.GO
		Style.DEFAULT:
			lane.phase = Phase.MAP_CONTROL if not spots.is_empty() else Phase.APPROACH
		_:
			lane.phase = Phase.GATHER
	if lane.phase == Phase.GO:
		for bot: BotController in members:
			lane.released[bot.bot_id] = true
	# What this lane throws. A split lane keeps to its own entrance (the other lane is coming in
	# through the rotation); a supported entry flashes first for the pair going in.
	var smokes := take.smokes.slice(0, 1) if lane.style == Style.SPLIT or lane.style == Style.FAKE else take.smokes
	if lane.style == Style.SUPPORTED_ENTRY and take.flash != Vector3.INF:
		lane.throws.append({"utility": EquipmentCatalog.FLASH, "target": take.flash})
	if lane.style != Style.RUSH and lane.style != Style.DEFAULT:
		for point: Vector3 in smokes:
			lane.throws.append({"utility": EquipmentCatalog.SMOKE, "target": point})
		if take.fire != Vector3.INF and lane.style != Style.SPLIT and lane.style != Style.FAKE:
			lane.throws.append({"utility": EquipmentCatalog.FIRE, "target": take.fire})
		if take.flash != Vector3.INF and lane.style != Style.SUPPORTED_ENTRY:
			lane.throws.append({"utility": EquipmentCatalog.FLASH, "target": take.flash})
	lanes.append(lane)


## Advances the play by [param delta] seconds. [param cut_short] (contact, the bomb dropped or
## planted, the clock running down) sends everyone in at once.
func update(delta: float, cut_short: bool) -> void:
	for lane: Lane in lanes:
		lane.phase_time += delta
		if lane.living().is_empty():
			lane.phase = Phase.GO
		if cut_short and lane.phase != Phase.GO:
			_go(lane)
	match style:
		Style.SPLIT:
			_update_split()
		_:
			for lane: Lane in lanes:
				_update_lane(lane)
	for lane: Lane in lanes:
		_update_pair(lane)


func _update_lane(lane: Lane) -> void:
	match lane.phase:
		Phase.GATHER:
			if _fake_pending(lane) and lane.phase_time < FAKE_WAIT:
				return
			if _gathered(lane) or lane.phase_time > GATHER_LIMIT:
				_start_utility(lane)
		Phase.UTILITY:
			_update_utility(lane)
		Phase.APPROACH:
			_update_default(lane)


## Both lanes gather, throw and go together: neither goes in alone.
func _update_split() -> void:
	var all_gathered := true
	for lane: Lane in lanes:
		if lane.phase == Phase.GATHER and not _gathered(lane) and lane.phase_time <= GATHER_LIMIT:
			all_gathered = false
	if all_gathered:
		for lane: Lane in lanes:
			if lane.phase == Phase.GATHER:
				_start_utility(lane)
	var all_ready := true
	for lane: Lane in lanes:
		if lane.phase == Phase.UTILITY:
			_hand_out(lane)
			if not _lane_ready(lane) and lane.phase_time <= _utility_limit(lane):
				all_ready = false
	if all_ready:
		for lane: Lane in lanes:
			if lane.phase == Phase.UTILITY:
				_go(lane)


func _gathered(lane: Lane) -> bool:
	return lane.living().all(func(bot: BotController) -> bool:
		return _flat(bot.global_position, lane.plan.staging) <= GATHERED_RADIUS)


func _start_utility(lane: Lane) -> void:
	lane.phase = Phase.UTILITY
	lane.phase_time = 0.0
	if lane.style == Style.EXECUTE_TOGETHER:
		# Everyone not throwing pushes straight away; throwers go as their grenade leaves the hand.
		# Somebody has to be pushing: when every one of them has a throw, the fire stays in the pocket.
		if lane.throws.size() >= lane.living().size():
			lane.throws = lane.throws.filter(func(throw: Dictionary) -> bool: return throw["utility"] != EquipmentCatalog.FIRE)
		var throwers := _plan_throwers(lane)
		for bot: BotController in lane.living():
			if not throwers.has(bot.bot_id):
				lane.released[bot.bot_id] = true


## Which bots will throw this lane's grenades (first carrier of each, one grenade each).
func _plan_throwers(lane: Lane) -> Dictionary[String, bool]:
	var busy: Dictionary[String, bool] = {}
	for throw: Dictionary in lane.throws:
		for bot: BotController in lane.living():
			if not busy.has(bot.bot_id) and bot.weapons.utility_count(throw["utility"] as StringName) > 0:
				busy[bot.bot_id] = true
				break
	return busy


func _update_utility(lane: Lane) -> void:
	_hand_out(lane)
	if _lane_ready(lane) or lane.phase_time > _utility_limit(lane):
		_go(lane)


## True when the lane may go: the flash is out and has had its moment, or there is nothing left
## to throw. A supported entry releases its pair when the flash detonates.
func _lane_ready(lane: Lane) -> bool:
	var pending := not lane.throws.is_empty() or not lane.walkers.is_empty() \
		or lane.living().any(func(bot: BotController) -> bool: return bot.is_throwing())
	if lane.style == Style.EXECUTE_TOGETHER:
		return not pending
	if lane.style == Style.SUPPORTED_ENTRY:
		if not _flash_pending(lane) and _flash_clear(lane):
			_release_pair(lane)
			return not pending
		return false
	return not pending and _flash_clear(lane) and _smokes_clear(lane)


func _flash_clear(lane: Lane) -> bool:
	return lane.flashed_at < 0.0 or lane.flash_popped or lane.phase_time >= lane.flashed_at \
		+ float(EquipmentCatalog.params(EquipmentCatalog.FLASH)["fuse"]) + EVENT_GRACE


func _smokes_clear(lane: Lane) -> bool:
	for throw: Dictionary in lane.walkers.values():
		if throw["utility"] == EquipmentCatalog.SMOKE:
			return false
	for deadline: float in lane.smoke_deadlines.values():
		if lane.phase_time < deadline:
			return false
	return true


func on_detonated(item: StringName, thrower: String) -> void:
	for lane: Lane in lanes:
		if item == EquipmentCatalog.SMOKE:
			lane.smoke_deadlines.erase(thrower)
		elif item == EquipmentCatalog.FLASH and thrower == lane.flash_owner and lane.flashed_at >= 0.0:
			lane.flash_popped = true


func _flash_pending(lane: Lane) -> bool:
	if lane.walkers.values().any(func(throw: Dictionary) -> bool: return throw["utility"] == EquipmentCatalog.FLASH):
		return true
	if lane.throws.any(func(throw: Dictionary) -> bool: return throw["utility"] == EquipmentCatalog.FLASH):
		return true
	return lane.flasher_id != ""


func _utility_limit(lane: Lane) -> float:
	var slowest := 0.0
	for bot: BotController in lane.living():
		slowest = maxf(slowest, bot.skill.lineup_time)
	var limit := maxf(UTILITY_BASE + UTILITY_PER_LINEUP * slowest, lane.flash_ready_by)
	# A carrier may still be walking when the usual budget runs out.
	for order: Dictionary in lane.walkers.values():
		limit = maxf(limit, float(order.get("since", 0.0)) + _walk_budget(order) + slowest + 1.0)
	# Allow the final grenade to resolve even after a late doorway throw.
	for deadline: float in lane.smoke_deadlines.values():
		limit = maxf(limit, deadline + 2.5)
	if lane.flashed_at >= 0.0:
		limit = maxf(limit, lane.flashed_at + float(EquipmentCatalog.params(EquipmentCatalog.FLASH)["fuse"]) + EVENT_GRACE)
	return limit


## Hands this lane's next throw to a free carrier (one line-up solved per update). Throws go out
## in parallel; on an execute the flash waits for the smokes to bloom.
func _hand_out(lane: Lane) -> void:
	for bot_id: String in lane.walkers.keys():
		_walk_and_throw(lane, bot_id)
	if lane.throws.is_empty():
		return
	# A supported entry's flash goes first: the supports hold their grenades until it is out.
	if lane.style == Style.SUPPORTED_ENTRY and lane.flashed_at < 0.0 and lane.flasher_id != "":
		return
	var next: Dictionary = lane.throws[0]
	var utility := next["utility"] as StringName
	if utility == EquipmentCatalog.FLASH and lane.style in [Style.EXECUTE, Style.SPLIT]:
		var smokes_out := not lane.throws.any(func(throw: Dictionary) -> bool: return throw["utility"] == EquipmentCatalog.SMOKE)
		if not smokes_out or not lane.walkers.is_empty() or not _smokes_clear(lane) \
				or lane.living().any(func(bot: BotController) -> bool: return bot.is_throwing()):
			return
	var thrower := _free_carrier(lane, utility)
	if thrower == null:
		# Nobody can throw it right now: try again shortly unless nobody who may throw carries it.
		if not lane.living().any(func(bot: BotController) -> bool:
				return bot.weapons.utility_count(utility) > 0 and _may_throw(lane, bot)):
			lane.throws.pop_front()
		return
	lane.throws.pop_front()
	if utility == EquipmentCatalog.FLASH:
		lane.flasher_id = thrower.bot_id
		# Reserve time once, when the final throw is assigned. A late smoke
		# detonation removes its deadline but must not cut off the flash.
		lane.flash_ready_by = lane.phase_time + thrower.skill.lineup_time + 2.0
	throw_now(thrower, utility, next["target"] as Vector3, HURRY[lane.style], func() -> void:
		if lane.phase != Phase.UTILITY:
			return
		next["since"] = lane.phase_time
		next["distance"] = _flat(thrower.global_position, lane.plan.throw_spot)
		lane.walkers[thrower.bot_id] = next)


## The free carrier of [param utility] nearest the gathering spot (a straggler is no thrower).
func _free_carrier(lane: Lane, utility: StringName) -> BotController:
	var best: BotController = null
	for bot: BotController in lane.living():
		if bot.weapons.utility_count(utility) > 0 and not bot.is_throwing() and bot.target == null \
				and not lane.walkers.has(bot.bot_id) and _may_throw(lane, bot) \
				and (best == null or _flat(bot.global_position, lane.plan.staging) < _flat(best.global_position, lane.plan.staging)):
			best = bot
	return best


## On a supported entry the pair going in carries its utility in; the supports throw.
func _may_throw(lane: Lane, bot: BotController) -> bool:
	return lane.style != Style.SUPPORTED_ENTRY or not _in_pair(lane, bot)


func _walk_budget(order: Dictionary) -> float:
	return WALK_LIMIT + minf(6.0, float(order.get("distance", 0.0)) / 3.0)


func _walk_and_throw(lane: Lane, bot_id: String) -> void:
	var throw := lane.walkers[bot_id]
	var bot: BotController = null
	for member: BotController in lane.bots:
		if member.bot_id == bot_id:
			bot = member
	var alive := bot != null and bot.is_alive()
	var arrived := alive and _flat(bot.global_position, lane.plan.throw_spot) <= 1.0
	var allowed := _walk_budget(throw)
	if alive and not arrived and lane.phase_time - float(throw["since"]) < allowed:
		return
	lane.walkers.erase(bot_id)
	# Even if the exact spot was blocked, solve once more from where
	# the carrier got to. The usual trajectory and miss limits still apply.
	var is_flash: bool = throw["utility"] == EquipmentCatalog.FLASH
	var give_up := func() -> void:
		if is_flash:
			lane.flasher_id = ""
	if not alive:
		give_up.call()
	elif throw_now(bot, throw["utility"] as StringName, throw["target"] as Vector3, HURRY[lane.style], give_up) and throw["utility"] == EquipmentCatalog.FLASH:
		lane.flash_ready_by = lane.phase_time + bot.skill.lineup_time + 2.0


## [param bot] works out and throws [param utility] at [param target] from where it stands, at
## [param hurry]'s pace. [param failed] is called when it cannot be thrown from there (at once,
## returning false, when the bot carries none).
func throw_now(bot: BotController, utility: StringName, target: Vector3, hurry: float, failed: Callable) -> bool:
	if bot.plan_throw(utility, target, LINEUP_TOLERANCE, hurry, failed):
		return true
	failed.call()
	return false


## Off the cuff: once the lead nears the entrance, a teammate with a flash pops it and the lead
## peeks off it (the lead waits for the flash; everyone else keeps moving).
func _update_default(lane: Lane) -> void:
	if lane.entry == null:
		var lead := _nearest(lane.living(), lane.plan.entrance, "")
		if lead == null or _flat(lead.global_position, lane.plan.entrance) > PEEK_RANGE:
			return
		lane.entry = lead
		lane.phase_time = 0.0
		var flasher: BotController = null
		for bot: BotController in lane.living():
			if bot != lead and bot.weapons.utility_count(EquipmentCatalog.FLASH) > 0 \
					and _flat(bot.global_position, lane.plan.entrance) <= FLASHER_RANGE:
				flasher = bot
				break
		if flasher == null or lane.plan.flash == Vector3.INF:
			_go(lane)
			return
		lane.flasher_id = flasher.bot_id
		throw_now(flasher, EquipmentCatalog.FLASH, lane.plan.flash, HURRY[lane.style], _go.bind(lane))
		return
	if (lane.flashed_at >= 0.0 and _flash_clear(lane)) or (lane.phase_time > DEFAULT_PEEK_LIMIT and lane.flashed_at < 0.0) \
			or (lane.flasher_id != "" and lane.flashed_at < 0.0 and not _bot(lane, lane.flasher_id).is_throwing()):
		_go(lane)


## A grenade left a hand (or a throw was given up).
func on_utility_finished(bot: BotController, utility: StringName, thrown: bool) -> void:
	for lane: Lane in lanes:
		if not lane.bots.has(bot):
			continue
		var kind := EquipmentCatalog.utility_kind(utility)
		if thrown and kind == EquipmentCatalog.KIND_FLASH:
			lane.flashed_at = lane.phase_time
			lane.flash_owner = bot.bot_id
			lane.flash_popped = false
		elif thrown and kind == EquipmentCatalog.KIND_SMOKE:
			lane.smoke_deadlines[bot.bot_id] = lane.phase_time + float(EquipmentCatalog.params(utility)["max_fuse"]) + EVENT_GRACE
		if kind == EquipmentCatalog.KIND_FLASH:
			lane.flasher_id = ""
		# Throw and go: the thrower pushes the moment its grenade is out.
		if lane.style == Style.EXECUTE_TOGETHER and lane.phase == Phase.UTILITY:
			lane.released[bot.bot_id] = true


func _go(lane: Lane) -> void:
	lane.phase = Phase.GO
	lane.walkers.clear()
	for bot: BotController in lane.bots:
		lane.released[bot.bot_id] = true
	_release_pair(lane)


## The entry pair: the nearest two to the entrance (the bomb carrier only if nobody else).
func _release_pair(lane: Lane) -> void:
	if lane.entry != null and lane.trader != null:
		return
	var living := lane.living()
	if lane.entry == null:
		lane.entry = _with_job(living, RoundPlan.ENTRY)
	if lane.entry == null:
		lane.entry = _nearest(living, lane.plan.entrance, carrier_id)
	if lane.entry != null:
		lane.released[lane.entry.bot_id] = true
		lane.trader = _with_job(living.filter(func(bot: BotController) -> bool: return bot != lane.entry), RoundPlan.TRADE)
		if lane.trader == null:
			lane.trader = _nearest(living.filter(func(bot: BotController) -> bool: return bot != lane.entry), lane.entry.global_position, carrier_id)
		if lane.trader != null:
			lane.released[lane.trader.bot_id] = true


func _with_job(candidates: Array, job: StringName) -> BotController:
	for bot: BotController in candidates:
		if jobs.get(bot.bot_id, &"") == job:
			return bot
	return null


func _in_pair(lane: Lane, bot: BotController) -> bool:
	if lane.entry == null:
		var near := lane.living()
		near.sort_custom(func(a: BotController, b: BotController) -> bool:
			return _flat(a.global_position, lane.plan.entrance) < _flat(b.global_position, lane.plan.entrance))
		var pair := near.filter(func(member: BotController) -> bool: return member.bot_id != carrier_id).slice(0, 2)
		return pair.has(bot)
	return bot == lane.entry or bot == lane.trader


## The pair splits when either falls; released bots on a split note when they are through their
## own entrance (until then they head for it, not the shortest way to the site).
func _update_pair(lane: Lane) -> void:
	if lane.trader != null and (lane.entry == null or not lane.entry.is_alive() or not lane.trader.is_alive()):
		lane.trader = null
	for bot: BotController in lane.living():
		if _flat(bot.global_position, lane.plan.entrance) <= 3.5:
			lane.through[bot.bot_id] = true


## Where [param bot] should be: {goal, watch} for its part in the play, or {} for the squad's
## default site take (pushing in).
func order_for(bot: BotController) -> Dictionary:
	if lurkers.has(bot.bot_id):
		var lurk: Array = lurkers[bot.bot_id]
		return {"goal": lurk[0] as Vector3, "watch": lurk[1] as Vector3}
	for lane: Lane in lanes:
		if not lane.bots.has(bot):
			continue
		var eye := Vector3(0, 1.5, 0)
		if lane.walkers.has(bot.bot_id):
			return {"goal": lane.plan.throw_spot, "watch": lane.plan.entrance + eye}
		if bot.is_throwing():
			return {"hold": true}
		if bot == lane.trader and lane.entry != null and lane.entry.is_alive() \
				and _flat(lane.entry.global_position, lane.plan.entrance) < PEEK_RANGE * 1.5:
			var ahead := lane.plan.entrance - lane.entry.global_position
			var side := Vector3(-ahead.z, 0.0, ahead.x).normalized() if Vector2(ahead.x, ahead.z).length() > 0.1 else Vector3.RIGHT
			return {"goal": lane.entry.global_position + side * PAIR_OFFSET, "watch": lane.plan.entrance + eye}
		if lane.released.has(bot.bot_id):
			# Through this lane's own entrance, not just the shortest way to the site.
			if lanes.size() > 1 and not lane.through.has(bot.bot_id):
				return {"goal": lane.plan.entrance, "watch": lane.plan.entrance + eye, "spread": true}
			return {}
		if lane.phase == Phase.MAP_CONTROL:
			# Taking the map: each to its spot, watching the way the site is.
			if spots.has(bot.bot_id):
				return {"goal": spots[bot.bot_id], "watch": lane.plan.entrance + eye}
			return {"goal": lane.plan.staging, "watch": lane.plan.entrance + eye, "spread": true}
		if lane.phase == Phase.APPROACH:
			# Off the cuff: move up to the entrance together; once the lead is at the corner,
			# everyone waits for the flash.
			if lane.entry == null:
				return {"goal": lane.plan.throw_spot, "watch": lane.plan.entrance + eye, "spread": true}
			return {"hold": true, "watch": lane.plan.entrance + eye}
		return {"goal": lane.plan.staging, "watch": lane.plan.entrance + eye, "spread": true}
	return {}


## Bot IDs let go to push.
func released() -> Array[String]:
	var list: Array[String] = []
	for lane: Lane in lanes:
		for id: String in lane.released:
			list.append(id)
	return list


func is_going() -> bool:
	return lanes.all(func(lane: Lane) -> bool: return lane.phase == Phase.GO)


func _bot(lane: Lane, id: String) -> BotController:
	for bot: BotController in lane.bots:
		if bot.bot_id == id:
			return bot
	return null


static func _nearest(candidates: Array, point: Vector3, avoid_id: String) -> BotController:
	var best: BotController = null
	for bot: BotController in candidates:
		if bot.bot_id == avoid_id and candidates.size() > 1:
			continue
		if best == null or _flat(bot.global_position, point) < _flat(best.global_position, point):
			best = bot
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
