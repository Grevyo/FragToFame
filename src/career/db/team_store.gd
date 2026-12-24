class_name TeamStore
extends RefCounted
## Teams at work: each organisation's weeks and sessions, and what they leave on the players: how
## tired and how confident they are, how well they know their team's system and the maps, what they
## practised since the last monthly review, and who is out. Reached as [member CareerRepository.team].

## Knowledge of a map or a system someone has before they have worked on it (0-100).
const UNKNOWN: float = 25.0

const TABLES: PackedStringArray = [
	"""CREATE TABLE team_week (
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		start_day INTEGER NOT NULL,
		kind TEXT NOT NULL,
		reason TEXT NOT NULL,
		bond REAL NOT NULL,
		PRIMARY KEY (organisation_id, start_day)
	) WITHOUT ROWID;""",
	"""CREATE TABLE team_session (
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		slot INTEGER NOT NULL CHECK (slot IN (0, 1)),
		activity TEXT NOT NULL,
		map_id TEXT NOT NULL DEFAULT '',
		partner_id TEXT REFERENCES organisation(id),
		quality REAL,
		score_for INTEGER,
		score_against INTEGER,
		played INTEGER NOT NULL DEFAULT 0 CHECK (played IN (0, 1)),
		note TEXT NOT NULL DEFAULT '',
		PRIMARY KEY (organisation_id, day, slot)
	) WITHOUT ROWID;""",
	"CREATE INDEX team_session_by_day ON team_session(day);",
	"""CREATE TABLE player_condition (
		player_id TEXT PRIMARY KEY REFERENCES player(id) ON DELETE CASCADE,
		tiredness REAL NOT NULL CHECK (tiredness BETWEEN 0 AND 100),
		confidence REAL NOT NULL CHECK (confidence BETWEEN 0 AND 100),
		understanding REAL NOT NULL CHECK (understanding BETWEEN 0 AND 100),
		organisation_id TEXT NOT NULL DEFAULT '',
		injury TEXT NOT NULL DEFAULT '',
		out_until INTEGER NOT NULL DEFAULT 0
	) WITHOUT ROWID;""",
	"""CREATE TABLE player_map (
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		map_id TEXT NOT NULL,
		knowledge REAL NOT NULL CHECK (knowledge BETWEEN 0 AND 100),
		PRIMARY KEY (player_id, map_id)
	) WITHOUT ROWID;""",
	"""CREATE TABLE player_practice (
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		activity TEXT NOT NULL,
		worth REAL NOT NULL,
		PRIMARY KEY (player_id, activity)
	) WITHOUT ROWID;""",
]

