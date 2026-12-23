class_name MatchSetup
extends RefCounted
## Everything a match runner (FPS runtime, simulator or stub) needs to play one fixture.
##
## This is the only career data that crosses into a match. It is plain data and serialises
## to a versioned Dictionary so it can travel over the network or into a file.

const FORMAT: String = "f2f.match_setup"
## v2 adds team lineups; v3 adds team colours, v4 how each team plays, v5 the length of
## overtime (older ones still load, with the runtime's colours, a balanced style and the usual overtime).
const FORMAT_VERSION: int = 5
const OLDEST_VERSION: int = 2

var fixture_id: String = ""
var competition: String = ""
var home_team_id: String = ""
var home_team_name: String = ""
var away_team_id: String = ""
var away_team_name: String = ""
## "MR" value: max regulation rounds per half. MR10 = first to 11 of 20 regulation rounds.
var max_rounds: int = 10
## Rounds in a half of overtime.
var overtime_rounds: int = 3
var map_id: String = ""
## Lineups (optional; empty = the runtime fills teams itself). Each entry:
## {player_id, name, role, is_human, abilities: {ability: 1–100},
## condition: ability points for the form they are in that day}. Abilities are AI players'
## simulated values and only ever drive bots; human entries carry none.
var home_lineup: Array[Dictionary] = []
var away_lineup: Array[Dictionary] = []
## Team colours as "#rrggbb" ("" = the runtime's default for that side). Players' uniforms take
## them (character models' team-colour channels); the career fills them from the organisations.
var home_colour: String = ""
var away_colour: String = ""
## How each team plays, {"pace", "daring", "structure"} of 0-100 ({} = balanced). Drives bots only.
var home_style: Dictionary = {}
var away_style: Dictionary = {}


## Rounds needed to win in regulation.
func rounds_to_win() -> int:
	return max_rounds + 1


static func from_fixture(fixture: Dictionary) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.fixture_id = str(fixture.get("fixture_id", fixture.get("id", "")))
	setup.competition = str(fixture.get("competition", ""))
	setup.home_team_id = str(fixture.get("home_team_id", ""))
	setup.home_team_name = str(fixture.get("home_team_name", ""))
	setup.away_team_id = str(fixture.get("away_team_id", ""))
	setup.away_team_name = str(fixture.get("away_team_name", ""))
	setup.max_rounds = int(fixture.get("max_rounds", 10))
	setup.overtime_rounds = maxi(int(fixture.get("overtime_rounds", 3)), 1)
	setup.map_id = str(fixture.get("map_id", ""))
	setup.home_lineup = _lineup_from(fixture.get("home_lineup", []))
	setup.away_lineup = _lineup_from(fixture.get("away_lineup", []))
	setup.home_colour = _colour_text(str(fixture.get("home_colour", "")))
	setup.away_colour = _colour_text(str(fixture.get("away_colour", "")))
	setup.home_style = _style_from(fixture.get("home_style", {}))
	setup.away_style = _style_from(fixture.get("away_style", {}))
	return setup


static func from_dict(data: Dictionary) -> MatchSetup:
	var version := int(data.get("format_version", 0)) if data.get("format_version") is int or data.get("format_version") is float else 0
	if data.get("format") != FORMAT or version < OLDEST_VERSION or version > FORMAT_VERSION:
		return null
	return from_fixture(data)


static func _style_from(value: Variant) -> Dictionary:
	return (value as Dictionary).duplicate() if value is Dictionary else {}


func style(team_index: int) -> Dictionary:
	return home_style if team_index == 0 else away_style


func lineup(team_index: int) -> Array[Dictionary]:
	return home_lineup if team_index == 0 else away_lineup


## A team's colour, or [param fallback] when the setup does not give one.
func team_colour(team_index: int, fallback: Color) -> Color:
	var text := home_colour if team_index == 0 else away_colour
	return Color.from_string(text, fallback) if not text.is_empty() else fallback


static func _colour_text(text: String) -> String:
	return "#" + Color.html(text).to_html(false) if not text.is_empty() and Color.html_is_valid(text) else ""


static func _lineup_from(value: Variant) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if value is Array:
		for entry: Variant in value:
			if entry is Dictionary:
				list.append((entry as Dictionary).duplicate(true))
	return list


func to_dict() -> Dictionary:
	return {
		"format": FORMAT,
		"format_version": FORMAT_VERSION,
		"fixture_id": fixture_id,
		"competition": competition,
		"home_team_id": home_team_id,
		"home_team_name": home_team_name,
		"away_team_id": away_team_id,
		"away_team_name": away_team_name,
		"max_rounds": max_rounds,
		"overtime_rounds": overtime_rounds,
		"map_id": map_id,
		"home_lineup": home_lineup.duplicate(true),
		"away_lineup": away_lineup.duplicate(true),
		"home_colour": home_colour,
		"away_colour": away_colour,
		"home_style": home_style.duplicate(),
		"away_style": away_style.duplicate(),
	}
