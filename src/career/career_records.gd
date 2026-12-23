class_name CareerRecords
extends RefCounted
## Typed records returned by [CareerRepository]. Plain data, no storage knowledge.


class PlayerRecord extends RefCounted:
	var id: String = ""
	var first_name: String = ""
	var last_name: String = ""
	var nickname: String = ""
	var nation_id: String = ""
	var birth_day: int = 0
	var preferred_role: StringName = &"rifler"
	var is_human: bool = false
	var status: String = "active"
	var created_day: int = 0

	## "Rowan "Sable" Hartley"
	func display_name() -> String:
		return "%s \"%s\" %s" % [first_name, nickname, last_name]

	func age(today: int) -> int:
		return GameDate.age(birth_day, today)

	static func from_row(row: Dictionary) -> PlayerRecord:
		var p := PlayerRecord.new()
		p.id = str(row["id"])
		p.first_name = str(row["first_name"])
		p.last_name = str(row["last_name"])
		p.nickname = str(row["nickname"])
		p.nation_id = str(row["nation_id"])
		p.birth_day = int(row["birth_day"])
		p.preferred_role = StringName(str(row["preferred_role"]))
		p.is_human = int(row["is_human"]) == 1
		p.status = str(row["status"])
		p.created_day = int(row["created_day"])
		return p


class OrganisationRecord extends RefCounted:
	var id: String = ""
	var name: String = ""
	var short_name: String = ""
	var region_id: String = ""
	var tier: int = 4
	var founded_day: int = 0
	var colour: String = "888888"
	var active: bool = true

	static func from_row(row: Dictionary) -> OrganisationRecord:
		var o := OrganisationRecord.new()
		o.id = str(row["id"])
		o.name = str(row["name"])
		o.short_name = str(row["short_name"])
		o.region_id = str(row["region_id"])
		o.tier = int(row["tier"])
		o.founded_day = int(row["founded_day"])
		o.colour = str(row["colour"])
		o.active = int(row["active"]) == 1
		return o


class ContractRecord extends RefCounted:
	var id: String = ""
	var player_id: String = ""
	var organisation_id: String = ""
	var role: StringName = &"rifler"
	var is_substitute: bool = false
	var monthly_salary: int = 0
	var start_day: int = 0
	var end_day: int = 0
	var status: String = "active"

	static func from_row(row: Dictionary) -> ContractRecord:
		var c := ContractRecord.new()
		c.id = str(row["id"])
		c.player_id = str(row["player_id"])
		c.organisation_id = str(row["organisation_id"])
		c.role = StringName(str(row["role"]))
		c.is_substitute = int(row["is_substitute"]) == 1
		c.monthly_salary = int(row["monthly_salary"])
		c.start_day = int(row["start_day"])
		c.end_day = int(row["end_day"])
		c.status = str(row["status"])
		return c


## A competition definition (league or cup). [member region_id]: a region, a wider area
## ([constant CareerCatalog.AREAS]) or "" for the whole world.
## The fixed definition stays separate from the published league seasons.
class CompetitionRecord extends RefCounted:
	var id: String = ""
	var name: String = ""
	var short_name: String = ""
	var kind: String = "league"
	var region_id: String = ""
	var tier: int = 1
	var team_count: int = 8
	var start_month: int = 1
	## Day of the month the season starts on.
	var start_day: int = 1
	## How it is played ([CompetitionStages]): a league is "standard" or "playoffs", a cup also "groups",
	## "double_groups", "swiss" or "double".
	var format: String = CompetitionStages.STANDARD
	var round_days: int = 7
	## Played at the host venue: all of a cup, the playoffs of a league.
	var at_venue: bool = false
	## Prize pool (0 = the tier's usual one).
	var prize_pool: int = 0
	## Best of 1, 3 or 5: before the knockout (a league's season, groups, Swiss), in the knockout, and the final.
	var opening_length: int = 3
	var series_length: int = 3
	var final_length: int = 3
	## Rounds in a half, and in a half of overtime.
	var half_rounds: int = MatchEngine.HALF_ROUNDS
	var overtime_rounds: int = MatchEngine.OVERTIME_ROUNDS

	func is_international() -> bool:
		return region_id.is_empty()

	static func from_row(row: Dictionary) -> CompetitionRecord:
		var c := CompetitionRecord.new()
		c.id = str(row["id"])
		c.name = str(row["name"])
		c.short_name = str(row["short_name"])
		c.kind = str(row["kind"])
		c.region_id = str(row["region_id"]) if row["region_id"] != null else ""
		c.tier = int(row["tier"])
		c.team_count = int(row["team_count"])
		c.start_month = int(row["start_month"])
		c.start_day = int(row.get("start_day", 1))
		c.format = str(row.get("format", CompetitionStages.STANDARD))
		c.round_days = int(row.get("round_days", 7))
		c.at_venue = int(row.get("at_venue", 0)) == 1
		c.prize_pool = int(row.get("prize_pool", 0))
		c.opening_length = int(row.get("opening_length", 3))
		c.series_length = int(row.get("series_length", 3))
		c.final_length = int(row.get("final_length", 5 if c.at_venue and c.tier <= 2 else 3))
		c.half_rounds = int(row.get("half_rounds", MatchEngine.HALF_ROUNDS))
		c.overtime_rounds = int(row.get("overtime_rounds", MatchEngine.OVERTIME_ROUNDS))
		return c
