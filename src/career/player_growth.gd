class_name PlayerGrowth
extends RefCounted
## Why AI players get better or worse. Nobody improves for being a certain age: each month is
## judged on what the player actually went through ([Month]), and that decides how much they learn,
## which abilities it shows in, and whether their ceiling itself moves.
##
## - Matches teach the most: playing regularly, against opponents good enough to stretch them.
## - A team teaches the rest: the sessions the player really took part in ([TeamWeeks]), each worth
##   what its staff, facilities and squad made of it, and the teammates one can learn from. Without
##   a team there is only solo practice.
## - The person decides what they take from it: work ethic, ambition, mood and morale.
## - Age is how easily things still sink in, and later what the body takes away.
##
## Pure rules over plain values (no database); [WorldDevelopment] gathers the months and applies them.

## Abilities that solo practice reaches; the others are learnt with a team.
const TEAM_ABILITIES: Array[StringName] = [&"utility", &"teamwork", &"communication", &"leadership", &"positioning", &"game_sense"]
## Share of the gap to their ceiling a fully receptive player closes in a month worth 1.0.
const PACE: float = 0.052
## The age learning is over, and the years over which it slowed down until then.
const LEARNING_ENDS: float = 29.5
const LEARNING_YEARS: float = 11.0
## Maps in a month at which match experience reaches half of its full worth.
const HALF_VOLUME: float = 4.0
## Most a month of team sessions can be worth, the sessions (worth 1.0 each) at which half of it is
## reached, and the worth of a month practising alone.
const TEAM_PRACTICE: float = 0.62
const HALF_PRACTICE: float = 20.0
const SOLO_PRACTICE: float = 0.13
## Ability points between a player and the opposition that change a match's worth by half.
const STRETCH_POINTS: float = 25.0
## A ceiling rises only for young players who shine against real opposition...
const BREAKOUT_AGE: int = 24
const BREAKOUT_RATING: float = 1.12
const BREAKOUT_MAPS: int = 4
const BREAKOUT_CHANCE: float = 0.3
## ...and sinks when talent sits unused at the age it should be growing.
const WASTED_AGES: Vector2i = Vector2i(19, 26)
const WASTED_CHANCE: float = 0.18
const CEILING_MAX: int = 97
## Monthly chance that a mechanical ability slips without a single map: alone, or still training.
const RUST_ALONE: float = 0.05
const RUST_BENCH: float = 0.015


## What one player went through in a month.
class Month extends RefCounted:
	var age: int = 20
	var maps: int = 0
	## Average F2F rating over those maps.
	var rating: float = 1.0
	## Average level of the teams they faced (0 when they did not play).
	var opposition: float = 0.0
	## Per map: opening kills, clutches won and assists; and the share of rounds they contributed to.
	var openings: float = 0.0
	var clutches: float = 0.0
	var assists: float = 0.0
	var kast: float = 0.0
	var has_team: bool = false
	## What the team's sessions were worth to them, by activity ([TeamSessions]), and the days missed.
	var practice: Dictionary = {}
	var days_out: int = 0
	## The abilities a manager has them work on ([DevelopmentPlans]).
	var focus: Array = []
	## The best teammate at each ability.
	var teachers: Dictionary[StringName, int] = {}
	## The [CareerPeople] row ({} before they have one), traits and morale (-20..20).
	var person: Dictionary = {}
	var traits: Dictionary[StringName, int] = {}
	var morale: int = 0


## How easily a player of this age still learns (1 as a teenager, 0 at the end).
static func receptiveness(age: int) -> float:
	return pow(clampf((LEARNING_ENDS - age) / LEARNING_YEARS, 0.0, 1.0), 1.2)


## What playing was worth: the first maps teach most, and only opponents near or above one's own
## level ([param own]) teach much.
static func match_worth(month: Month, own: int) -> float:
	if month.maps == 0:
		return 0.0
	var faced := month.opposition if month.opposition > 0.0 else float(own)
	return month.maps / (month.maps + HALF_VOLUME) * clampf(1.0 + (faced - own) / STRETCH_POINTS * 0.5, 0.35, 1.4)


## What practising was worth before the player's own effort.
static func practice_worth(month: Month) -> float:
	if not month.has_team:
		return SOLO_PRACTICE
	var done := 0.0
	for activity: StringName in TeamSessions.DEVELOPS:
		done += float(month.practice.get(activity, 0.0)) * TeamSessions.DEVELOPS[activity]
	return TEAM_PRACTICE * done / (done + HALF_PRACTICE)


## How much of the month's sessions trained [param ability], against an even spread (-0.25..0.4).
static func practice_lean(month: Month, ability: StringName) -> float:
	var total := 0.0
	var trained := 0.0
	var teaching := 0
	for activity: StringName in TeamSessions.TEACHES:
		var worth := float(month.practice.get(activity, 0.0))
		total += worth
		if (TeamSessions.TEACHES[activity] as Array).has(ability):
			trained += worth
			teaching += 1
	if total <= 0.0:
		return 0.0
	return clampf((trained / total - teaching / float(TeamSessions.TEACHES.size())) * 0.9, -0.25, 0.4)


## How hard they work at it (about 0.5..1.6).
static func effort(month: Month) -> float:
	var worth := 1.0 + (int(month.person.get("professionalism", 10)) - 10) * 0.04 + (int(month.person.get("ambition", 10)) - 10) * 0.015
	worth += 0.12 * int(month.traits.get(&"tr_hard_worker", 0)) - 0.12 * int(month.traits.get(&"tr_coaster", 0))
	return clampf(worth, 0.45, 1.6)


