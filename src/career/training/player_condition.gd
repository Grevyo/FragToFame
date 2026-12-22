class_name PlayerCondition
extends RefCounted
## The state a professional is in: tiredness from work, confidence from playing and preparing, and
## the strains and illnesses that come when too much is asked for too long. Pure rules.
##
## - Tiredness (0-100) rises with every session and map and falls with every night's rest. People who
##   look after themselves tire less, older ones recover more slowly, and a club that cares helps.
## - Confidence (0-100) is slow: it is built by playing regularly and by well-led preparation, and
##   ebbs without them. Winning rounds or shining in one match is form and morale, not confidence.
## - Injuries become likely with sustained tiredness, not by a fixed chance.
##
## Humans have no tiredness and are never injured: their condition is the person playing.

const START_STARTER: float = 65.0
const START_BENCH: float = 50.0
const START_FREE: float = 38.0
const START_TIRED: float = 25.0
## Tiredness from one map of a series.
const MAP_LOAD: float = 5.0
## A night's share of tiredness gone: at least, with good care, and after a day off.
const REST: float = 0.105
const REST_CARE: float = 0.05
const REST_DAY_OFF: float = 0.04
## Confidence: daily share lost towards [constant CONFIDENCE_FLOOR], and share gained per map
## and per session worth 1.0.
const CONFIDENCE_FLOOR: float = 20.0
const CONFIDENCE_EBB: float = 0.005
const CONFIDENCE_MAP: float = 0.03
const CONFIDENCE_SESSION: Dictionary[StringName, float] = {&"scrim": 0.012, &"tactics": 0.01, &"map": 0.006, &"individual": 0.004}
## Ability points on match day: per point of confidence from [constant STEADY], per point of
## tiredness over [constant TIRED_FROM], and for playing hurt.
const STEADY: float = 60.0
const CONFIDENCE_POINTS: float = 0.06
const TIRED_FROM: float = 35.0
const TIRED_POINTS: float = 0.08
const HURT_POINTS: float = 6.0
## Daily chance of getting hurt or ill when completely fresh; it doubles about every 14 points.
const RISK: float = 0.0002
const RISK_GROWTH: float = 20.0
## What can happen: words, days out, and how much tiredness (rather than bad luck) brings it on.
const INJURIES: Array[Array] = [
	["an illness", Vector2i(2, 7), 0.0], ["eye strain", Vector2i(3, 9), 0.5], ["a sore back", Vector2i(5, 18), 0.8],
	["a wrist strain", Vector2i(8, 32), 1.0], ["burnout", Vector2i(12, 38), 2.0],
]


## What [param load] tiredness points mean for this person.
static func felt_load(load_points: float, person: Dictionary) -> float:
	return load_points * (1.0 if load_points < 0.0 else clampf(1.25 - 0.025 * int(person.get("professionalism", 10)), 0.75, 1.25))


## Tiredness after a day of [param load_points] and a night's rest. [param care]: 0..1, how well the club
## looks after its people.
static func after_day(tiredness: float, load_points: float, age: int, care: float) -> float:
	var rest := REST + REST_CARE * care + (REST_DAY_OFF if load_points <= 0.0 else 0.0) - 0.003 * maxf(age - 23, 0.0)
	return clampf((tiredness + load_points) * (1.0 - rest), 0.0, 100.0)


## Confidence after a day with [param maps] played and the given gain from sessions (see
## [constant CONFIDENCE_SESSION]).
static func confidence_after(confidence: float, maps: int, from_sessions: float) -> float:
	var gained := (100.0 - confidence) * (1.0 - pow(1.0 - CONFIDENCE_MAP, maps) + from_sessions)
	return clampf(confidence + gained - maxf(confidence - CONFIDENCE_FLOOR, 0.0) * CONFIDENCE_EBB, 0.0, 100.0)


## Ability points this condition is worth on match day (about -10..+2.5).
static func points(condition: Dictionary, today: int) -> float:
	if condition.is_empty():
		return 0.0
	return (float(condition["confidence"]) - STEADY) * CONFIDENCE_POINTS - maxf(float(condition["tiredness"]) - TIRED_FROM, 0.0) * TIRED_POINTS \
		- (HURT_POINTS if is_out(condition, today) else 0.0)


static func is_out(condition: Dictionary, today: int) -> bool:
	return not condition.is_empty() and int(condition["out_until"]) > today


## Chance that today is the day something gives.
static func injury_chance(tiredness: float, age: int, care: float) -> float:
	return RISK * exp(tiredness / RISK_GROWTH) * (1.3 - 0.6 * care) * (1.0 + 0.05 * maxf(age - 25, 0.0))


## What went wrong: {name, days}. Overwork brings strains and burnout, bad luck brings illness; people
## recover sooner where they are looked after.
static func roll_injury(tiredness: float, care: float, rng: RandomNumberGenerator) -> Dictionary:
	var strain := clampf(tiredness / 60.0, 0.0, 1.5)
	var weights: Array[float] = []
	var total := 0.0
	for kind: Array in INJURIES:
		var weight := 1.0 if is_zero_approx(float(kind[2])) else pow(strain, 1.0 + float(kind[2])) * 0.8
		weights.append(weight)
		total += weight
	var roll := rng.randf() * total
	var pick := 0
	while pick < INJURIES.size() - 1 and roll > weights[pick]:
		roll -= weights[pick]
		pick += 1
	var span: Vector2i = INJURIES[pick][1]
	return {"name": str(INJURIES[pick][0]), "days": maxi(roundi(rng.randf_range(span.x, span.y) * (1.15 - 0.35 * care)), 2)}


static func tired_word(tiredness: float) -> String:
	if tiredness >= 65.0:
		return "Exhausted"
	if tiredness >= 48.0:
		return "Tired"
	if tiredness >= 30.0:
		return "Working hard"
	return "Fresh"


static func confidence_word(confidence: float) -> String:
	if confidence >= 78.0:
		return "Very high"
	if confidence >= 65.0:
		return "High"
	if confidence >= 50.0:
		return "Steady"
	if confidence >= 35.0:
		return "Low"
	return "Very low"
