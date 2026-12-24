class_name CompetitionStore
extends RefCounted
## What competitions need beyond their seasons, fixtures and records: how they are played (columns of
## `competition`), which competitions lead into which, the world ranking, and map vetoes.
## Reached as [member CareerRepository.circuit].

## Shared by world databases and saves: format, calendar, venue and prize pool of a competition, and
## the places one competition gives in another.
const DEFINITION: PackedStringArray = [
	"ALTER TABLE competition ADD COLUMN format TEXT NOT NULL DEFAULT 'standard' CHECK (format IN ('standard', 'playoffs', 'groups'));",
	"ALTER TABLE competition ADD COLUMN start_day INTEGER NOT NULL DEFAULT 1 CHECK (start_day BETWEEN 1 AND 28);",
	"ALTER TABLE competition ADD COLUMN round_days INTEGER NOT NULL DEFAULT 7 CHECK (round_days BETWEEN 2 AND 28);",
	"ALTER TABLE competition ADD COLUMN at_venue INTEGER NOT NULL DEFAULT 0 CHECK (at_venue IN (0, 1));",
	"ALTER TABLE competition ADD COLUMN prize_pool INTEGER NOT NULL DEFAULT 0 CHECK (prize_pool >= 0);",
	"""CREATE TABLE competition_place (
		from_id TEXT NOT NULL REFERENCES competition(id) ON DELETE CASCADE,
		to_id TEXT NOT NULL REFERENCES competition(id) ON DELETE CASCADE,
		places INTEGER NOT NULL CHECK (places BETWEEN 1 AND 32),
		PRIMARY KEY (from_id, to_id),
		CHECK (from_id <> to_id)
	) WITHOUT ROWID;""",
]

## Shared by world databases and saves too: Swiss stages, double elimination and the ladder, how long series and
## maps are. (A CHECK cannot be widened in place, so the format moves to a new column.)
const RULES: PackedStringArray = [
	"""ALTER TABLE competition ADD COLUMN play TEXT NOT NULL DEFAULT 'standard'
		CHECK (play IN ('standard', 'playoffs', 'groups', 'double_groups', 'swiss', 'double', 'ladder'));""",
	"UPDATE competition SET play = format;",
	"ALTER TABLE competition DROP COLUMN format;",
	"ALTER TABLE competition RENAME COLUMN play TO format;",
	"ALTER TABLE competition ADD COLUMN opening_length INTEGER NOT NULL DEFAULT 3 CHECK (opening_length IN (1, 3, 5));",
	"ALTER TABLE competition ADD COLUMN series_length INTEGER NOT NULL DEFAULT 3 CHECK (series_length IN (1, 3, 5));",
	"ALTER TABLE competition ADD COLUMN final_length INTEGER NOT NULL DEFAULT 3 CHECK (final_length IN (1, 3, 5));",
	"ALTER TABLE competition ADD COLUMN half_rounds INTEGER NOT NULL DEFAULT 8 CHECK (half_rounds BETWEEN 3 AND 15);",
	"ALTER TABLE competition ADD COLUMN overtime_rounds INTEGER NOT NULL DEFAULT 3 CHECK (overtime_rounds BETWEEN 1 AND 6);",
	"UPDATE competition SET final_length = 5 WHERE at_venue = 1 AND tier <= 2;",
]

const TABLES: PackedStringArray = [
	"ALTER TABLE league_fixture ADD COLUMN series_length INTEGER CHECK (series_length IN (1, 3, 5));",
	"ALTER TABLE league_fixture ADD COLUMN venue_id TEXT REFERENCES venue(id);",
	"DROP INDEX league_fixture_pair;",
	"""CREATE UNIQUE INDEX league_fixture_pair ON league_fixture(competition_id, season_year, round_number,
		MIN(home_id, away_id), MAX(home_id, away_id));""",
	"CREATE INDEX league_fixture_by_day ON league_fixture(scheduled_day);",
	"""CREATE TABLE world_ranking (
		organisation_id TEXT PRIMARY KEY REFERENCES organisation(id) ON DELETE CASCADE,
		position INTEGER NOT NULL,
		points INTEGER NOT NULL,
		day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"""CREATE TABLE ranking_history (
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		position INTEGER NOT NULL,
		points INTEGER NOT NULL,
		PRIMARY KEY (organisation_id, day)
	) WITHOUT ROWID;""",
	"""CREATE TABLE series_veto (
		league_fixture_id INTEGER PRIMARY KEY REFERENCES league_fixture(id) ON DELETE CASCADE,
		steps_json TEXT NOT NULL
	);""",
]

const _SEASON: String = """SELECT s.competition_id, s.season_year, s.start_day, s.best_of, c.name, c.kind, c.format, c.tier, c.region_id,
	c.round_days, c.at_venue, c.prize_pool, c.opening_length, c.series_length, c.final_length FROM league_season s JOIN competition c ON c.id = s.competition_id"""

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


# --- Places ----------------------------------------------------------------------------------

## Competitions that give places in [param competition_id]: from_id, name, start_month, start_day, places.
func places_into(competition_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT p.from_id, p.places, c.name, c.start_month, c.start_day FROM competition_place p
		JOIN competition c ON c.id = p.from_id WHERE p.to_id = ? ORDER BY c.tier, c.start_month, c.start_day, c.id;""", [competition_id])