## What their state of mind lets them take in (0.55..1.25).
static func spirit(month: Month) -> float:
	return clampf(1.0 + int(month.person.get("happiness", 0)) / 100.0 + month.morale / 80.0, 0.55, 1.25)


## Everything together: what the month taught (0 = nothing, about 1 = a good month as a starter).
static func learning(month: Month, own: int) -> float:
	return (match_worth(month, own) * lerpf(1.0, effort(month), 0.5) + practice_worth(month) * effort(month)) * spirit(month)


## Which abilities the month showed in (1 = an ordinary share).
static func emphasis(ability: StringName, value: int, role: StringName, month: Month) -> float:
	var weight := 1.2 if (CareerCatalog.ROLE_FOCUS.get(role, []) as Array).has(ability) else 0.95
	if month.has_team:
		weight += clampf((int(month.teachers.get(ability, value)) - value) / 40.0, 0.0, 0.5) + practice_lean(month, ability)
	else:
		weight *= 0.35 if TEAM_ABILITIES.has(ability) else 1.3
	if month.maps > 0:
		match ability:
			&"aim", &"reaction", &"movement":
				weight += clampf((month.openings - 2.0) * 0.12, -0.15, 0.35)
			&"composure":
				weight += clampf(month.clutches * 0.8, 0.0, 0.5)
			&"utility":
				weight += clampf((month.assists - 3.5) * 0.08, -0.15, 0.3)
			&"teamwork", &"positioning":
				weight += clampf((month.kast - 0.7) * 2.0, -0.2, 0.3)
			&"leadership":
				weight += 0.4 if role == &"igl" else -0.3
	elif ability == &"composure" or ability == &"consistency":
		weight *= 0.5  # Only learnt when it counts.
	return maxf(weight, 0.1)


## One month for a player. Returns only what changed (the ceiling included).
static func develop(truth: Dictionary, role: StringName, month: Month, rng: RandomNumberGenerator) -> Dictionary:
	var changes: Dictionary = {}
	var own := WorldDevelopment.overall(truth)
	var ceiling := int(truth.get(CareerCatalog.POTENTIAL, 0))
	var gap := maxi(ceiling - own, 0)
	var learnt := learning(month, own)
	var grow := PACE * receptiveness(month.age) * learnt * gap
	var fading := WorldDevelopment.decline_chance(month.age) * upkeep(month)
	var rust := 0.0
	if month.maps == 0 and month.age >= WASTED_AGES.x:
		rust = RUST_BENCH if month.has_team else RUST_ALONE
	var weights: Dictionary[StringName, float] = {}
	for ability: StringName in CareerCatalog.ABILITIES:
		if truth.has(ability):
			weights[ability] = emphasis(ability, int(truth[ability]), role, month)
	weights = DevelopmentPlans.turned(weights, month.focus, effort(month))
	for ability: StringName in weights:
		var before := int(truth[ability])
		var mechanical := WorldDevelopment.MECHANICAL.has(ability)
		var chance := grow * weights[ability]
		if month.age > 28 and not mechanical and own <= ceiling + 2:
			# Veterans pick up experience by playing.
			chance = maxf(chance, 0.05 * match_worth(month, own))
		# A chance over 1 is a whole point and the chance of another.
		var value := before + int(chance) + (1 if rng.randf() < chance - int(chance) else 0)
		var fade := fading + rust if mechanical else (fading * WorldDevelopment.LATE_DECLINE_SHARE
			if month.age >= WorldDevelopment.LATE_DECLINE_AGE else 0.0)
		if rng.randf() < fade:
			value -= 1
		value = clampi(value, 1, 99)
		if value != before:
			changes[ability] = value
	var moved := ceiling_change(month, own, ceiling, rng)
	if moved != 0:
		changes[CareerCatalog.POTENTIAL] = ceiling + moved
	return changes


## How much of the ageing a player feels: those who look after themselves and keep playing last longer.
static func upkeep(month: Month) -> float:
	return clampf(1.25 - 0.3 * month.maps / (month.maps + HALF_VOLUME) - (int(month.person.get("professionalism", 10)) - 10) * 0.025, 0.7, 1.4)


## +1 when a young player outgrows what was expected of them, -1 when their talent goes unused, else 0.
static func ceiling_change(month: Month, own: int, ceiling: int, rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	if month.age <= BREAKOUT_AGE and month.maps >= BREAKOUT_MAPS and month.rating >= BREAKOUT_RATING \
			and month.opposition >= own - 3 and ceiling < CEILING_MAX:
		return 1 if roll < BREAKOUT_CHANCE * effort(month) else 0
	if month.age >= WASTED_AGES.x and month.age <= WASTED_AGES.y and month.maps == 0 and ceiling - own > 4:
		var held := effort(month) * (1.5 if month.has_team else 1.0)
		return -1 if roll < WASTED_CHANCE / held else 0
	return 0


## What shaped the month most, for people reading about the player. Says nothing the outside world
## could not know: no true abilities and no ceiling.
static func summary(month: Month, own: int) -> String:
	if month.days_out >= 10:
		return "Out injured for much of the month"
	if month.maps == 0:
		return "Training with the team, but not playing" if month.has_team else "Without a team, practising alone"
	if spirit(month) < 0.8:
		return "Unhappy, and it shows in training"
	var faced := month.opposition - own
	if month.maps < 3:
		return "Few matches to learn from"
	if faced >= 4.0:
		return "Tested by stronger opponents"
	if faced <= -6.0:
		return "Rarely tested by the opposition"
	if month.has_team and practice_worth(month) >= 0.36:
		return "Playing regularly and training hard with the team"
	return "Playing regularly at their level"
