class_name TeamSessions
extends RefCounted
## What teams do between matches, and what a session is worth. There is no fixed gain per session:
## it depends on who leads it, what the club has to train with, how the squad works and gets on, and
## how fresh each player still is. Pure rules; [TeamPlanner] arranges the week, [TeamWeeks] runs it.

const INDIVIDUAL: StringName = &"individual"
const TACTICS: StringName = &"tactics"
const MAP: StringName = &"map"
const SCRIM: StringName = &"scrim"
const REVIEW: StringName = &"review"
const RECOVERY: StringName = &"recovery"
## Not a session: the days a player missed, kept with their practice.
const OUT: StringName = &"out"

const ACTIVITIES: Array[StringName] = [INDIVIDUAL, TACTICS, MAP, SCRIM, REVIEW, RECOVERY]
const NAMES: Dictionary[StringName, String] = {
	INDIVIDUAL: "Individual practice", TACTICS: "Tactics", MAP: "Map practice", SCRIM: "Scrim",
	REVIEW: "Opponent study", RECOVERY: "Recovery",
}
const SUMMARIES: Dictionary[StringName, String] = {
	INDIVIDUAL: "Aim, movement and mechanics", TACTICS: "Learning the team's system", MAP: "Positions, timings and utility",
	SCRIM: "A practice match against another team", REVIEW: "Watching the next opponent's matches",
	RECOVERY: "Exercise, sleep and time off the screen",
}
## Which abilities a session trains.
const TEACHES: Dictionary[StringName, Array] = {
	INDIVIDUAL: [&"aim", &"reaction", &"spray_control", &"crosshair_placement", &"movement", &"consistency"],
	TACTICS: [&"teamwork", &"communication", &"leadership", &"positioning", &"game_sense"],
	MAP: [&"utility", &"positioning", &"game_sense", &"crosshair_placement"],
	SCRIM: [&"teamwork", &"communication", &"composure", &"utility", &"consistency"],
	REVIEW: [&"game_sense", &"leadership"],
}
## How much of a session goes into the players' own development (the rest serves the next match).
const DEVELOPS: Dictionary[StringName, float] = {INDIVIDUAL: 1.0, TACTICS: 0.7, MAP: 0.7, SCRIM: 1.1, REVIEW: 0.4}
## What a session takes out of a player, in tiredness points.
const LOAD: Dictionary[StringName, float] = {INDIVIDUAL: 5.0, TACTICS: 4.0, MAP: 4.0, SCRIM: 7.0, REVIEW: 2.0, RECOVERY: -5.0}
## The staff abilities that make a session good, and the facility it uses.
const LED_BY: Dictionary[StringName, Array] = {
	INDIVIDUAL: [&"mechanics", &"development"], TACTICS: [&"tactics"], MAP: [&"tactics", &"analysis"],
	SCRIM: [&"tactics", &"motivation"], REVIEW: [&"analysis"], RECOVERY: [&"wellbeing"],
}
const FACILITY: Dictionary[StringName, String] = {INDIVIDUAL: "training_level", TACTICS: "training_level", MAP: "analysis_level",
	SCRIM: "training_level", REVIEW: "analysis_level", RECOVERY: "wellbeing_level"}
## What a squad without anyone to lead a session manages by itself.
const UNLED: float = 30.0
## Share of the way to full a session worth 1.0 takes the players' knowledge.
const LEARN_SYSTEM: Dictionary[StringName, float] = {TACTICS: 0.07, SCRIM: 0.03, MAP: 0.015}
const LEARN_MAP: Dictionary[StringName, float] = {MAP: 0.09, SCRIM: 0.04}
## A substitute watches part of every scrim.
const BENCH_SHARE: float = 0.5


static func activity_name(activity: StringName) -> String:
	return NAMES.get(activity, String(activity).capitalize())


## The best anyone in [param staff] ({ability: value} each) can lead [param activity] (1-100).
static func leader(activity: StringName, staff: Array) -> float:
	var best := UNLED
	for values: Dictionary in staff:
		var total := 0.0
		for ability: StringName in LED_BY[activity]:
			total += int(values.get(ability, 0))
		best = maxf(best, total / LED_BY[activity].size())
	return best


## What a session is worth to the squad (about 0.4..1.5; 1 is a good session at a well-run club).
## [param led]: 1-100, [param facility]: 1-20, [param work]: average professionalism of the squad
## (1-20), [param bond]: how they get on (-100..100).
static func quality(led: float, facility: int, work: float, bond: float) -> float:
	return (0.45 + 0.75 * led / 100.0) * (0.8 + 0.02 * facility) * clampf(0.6 + 0.04 * work, 0.65, 1.3) * (1.0 + clampf(bond, -100.0, 100.0) / 300.0)


## The share of a session a player takes in, given how tired they are (1 down to 0.45).
static func freshness(tiredness: float) -> float:
	return 1.0 - 0.55 * clampf((tiredness - 40.0) / 60.0, 0.0, 1.0)


## A word for how a session went, for its team.
static func quality_word(value: float) -> String:
	if value >= 1.15:
		return "Excellent"
	if value >= 0.95:
		return "Good"
	if value >= 0.75:
		return "Decent"
	return "Poor"
