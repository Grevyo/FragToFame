class_name TeamStyle
extends RefCounted
## How a team plays, in three parts of 0-100: how fast (pace), how much it risks (daring) and how much
## is rehearsed rather than left to the players (structure). A manager brings an idea of the game; how
## far they bend it to the squad depends on how well they read players. Matches follow the style
## ([RoundPlanner], [SimEconomy]), and players it suits play it better. Pure rules.

const PACE: StringName = &"pace"
const DARING: StringName = &"daring"
const STRUCTURE: StringName = &"structure"
const PARTS: Array[StringName] = [PACE, DARING, STRUCTURE]
const NEUTRAL: float = 50.0
const NAMES: Dictionary[StringName, String] = {PACE: "Pace", DARING: "Risk", STRUCTURE: "Structure"}
## Words from low to high.
const WORDS: Dictionary[StringName, Array] = {
	PACE: ["Slow and patient", "Measured", "Balanced", "Quick", "Very fast"],
	DARING: ["Safety first", "Careful", "Balanced", "Bold", "All or nothing"],
	STRUCTURE: ["Free to improvise", "Loose", "Balanced", "Well rehearsed", "Everything by the book"],
}
## How far apart a style and a squad must be, on average per part, to not suit each other at all.
const MISFIT: float = 45.0


static func neutral() -> Dictionary:
	return {PACE: NEUTRAL, DARING: NEUTRAL, STRUCTURE: NEUTRAL}


## A style from plain data (a stored row or a match setup); parts not given are neutral.
static func parse(data: Dictionary) -> Dictionary:
	var style: Dictionary = {}
	for part: StringName in PARTS:
		style[part] = clampf(float(data.get(String(part), NEUTRAL)), 0.0, 100.0)
	return style


## The way [param manager] would play with nobody in particular (their 1-20 ideas).
static func idea(manager: Dictionary) -> Dictionary:
	var style: Dictionary = {}
	for part: StringName in PARTS:
		style[part] = clampf((float(manager.get(part, 10.5)) - 0.5) * 5.0, 0.0, 100.0)
	return style


## What comes naturally to a squad: [param players] is [{skills: {ability: 1-100}, traits: {id: strength}}].
static func nature(players: Array[Dictionary]) -> Dictionary:
	if players.is_empty():
		return neutral()
	var totals := neutral()
	for player: Dictionary in players:
		var skills: Dictionary = player["skills"]
		var traits: Dictionary = player["traits"]
		var usual := 0.0
		for key: Variant in skills:
			usual += float(skills[key])
		usual /= maxi(skills.size(), 1)
		var above := func(keys: Array[StringName]) -> float:
			var total := 0.0
			for key: StringName in keys:
				total += float(skills.get(key, usual))
			return total / keys.size() - usual
		var has := func(plus: Array[StringName], minus: Array[StringName]) -> float:
			var total := 0.0
			for key: StringName in plus:
				total += int(traits.get(key, 0))
			for key: StringName in minus:
				total -= int(traits.get(key, 0))
			return total
		totals[PACE] += (1.6 * float(above.call([&"reaction", &"movement"] as Array[StringName]))
			+ 12.0 * float(has.call([&"tr_aggressive"] as Array[StringName], [&"tr_passive"] as Array[StringName]))) / players.size()
		totals[DARING] += (1.2 * float(above.call([&"composure", &"aim"] as Array[StringName]))
			+ 12.0 * float(has.call([&"tr_risk_taker", &"tr_clutch_player"] as Array[StringName], [&"tr_cautious", &"tr_pressure_prone"] as Array[StringName]))) / players.size()
		totals[STRUCTURE] += (1.6 * float(above.call([&"utility", &"teamwork", &"communication"] as Array[StringName]))
			+ 10.0 * float(has.call([&"tr_team_player", &"tr_utility_expert"] as Array[StringName], [&"tr_lone_wolf", &"tr_adaptable"] as Array[StringName]))) / players.size()
	for part: StringName in PARTS:
		totals[part] = clampf(totals[part], 0.0, 100.0)
	return totals


## The style [param manager] settles on for a squad: a good tactician bends their idea to the players.
static func choose(manager: Dictionary, squad: Dictionary) -> Dictionary:
	var bend := clampf(float(manager.get(&"tactics", 50)) / 100.0 - 0.15, 0.1, 0.8)
	var own := idea(manager)
	var style: Dictionary = {}
	for part: StringName in PARTS:
		style[part] = lerpf(own[part], squad[part], bend)
	return style


## Average difference between two styles, 0-100.
static func distance(a: Dictionary, b: Dictionary) -> float:
	var total := 0.0
	for part: StringName in PARTS:
		total += absf(float(a[part]) - float(b[part]))
	return total / PARTS.size()


## How well a style suits a squad's nature, 0..1.
static func suits(style: Dictionary, squad: Dictionary) -> float:
	return clampf(1.0 - distance(style, squad) / MISFIT, 0.0, 1.0)


static func word(part: StringName, value: float) -> String:
	return str(WORDS[part][clampi(floori(value / 20.0), 0, 4)])


## One line about a style: what stands out ("Quick, well rehearsed").
static func describe(style: Dictionary) -> String:
	var parts: PackedStringArray = []
	for part: StringName in PARTS:
		if absf(float(style[part]) - NEUTRAL) >= 10.0:
			parts.append(word(part, float(style[part])).to_lower())
	if parts.is_empty():
		return "Balanced"
	var text := ", ".join(parts)
	return text.left(1).to_upper() + text.substr(1)


## "Suits the players well"… for a suitability of 0..1.
static func suits_word(value: float) -> String:
	if value >= 0.75:
		return "Suits these players very well"
	if value >= 0.55:
		return "Suits these players"
	if value >= 0.35:
		return "Not every player is at home in it"
	return "Asks these players to be something they are not"


## How strongly a part of the style pulls a choice: 0.5 at 0, 1 at the middle, 2 at 100.
static func pull(value: float) -> float:
	return pow(2.0, (value - NEUTRAL) / NEUTRAL)
