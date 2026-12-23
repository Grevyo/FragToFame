class_name ManagementStore
extends RefCounted
## What each organisation's manager has made of it: the style the team plays, how well it suits the
## squad, and how much the owner still believes in the manager. Reached as
## [member CareerRepository.management].

const TABLES: PackedStringArray = [
	"""CREATE TABLE team_approach (
		organisation_id TEXT PRIMARY KEY REFERENCES organisation(id) ON DELETE CASCADE,
		manager_id TEXT NOT NULL DEFAULT '',
		since_day INTEGER NOT NULL,
		pace REAL NOT NULL CHECK (pace BETWEEN 0 AND 100),
		daring REAL NOT NULL CHECK (daring BETWEEN 0 AND 100),
		structure REAL NOT NULL CHECK (structure BETWEEN 0 AND 100),
		suits REAL NOT NULL CHECK (suits BETWEEN 0 AND 1),
		trust REAL NOT NULL CHECK (trust BETWEEN 0 AND 100),
		reviewed_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
]
## A manager's idea of the game (see [TeamStyle]), on the shared `staff` table.
const STAFF_IDEAS: PackedStringArray = [
	"ALTER TABLE staff ADD COLUMN pace INTEGER NOT NULL DEFAULT 10 CHECK (pace BETWEEN 1 AND 20);",
	"ALTER TABLE staff ADD COLUMN daring INTEGER NOT NULL DEFAULT 10 CHECK (daring BETWEEN 1 AND 20);",
	"ALTER TABLE staff ADD COLUMN structure INTEGER NOT NULL DEFAULT 10 CHECK (structure BETWEEN 1 AND 20);",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


## Every organisation's approach: {org_id: row}.
func approaches() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT * FROM team_approach;"):
		found[str(row["organisation_id"])] = row
	return found


## One organisation's approach, or {}.
func approach(org_id: String) -> Dictionary:
	return db.row("SELECT * FROM team_approach WHERE organisation_id = ?;", [org_id])


func set_approach(org_id: String, manager_id: String, since_day: int, style: Dictionary, suits: float, trust: float, day: int) -> bool:
	return db.execute("""INSERT INTO team_approach (organisation_id, manager_id, since_day, pace, daring, structure, suits, trust, reviewed_day)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(organisation_id) DO UPDATE SET
		warned_day = CASE WHEN manager_id = excluded.manager_id THEN warned_day ELSE 0 END, manager_id = excluded.manager_id,
		since_day = excluded.since_day, pace = excluded.pace, daring = excluded.daring, structure = excluded.structure, suits = excluded.suits,
		trust = excluded.trust, reviewed_day = excluded.reviewed_day;""", [org_id, manager_id, since_day,
		style[TeamStyle.PACE], style[TeamStyle.DARING], style[TeamStyle.STRUCTURE], suits, clampf(trust, 0.0, 100.0), day])


## The owner gives the manager until later to turn things around (0: the warning is off the table).
func set_warned(org_id: String, day: int) -> bool:
	return db.execute("UPDATE team_approach SET warned_day = ? WHERE organisation_id = ?;", [day, org_id])


func set_trust(org_id: String, trust: float) -> bool:
	return db.execute("UPDATE team_approach SET trust = ? WHERE organisation_id = ?;", [clampf(trust, 0.0, 100.0), org_id])


## A squad unlearns part of its system when the system changes: keeps [param keep] of what it knew.
func unsettle(org_id: String, keep: float) -> bool:
	return db.execute("UPDATE player_condition SET understanding = understanding * ? WHERE organisation_id = ?;", [keep, org_id])


## Series decided from [param from_day] to [param to_day]: home_id, away_id, home_maps, away_maps.
func results_between(from_day: int, to_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT home_id, away_id, home_maps, away_maps FROM league_fixture
		WHERE scheduled_day BETWEEN ? AND ? AND home_maps IS NOT NULL ORDER BY id;""", [from_day, to_day])


## Managers in work by organisation: {org_id: staff row with contract columns}.
func managers() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("""SELECT s.*, c.id AS contract_id, c.organisation_id, c.monthly_salary, c.start_day, c.end_day,
			o.name AS org_name, o.tier FROM staff s JOIN staff_contract c ON c.staff_id = s.id AND c.status = 'active'
			JOIN organisation o ON o.id = c.organisation_id WHERE c.job = 'manager' ORDER BY c.organisation_id;"""):
		found[str(row["organisation_id"])] = row
	return found


## Whether [param staff_id] worked at [param org_id] and left after [param since_day].
func left_recently(staff_id: String, org_id: String, since_day: int) -> bool:
	return int(db.scalar("""SELECT COUNT(*) FROM staff_contract WHERE staff_id = ? AND organisation_id = ? AND status <> 'active'
		AND end_day >= ?;""", [staff_id, org_id, since_day], 0)) > 0


## Every AI player's average rating over their simulated maps since [param since_day]: {id: {maps, rating}}.
func ratings_since(since_day: int) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT player_id, COUNT(*) AS maps, AVG(rating) AS rating FROM sim_player_map WHERE day >= ? GROUP BY player_id;", [since_day]):
		found[str(row["player_id"])] = row
	return found


func set_staff_ability(staff_id: String, ability: StringName, value: int, believed: int) -> bool:
	return db.execute("UPDATE staff_ability SET value = ?, believed = ? WHERE staff_id = ? AND ability = ?;",
		[clampi(value, 1, 100), clampi(believed, 1, 100), staff_id, String(ability)])