## Competitions [param competition_id] gives places in: to_id, name, places.
func places_from(competition_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT p.to_id, p.places, c.name FROM competition_place p JOIN competition c ON c.id = p.to_id
		WHERE p.from_id = ? ORDER BY c.tier, c.name;""", [competition_id])


## How the maps of a series are played: (rounds in a half, rounds in a half of overtime).
func map_rules(league_fixture_id: int) -> Vector2i:
	var row := db.row("""SELECT c.half_rounds, c.overtime_rounds FROM league_fixture f JOIN competition c ON c.id = f.competition_id
		WHERE f.id = ?;""", [league_fixture_id])
	return Vector2i(int(row["half_rounds"]), int(row["overtime_rounds"])) if not row.is_empty() \
		else Vector2i(MatchEngine.HALF_ROUNDS, MatchEngine.OVERTIME_ROUNDS)


func insert_place(row: Dictionary) -> bool:
	return db.execute("INSERT INTO competition_place VALUES (?, ?, ?);", [row["from_id"], row["to_id"], int(row["places"])])


# --- Seasons ---------------------------------------------------------------------------------

## A season with everything about how it is played, or {}.
func season(competition_id: String, year: int) -> Dictionary:
	return db.row(_SEASON + " WHERE s.competition_id = ? AND s.season_year = ?;", [competition_id, year])


## Unfinished seasons with nothing left to play: their next round can be drawn, or they are over.
func seasons_to_advance() -> Array[Dictionary]:
	return db.rows(_SEASON + """ WHERE NOT EXISTS (SELECT 1 FROM league_record r WHERE r.competition_id = s.competition_id
			AND r.season_year = s.season_year)
		AND NOT EXISTS (SELECT 1 FROM league_fixture f WHERE f.competition_id = s.competition_id
			AND f.season_year = s.season_year AND f.home_maps IS NULL)
		ORDER BY c.tier, s.start_day, s.competition_id;""")


## Organisations already entered in a league that starts within [param days] of [param start_day].
func in_a_league(start_day: int, days: int) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("""SELECT DISTINCT e.organisation_id FROM league_entrant e
			JOIN league_season s ON s.competition_id = e.competition_id AND s.season_year = e.season_year
			JOIN competition c ON c.id = e.competition_id WHERE c.kind = 'league' AND s.start_day BETWEEN ? AND ?;""",
			[start_day - days, start_day + days]):
		found[str(row["organisation_id"])] = true
	return found


## Who already plays when: {"org|day": true} for series from [param from_day] to [param to_day].
func match_days(from_day: int, to_day: int) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("SELECT home_id, away_id, scheduled_day FROM league_fixture WHERE scheduled_day BETWEEN ? AND ?;",
			[from_day, to_day]):
		found["%s|%d" % [row["home_id"], int(row["scheduled_day"])]] = true
		found["%s|%d" % [row["away_id"], int(row["scheduled_day"])]] = true
	return found


## Teams whose first series at an event's venue is on [param day]: organisation_id, competition_name,
## venue_name, city_name, venue_nation and home_nation.
func arrivals(day: int) -> Array[Dictionary]:
	return db.rows("""SELECT x.organisation_id, c.name AS competition_name, v.name AS venue_name, t.name AS city_name,
			t.nation_id AS venue_nation, h.nation_id AS home_nation
		FROM (SELECT competition_id, season_year, venue_id, organisation_id, MIN(scheduled_day) AS first_day FROM (
				SELECT competition_id, season_year, venue_id, home_id AS organisation_id, scheduled_day FROM league_fixture
					WHERE venue_id IS NOT NULL AND scheduled_day > ? - 60
				UNION ALL SELECT competition_id, season_year, venue_id, away_id, scheduled_day FROM league_fixture
					WHERE venue_id IS NOT NULL AND scheduled_day > ? - 60)
			GROUP BY competition_id, season_year, venue_id, organisation_id) x
		JOIN competition c ON c.id = x.competition_id JOIN venue v ON v.id = x.venue_id JOIN city t ON t.id = v.city_id
		JOIN club b ON b.organisation_id = x.organisation_id JOIN city h ON h.id = b.city_id
		WHERE x.first_day = ? ORDER BY x.organisation_id;""", [day, day, day])


# --- World ranking ---------------------------------------------------------------------------

## Every ranked organisation, best first: organisation_id, name, tier, region_id, position, points, day.
func ranking() -> Array[Dictionary]:
	return db.rows("""SELECT w.*, o.name, o.tier, o.region_id FROM world_ranking w JOIN organisation o ON o.id = w.organisation_id
		WHERE o.active = 1 ORDER BY w.position;""")


## An organisation's place in the world (0 = unranked).
func position_of(org_id: String) -> int:
	return int(db.scalar("SELECT position FROM world_ranking WHERE organisation_id = ?;", [org_id], 0))


func ranked_on() -> int:
	return int(db.scalar("SELECT COALESCE(MAX(day), -1) FROM world_ranking;", [], -1))


## Where everyone stood at the last ranking on or before [param day]: {org_id: position}.
func positions_at(day: int) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("""SELECT organisation_id, position FROM ranking_history
			WHERE day = (SELECT MAX(day) FROM ranking_history WHERE day <= ?);""", [day]):
		found[str(row["organisation_id"])] = int(row["position"])
	return found


## An organisation's rankings since [param since_day], oldest first: day, position, points.
func ranking_history(org_id: String, since_day: int) -> Array[Dictionary]:
	return db.rows("SELECT day, position, points FROM ranking_history WHERE organisation_id = ? AND day >= ? ORDER BY day;",
		[org_id, since_day])


## Replaces the ranking. [param rows]: {organisation_id, points}, best first.
func set_ranking(rows: Array[Dictionary], day: int) -> bool:
	if not db.execute("DELETE FROM world_ranking;"):
		return false
	for index: int in rows.size():
		var values: Array = [rows[index]["organisation_id"], index + 1, int(rows[index]["points"]), day]
		if not db.execute("INSERT INTO world_ranking (organisation_id, position, points, day) VALUES (?, ?, ?, ?);", values) \
				or not db.execute("INSERT OR REPLACE INTO ranking_history (organisation_id, position, points, day) VALUES (?, ?, ?, ?);", values):
			return false
	return true


## Decided series since [param since_day]: home_id, away_id, home_maps, away_maps, scheduled_day, tier, at_venue.
func results_since(since_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT f.home_id, f.away_id, f.home_maps, f.away_maps, f.scheduled_day, c.tier, f.venue_id IS NOT NULL AS at_venue
		FROM league_fixture f JOIN competition c ON c.id = f.competition_id
		WHERE f.home_maps IS NOT NULL AND f.scheduled_day >= ? ORDER BY f.id;""", [since_day])


