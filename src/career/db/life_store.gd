class_name LifeStore
extends RefCounted
## What AI professionals remember and what they have wanted from their careers.
## Reached as [member CareerRepository.life].

const TABLES: PackedStringArray = [
	"ALTER TABLE person ADD COLUMN goal_target TEXT NOT NULL DEFAULT '';",
	"ALTER TABLE person ADD COLUMN goal_set_day INTEGER NOT NULL DEFAULT 0;",
	"ALTER TABLE person DROP COLUMN goal_done_day;",
	"""CREATE TABLE memory (
		id INTEGER PRIMARY KEY,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		kind TEXT NOT NULL,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		other_id TEXT NOT NULL DEFAULT '',
		feeling INTEGER NOT NULL CHECK (feeling BETWEEN -100 AND 100),
		detail TEXT NOT NULL DEFAULT ''
	);""",
	"CREATE INDEX memory_by_player ON memory(player_id, day);",
	"""CREATE TABLE past_goal (
		id INTEGER PRIMARY KEY,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		goal TEXT NOT NULL,
		target TEXT NOT NULL DEFAULT '',
		set_day INTEGER NOT NULL,
		ended_day INTEGER NOT NULL,
		outcome TEXT NOT NULL CHECK (outcome IN ('reached', 'given_up', 'changed'))
	);""",
	"CREATE INDEX past_goal_by_player ON past_goal(player_id, ended_day);",
]

## Everything a memory needs to be told: with club_name and other_name (a player or a member of staff).
const TOLD: String = """SELECT m.*, o.name AS club_name, COALESCE(p.nickname, s.first_name || ' ' || s.last_name, '') AS other_name
	FROM memory m JOIN organisation o ON o.id = m.organisation_id LEFT JOIN player p ON p.id = m.other_id LEFT JOIN staff s ON s.id = m.other_id"""

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


# --- Memories ----------------------------------------------------------------------------------

func add_memory(player_id: String, day: int, kind: String, org_id: String, other_id: String, feeling: int, detail: String) -> bool:
	return db.execute("INSERT INTO memory (player_id, day, kind, organisation_id, other_id, feeling, detail) VALUES (?, ?, ?, ?, ?, ?, ?);",
		[player_id, day, kind, org_id, other_id, clampi(feeling, -100, 100), detail])


## A player's memories, newest first.
func memories_of(player_id: String, limit: int = 200) -> Array[Dictionary]:
	return db.rows(TOLD + " WHERE m.player_id = ? ORDER BY m.day DESC, m.id DESC LIMIT ?;", [player_id, limit])


## The memories of every active player since [param since_day], by player.
func memories(since_day: int) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for row: Dictionary in db.rows(TOLD + " JOIN player w ON w.id = m.player_id AND w.status = 'active' WHERE m.day >= ? ORDER BY m.id;", [since_day]):
		(found.get_or_add(str(row["player_id"]), []) as Array).append(row)
	return found


## Players given a place in a five since [param since_day], or signed since then: {player_id: true}.
func given_a_place(since_day: int) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("""SELECT player_id FROM memory WHERE kind = 'chance' AND day >= ?
			UNION SELECT player_id FROM contract WHERE status = 'active' AND start_day >= ? AND start_day > 0;""", [since_day, since_day]):
		found[str(row["player_id"])] = true
	return found


## Whoever is in charge of a club's team ("" when nobody is).
func manager_of(org_id: String) -> String:
	return str(db.scalar("SELECT manager_id FROM team_approach WHERE organisation_id = ?;", [org_id], ""))


# --- Goals -------------------------------------------------------------------------------------

func set_goal(player_id: String, goal: String, target: String, day: int) -> bool:
	return db.execute("UPDATE person SET goal = ?, goal_target = ?, goal_set_day = ? WHERE player_id = ?;", [goal, target, day, player_id])


func end_goal(player_id: String, person: Dictionary, outcome: String, day: int) -> bool:
	return db.execute("INSERT INTO past_goal (player_id, goal, target, set_day, ended_day, outcome) VALUES (?, ?, ?, ?, ?, ?);",
		[player_id, person["goal"], person["goal_target"], person["goal_set_day"], day, outcome])


## What a player wanted before, newest first.
func past_goals(player_id: String) -> Array[Dictionary]:
	return db.rows("SELECT * FROM past_goal WHERE player_id = ? ORDER BY ended_day DESC, id DESC;", [player_id])


## The name behind a goal's target: a club or a player.
func name_of(target_id: String) -> String:
	return str(db.scalar("SELECT name FROM organisation WHERE id = ? UNION ALL SELECT nickname FROM player WHERE id = ? LIMIT 1;", [target_id, target_id], "")) \
		if not target_id.is_empty() else ""


func set_quality(player_id: String, quality: String, value: int) -> bool:
	assert(CareerRepository.PERSON_FIELDS.has(quality))
	return db.execute("UPDATE person SET %s = ? WHERE player_id = ?;" % quality, [clampi(value, 1, 20), player_id])


# --- Where they are and who is there -------------------------------------------------------------

## The day each contracted player joined their club, renewals included: a new deal is not a new club.
func joined_days() -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("""SELECT c.player_id, (SELECT MIN(x.start_day) FROM contract x WHERE x.player_id = c.player_id
			AND x.organisation_id = c.organisation_id AND x.start_day > COALESCE((SELECT MAX(y.start_day) FROM contract y
			WHERE y.player_id = c.player_id AND y.organisation_id <> c.organisation_id), -1000000)) AS day
			FROM contract c WHERE c.status = 'active';"""):
		found[str(row["player_id"])] = int(row["day"]) if row["day"] != null else 0
	return found


func joined_day(player_id: String, org_id: String) -> int:
	return int(db.scalar("""SELECT COALESCE(MIN(start_day), 0) FROM contract WHERE player_id = ? AND organisation_id = ? AND start_day >
		COALESCE((SELECT MAX(start_day) FROM contract WHERE player_id = ? AND organisation_id <> ?), -1000000);""",
		[player_id, org_id, player_id, org_id], 0))


## The day a free agent last had a club (-1 when they never had one).
func last_left(player_id: String) -> int:
	return int(db.scalar("SELECT COALESCE(MAX(end_day), -1) FROM contract WHERE player_id = ? AND status <> 'active';", [player_id], -1))


## How a player gets on with the people at a club: other_id, nickname, strength, strongest feelings first.
func bonds_at(player_id: String, org_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT p.id AS other_id, p.nickname, r.strength FROM relationship r
		JOIN player p ON p.id = (CASE WHEN r.a_id = ? THEN r.b_id ELSE r.a_id END)
		JOIN contract c ON c.player_id = p.id AND c.status = 'active' AND c.organisation_id = ?
		WHERE ? IN (r.a_id, r.b_id) ORDER BY ABS(r.strength) DESC, p.id;""", [player_id, org_id, player_id])


## The best friend playing for another club: other_id, nickname, strength; {} when there is none that close.
func friend_elsewhere(player_id: String, org_id: String, closeness: int) -> Dictionary:
	return db.row("""SELECT p.id AS other_id, p.nickname, r.strength FROM relationship r
		JOIN player p ON p.id = (CASE WHEN r.a_id = ? THEN r.b_id ELSE r.a_id END) AND p.is_human = 0
		JOIN contract c ON c.player_id = p.id AND c.status = 'active' AND c.organisation_id <> ?
		WHERE ? IN (r.a_id, r.b_id) AND r.strength >= ? ORDER BY r.strength DESC, p.id LIMIT 1;""", [player_id, org_id, player_id, closeness])
