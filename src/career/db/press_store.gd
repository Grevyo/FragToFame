class_name PressStore
extends RefCounted
## What journalists asked the humans of a career and what they said, and the series rivalries are made
## of. Reached as [member CareerRepository.press].

const TABLES: PackedStringArray = [
	"""CREATE TABLE press_question (
		id INTEGER PRIMARY KEY,
		human_id TEXT NOT NULL,
		day INTEGER NOT NULL,
		expires_day INTEGER NOT NULL,
		topic TEXT NOT NULL,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		other_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		tone TEXT NOT NULL DEFAULT '' CHECK (tone IN ('', 'humble', 'measured', 'brash', 'fiery', 'declined')),
		answered_day INTEGER,
		settled INTEGER NOT NULL DEFAULT 0 CHECK (settled IN (0, 1))
	);""",
	"CREATE INDEX press_question_by_human ON press_question(human_id, day);",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


func ask(human_id: String, day: int, expires_day: int, topic: String, org_id: String, other_id: String) -> bool:
	return db.execute("INSERT INTO press_question (human_id, day, expires_day, topic, organisation_id, other_id) VALUES (?, ?, ?, ?, ?, ?);",
		[human_id, day, expires_day, topic, org_id, other_id])


## The question a human can still answer on [param day], or {}: with club_name and other_name.
func open_question(human_id: String, day: int) -> Dictionary:
	return db.row("""SELECT q.*, o.name AS club_name, x.name AS other_name FROM press_question q
		JOIN organisation o ON o.id = q.organisation_id JOIN organisation x ON x.id = q.other_id
		WHERE q.human_id = ? AND q.tone = '' AND q.expires_day >= ? ORDER BY q.id DESC LIMIT 1;""", [human_id, day])


## The day a human was last asked anything, or with [param about_results] anything about a match already played.
func last_asked(human_id: String, about_results: bool = false) -> int:
	return int(db.scalar("SELECT COALESCE(MAX(day), -1000) FROM press_question WHERE human_id = ?%s;" % (" AND topic NOT LIKE 'before%'"
		if about_results else ""), [human_id], -1000))


func set_answer(id: int, tone: String, day: int) -> bool:
	return db.execute("UPDATE press_question SET tone = ?, answered_day = ? WHERE id = ?;", [tone, day, id])


## Boasts of [param org_id]'s humans that no series has settled yet: id, human_id.
func open_boasts(org_id: String, since_day: int) -> Array[Dictionary]:
	return db.rows("SELECT id, human_id FROM press_question WHERE organisation_id = ? AND tone = 'brash' AND settled = 0 AND answered_day >= ?;",
		[org_id, since_day])


## How often a human spoke loudly to the press since a day.
func loud(human_id: String, since_day: int) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM press_question WHERE human_id = ? AND tone IN ('brash', 'fiery') AND answered_day >= ?;", [human_id, since_day], 0))


func settle(id: int) -> bool:
	return db.execute("UPDATE press_question SET settled = 1 WHERE id = ?;", [id])


## Decided series of [param org_id] since [param since_day], against [param other_id] or everyone: other_id,
## scheduled_day, won, close (one map between them), length, at_venue.
func meetings(org_id: String, since_day: int, other_id: String = "") -> Array[Dictionary]:
	var given: Array = [org_id, org_id, org_id, since_day, org_id]
	if not other_id.is_empty():
		given.append(other_id)
	return db.rows("""SELECT * FROM (SELECT CASE WHEN f.home_id = ? THEN f.away_id ELSE f.home_id END AS other_id, f.scheduled_day,
			(f.home_maps > f.away_maps) = (f.home_id = ?) AS won, ABS(f.home_maps - f.away_maps) = 1 AS close,
			COALESCE(f.series_length, s.best_of) AS length, f.venue_id IS NOT NULL AS at_venue
		FROM league_fixture f JOIN league_season s ON s.competition_id = f.competition_id AND s.season_year = f.season_year
		WHERE f.home_maps IS NOT NULL AND ? IN (f.home_id, f.away_id) AND f.scheduled_day >= ?) WHERE other_id <> ?""" \
		+ (" AND other_id = ?;" if not other_id.is_empty() else ";"), given)


## How often humans of either club spoke against the other since [param since_day]: {other_id: times}.
func provocations(org_id: String, since_day: int) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("""SELECT CASE WHEN organisation_id = ? THEN other_id ELSE organisation_id END AS other_id, COUNT(*) AS times
			FROM press_question WHERE ? IN (organisation_id, other_id) AND tone IN ('brash', 'fiery') AND answered_day >= ? GROUP BY 1;""",
			[org_id, org_id, since_day]):
		found[str(row["other_id"])] = int(row["times"])
	return found


## Where clubs are at home: {org_id: {city_id, nation_id, name}}.
func homes() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("""SELECT o.id, o.name, b.city_id, t.nation_id FROM organisation o LEFT JOIN club b ON b.organisation_id = o.id
			LEFT JOIN city t ON t.id = b.city_id WHERE o.active = 1;"""):
		found[str(row["id"])] = row
	return found