## Prize money won since [param since_day]: organisation_id, prize, completed_day.
func prizes_since(since_day: int) -> Array[Dictionary]:
	return db.rows("SELECT organisation_id, prize, completed_day FROM league_record WHERE completed_day >= ? AND prize > 0;", [since_day])


# --- Map veto --------------------------------------------------------------------------------

## The veto of a series ([] when there was nothing to choose): side (0 home, 1 away, -1 neither), action, map_id.
func veto(league_fixture_id: int) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var text := str(db.scalar("SELECT steps_json FROM series_veto WHERE league_fixture_id = ?;", [league_fixture_id], ""))
	if not text.is_empty():
		steps.assign(JSON.parse_string(text) as Array)
	return steps


## The vetoes of series played from [param since] until before [param day], each as its steps.
func vetoes_between(since: int, day: int) -> Array[Array]:
	var found: Array[Array] = []
	for row: Dictionary in db.rows("SELECT v.steps_json FROM league_fixture f JOIN series_veto v ON v.league_fixture_id = f.id WHERE f.scheduled_day >= ? AND f.scheduled_day < ?;", [since, day]):
		found.append(JSON.parse_string(str(row["steps_json"])) as Array)
	return found


func store_veto(league_fixture_id: int, steps: Array[Dictionary]) -> bool:
	return db.execute("INSERT OR REPLACE INTO series_veto VALUES (?, ?);", [league_fixture_id, JSON.stringify(steps)])