## What a human manager has single players work on, and whom they learn from ([DevelopmentPlans]).
const PLANS: PackedStringArray = [
	"""CREATE TABLE development_plan (
		player_id TEXT PRIMARY KEY REFERENCES player(id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		focus TEXT NOT NULL DEFAULT '',
		mentor_id TEXT REFERENCES player(id) ON DELETE SET NULL,
		since_day INTEGER NOT NULL,
		progress REAL NOT NULL DEFAULT 0,
		lesson_day INTEGER NOT NULL DEFAULT -1000
	) WITHOUT ROWID;""",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


# --- Weeks and sessions ----------------------------------------------------------------------

func week(org_id: String, start_day: int) -> Dictionary:
	return db.row("SELECT * FROM team_week WHERE organisation_id = ? AND start_day = ?;", [org_id, start_day])


## Organisations with a plan for the week starting [param start_day]: {org_id: week row}.
func weeks(start_day: int) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT * FROM team_week WHERE start_day = ?;", [start_day]):
		found[str(row["organisation_id"])] = row
	return found


## The day each organisation's latest bootcamp began: {org_id: day}.
func last_bootcamps() -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("SELECT organisation_id, MAX(start_day) AS day FROM team_week WHERE kind = 'bootcamp' GROUP BY organisation_id;"):
		found[str(row["organisation_id"])] = int(row["day"])
	return found


func insert_week(org_id: String, start_day: int, kind: StringName, reason: String, bond: float) -> bool:
	return db.execute("INSERT INTO team_week VALUES (?, ?, ?, ?, ?);", [org_id, start_day, String(kind), reason, bond])


func insert_session(org_id: String, day: int, slot: int, activity: StringName, map_id: String, partner_id: String) -> bool:
	return db.execute("INSERT INTO team_session (organisation_id, day, slot, activity, map_id, partner_id) VALUES (?, ?, ?, ?, ?, ?);",
		[org_id, day, slot, String(activity), map_id, null if partner_id.is_empty() else partner_id])


## Every session on [param day] that has not taken place yet.
func open_sessions(day: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM team_session WHERE day = ? AND quality IS NULL ORDER BY organisation_id, slot;", [day])


## One organisation's sessions from [param from_day] to [param to_day], with the scrim or study
## opponent's name.
func sessions(org_id: String, from_day: int, to_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT s.*, COALESCE(o.name, '') AS partner_name FROM team_session s
		LEFT JOIN organisation o ON o.id = s.partner_id
		WHERE s.organisation_id = ? AND s.day BETWEEN ? AND ? ORDER BY s.day, s.slot;""", [org_id, from_day, to_day])


func session(org_id: String, day: int, slot: int) -> Dictionary:
	return db.row("SELECT * FROM team_session WHERE organisation_id = ? AND day = ? AND slot = ?;", [org_id, day, slot])


func delete_session(org_id: String, day: int, slot: int) -> bool:
	return db.execute("DELETE FROM team_session WHERE organisation_id = ? AND day = ? AND slot = ?;", [org_id, day, slot])


## [param org_id] loses its scrim partner and works on the map by itself.
func scrim_falls_through(org_id: String, partner_id: String, day: int, slot: int) -> bool:
	return db.execute("""UPDATE team_session SET activity = 'map', partner_id = NULL WHERE organisation_id = ? AND partner_id = ?
		AND day = ? AND slot = ? AND activity = 'scrim';""", [org_id, partner_id, day, slot])


func finish_session(session: Dictionary, quality: float, note: String) -> bool:
	return db.execute("UPDATE team_session SET quality = ?, note = ? WHERE organisation_id = ? AND day = ? AND slot = ?;",
		[quality, note, session["organisation_id"], session["day"], session["slot"]])


## The score of a scrim (or -1 for a session without one); [param played]: the human played it.
func set_session_result(session: Dictionary, score_for: int, score_against: int, played: bool) -> bool:
	return db.execute("""UPDATE team_session SET score_for = ?, score_against = ?, played = MAX(played, ?)
		WHERE organisation_id = ? AND day = ? AND slot = ?;""", [null if score_for < 0 else score_for, null if score_against < 0 else score_against,
		1 if played else 0, session["organisation_id"], session["day"], session["slot"]])


## What [param org_id] has worked out about [param opponent_id] since [param since_day]: the worth
## of its review sessions on them.
func study_of(org_id: String, opponent_id: String, since_day: int) -> float:
	return float(db.scalar("""SELECT COALESCE(SUM(quality), 0) FROM team_session WHERE organisation_id = ? AND partner_id = ?
		AND activity = 'review' AND day >= ?;""", [org_id, opponent_id, since_day], 0.0))


## Forgets sessions and weeks from before [param day].
func prune(day: int) -> bool:
	return db.execute("DELETE FROM team_session WHERE day < ?;", [day]) \
		and db.execute("DELETE FROM team_week WHERE start_day < ? AND kind <> 'bootcamp';", [day])


## Unplayed series from [param from_day] to [param to_day]: scheduled_day, home_id, away_id.
func matches_between(from_day: int, to_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT scheduled_day, home_id, away_id FROM league_fixture
		WHERE scheduled_day BETWEEN ? AND ? AND home_maps IS NULL ORDER BY scheduled_day, id;""", [from_day, to_day])


## The day of each organisation's latest match before [param day].
func last_match_days(day: int) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("""SELECT org, MAX(day) AS day FROM (SELECT home_id AS org, scheduled_day AS day FROM league_fixture
			UNION ALL SELECT away_id, scheduled_day FROM league_fixture) WHERE day < ? GROUP BY org;""", [day]):
		found[str(row["org"])] = int(row["day"])
	return found


# --- Condition -------------------------------------------------------------------------------

## Everyone's condition by player id.
func conditions() -> Dictionary[String, Dictionary]:
	return _by_player(db.rows("SELECT * FROM player_condition;"))


## The condition of one organisation's players by player id.
func squad_conditions(org_id: String) -> Dictionary[String, Dictionary]:
	return _by_player(db.rows("""SELECT k.* FROM player_condition k JOIN contract c ON c.player_id = k.player_id
		WHERE c.organisation_id = ? AND c.status = 'active';""", [org_id]))


func condition(player_id: String) -> Dictionary:
	return db.row("SELECT * FROM player_condition WHERE player_id = ?;", [player_id])


func set_condition(player_id: String, tiredness: float, confidence: float, understanding: float, org_id: String,
		injury: String, out_until: int) -> bool:
	return db.execute("INSERT OR REPLACE INTO player_condition VALUES (?, ?, ?, ?, ?, ?, ?);", [player_id, clampf(tiredness, 0.0, 100.0),
		clampf(confidence, 0.0, 100.0), clampf(understanding, 0.0, 100.0), org_id, injury, out_until])


## Active players without a condition yet: id, organisation_id (null for free agents), is_substitute.
func players_without_condition() -> Array[Dictionary]:
	return db.rows("""SELECT p.id, c.organisation_id, COALESCE(c.is_substitute, 0) AS is_substitute FROM player p
		LEFT JOIN contract c ON c.player_id = p.id AND c.status = 'active'
		LEFT JOIN player_condition k ON k.player_id = p.id
		WHERE k.player_id IS NULL AND p.status = 'active' ORDER BY p.id;""")


## Maps each player played on [param day], in series and in the human's own matches: {id: {map_id: maps}}.
func maps_on(day: int) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("""SELECT player_id, map_id, COUNT(*) AS maps FROM sim_player_map WHERE day = ? GROUP BY player_id, map_id
			UNION ALL SELECT r.player_id, COALESCE(json_extract(f.setup_json, '$.map_id'), ''), COUNT(*) FROM career_match_rating r JOIN career_fixture f ON f.id = r.fixture_id
			WHERE f.scheduled_day = ? GROUP BY 1, 2;""", [day, day]):
		(found.get_or_add(str(row["player_id"]), {}) as Dictionary)[str(row["map_id"])] = int(row["maps"])
	return found


# --- Knowledge and practice ------------------------------------------------------------------

## Everyone's map knowledge: {player_id: {map_id: 0-100}}.
func map_knowledge() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT * FROM player_map;"):
		(found.get_or_add(str(row["player_id"]), {}) as Dictionary)[str(row["map_id"])] = float(row["knowledge"])
	return found


func set_map_knowledge(player_id: String, map_id: String, value: float) -> bool:
	return db.execute("INSERT OR REPLACE INTO player_map VALUES (?, ?, ?);", [player_id, map_id, clampf(value, 0.0, 100.0)])


## Maps nobody works on are slowly forgotten.
func fade_maps(keep: float) -> bool:
	return db.execute("UPDATE player_map SET knowledge = knowledge * ?;", [keep])


## How ready a line-up is for a map: Vector2(knows the map, knows its own system), each 0..1.
func readiness(player_ids: Array[String], map_id: String) -> Vector2:
	if player_ids.is_empty():
		return Vector2(0.5, 0.5)
	var marks: PackedStringArray = []
	marks.resize(player_ids.size())
	marks.fill("?")
	var parameters: Array = [UNKNOWN, UNKNOWN, map_id]
	parameters.append_array(player_ids)
	var row := db.row("""SELECT AVG(COALESCE(m.knowledge, ?)) AS map, AVG(COALESCE(k.understanding, ?)) AS system FROM player p
		LEFT JOIN player_map m ON m.player_id = p.id AND m.map_id = ? LEFT JOIN player_condition k ON k.player_id = p.id
		WHERE p.id IN (%s);""" % ", ".join(marks), parameters)
	if row.is_empty() or row["map"] == null:
		return Vector2(0.5, 0.5)
	return Vector2(float(row["map"]) / 100.0, float(row["system"]) / 100.0)


func add_practice(player_id: String, activity: StringName, worth: float) -> bool:
	return db.execute("""INSERT INTO player_practice VALUES (?, ?, ?)
		ON CONFLICT(player_id, activity) DO UPDATE SET worth = worth + excluded.worth;""", [player_id, String(activity), worth])


## What everyone practised since the last review: {player_id: {activity: worth}}.
func practice() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT * FROM player_practice;"):
		(found.get_or_add(str(row["player_id"]), {}) as Dictionary)[StringName(str(row["activity"]))] = float(row["worth"])
	return found


func clear_practice() -> bool:
	return db.execute("DELETE FROM player_practice;")


# --- Plans for single players ------------------------------------------------------------------

## {player_id: row}.
func plans() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT * FROM development_plan ORDER BY player_id;"):
		found[str(row["player_id"])] = row
	return found


## Another focus starts from nothing; what was learnt of a role stays while the plan is about it.
func set_plan(player_id: String, org_id: String, focus: String, mentor_id: String, day: int) -> bool:
	return db.execute("""INSERT INTO development_plan (player_id, organisation_id, focus, mentor_id, since_day) VALUES (?1, ?2, ?3, ?4, ?5)
		ON CONFLICT(player_id) DO UPDATE SET progress = CASE WHEN focus = excluded.focus AND organisation_id = excluded.organisation_id THEN progress ELSE 0 END,
			organisation_id = excluded.organisation_id, focus = excluded.focus, mentor_id = excluded.mentor_id, since_day = excluded.since_day;""",
		[player_id, org_id, focus, null if mentor_id.is_empty() else mentor_id, day])


func set_plan_progress(player_id: String, progress: float) -> bool:
	return db.execute("UPDATE development_plan SET progress = ? WHERE player_id = ?;", [progress, player_id])


func set_plan_focus(player_id: String, focus: String) -> bool:
	return db.execute("UPDATE development_plan SET focus = ? WHERE player_id = ?;", [focus, player_id])


func set_lesson(player_id: String, day: int) -> bool:
	return db.execute("UPDATE development_plan SET lesson_day = ? WHERE player_id = ?;", [day, player_id])


func drop_mentor(player_id: String) -> bool:
	return db.execute("UPDATE development_plan SET mentor_id = NULL WHERE player_id = ?;", [player_id])


func clear_plan(player_id: String) -> bool:
	return db.execute("DELETE FROM development_plan WHERE player_id = ?;", [player_id])


## Average level of each AI player (the ceiling left out): {player_id: level}.
func levels() -> Dictionary[String, float]:
	var found: Dictionary[String, float] = {}
	for row: Dictionary in db.rows("SELECT player_id, AVG(value) AS level FROM player_ability WHERE ability <> ? GROUP BY player_id;",
			[String(CareerCatalog.POTENTIAL)]):
		found[str(row["player_id"])] = float(row["level"])
	return found


func _by_player(rows: Array[Dictionary]) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in rows:
		found[str(row["player_id"])] = row
	return found
