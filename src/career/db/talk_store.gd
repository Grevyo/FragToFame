class_name TalkStore
extends RefCounted
## Talks between unhappy players and whoever leads their team ([PlayerTalks]).
## Reached as [member CareerRepository.talks].

const TABLES: PackedStringArray = [
	"""CREATE TABLE player_talk (
		id INTEGER PRIMARY KEY,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		leader_id TEXT NOT NULL,
		day INTEGER NOT NULL,
		expires_day INTEGER NOT NULL,
		topic TEXT NOT NULL,
		answer TEXT NOT NULL DEFAULT '',
		felt REAL NOT NULL DEFAULT 0
	);""",
	"CREATE INDEX player_talk_by_player ON player_talk(player_id, day);",
	"CREATE INDEX player_talk_by_club ON player_talk(organisation_id, day);",
	# The day the owner warned the manager (0: no warning stands).
	"ALTER TABLE team_approach ADD COLUMN warned_day INTEGER NOT NULL DEFAULT 0;",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


## Unhappy AI players with a club and someone in charge of it who have not had a talk since [param since_day],
## the unhappiest first: player_id, organisation_id, leader_id, mood_reason, happiness, wants_move, sociability, ego.
func with_something_to_say(happiness: int, since_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT x.player_id, c.organisation_id, a.manager_id AS leader_id, x.mood_reason, x.happiness, x.wants_move, x.sociability, x.ego
		FROM person x JOIN contract c ON c.player_id = x.player_id AND c.status = 'active'
		JOIN team_approach a ON a.organisation_id = c.organisation_id AND a.manager_id <> ''
		WHERE (x.wants_move = 1 OR x.happiness <= ?) AND NOT EXISTS (SELECT 1 FROM player_talk t WHERE t.player_id = x.player_id AND t.day >= ?)
		ORDER BY x.happiness, x.player_id;""", [happiness, since_day])


## Opens a talk and returns its id (0 when it could not be saved).
func open(player_id: String, org_id: String, leader_id: String, day: int, expires_day: int, topic: String) -> int:
	if not db.execute("INSERT INTO player_talk (player_id, organisation_id, leader_id, day, expires_day, topic) VALUES (?, ?, ?, ?, ?, ?);",
			[player_id, org_id, leader_id, day, expires_day, topic]):
		return 0
	return int(db.scalar("SELECT MAX(id) FROM player_talk;", [], 0))


func settle(id: int, answer: String, felt: float) -> bool:
	return db.execute("UPDATE player_talk SET answer = ?, felt = ? WHERE id = ?;", [answer, felt, id])


## A talk with the player's nickname, or {}.
func talk(id: int) -> Dictionary:
	return db.row("SELECT t.*, p.nickname FROM player_talk t JOIN player p ON p.id = t.player_id WHERE t.id = ?;", [id])


## The oldest talk that [param leader_id] has not answered at a club, or {}.
func waiting(org_id: String, leader_id: String, day: int) -> Dictionary:
	return db.row("""SELECT t.*, p.nickname FROM player_talk t JOIN player p ON p.id = t.player_id
		WHERE t.organisation_id = ? AND t.leader_id = ? AND t.answer = '' AND t.expires_day >= ? ORDER BY t.id LIMIT 1;""", [org_id, leader_id, day])


## Talks nobody answered in time.
func overdue(day: int) -> Array[Dictionary]:
	return db.rows("""SELECT t.*, p.nickname FROM player_talk t JOIN player p ON p.id = t.player_id
		WHERE t.answer = '' AND t.expires_day < ? ORDER BY t.id;""", [day])


## How often a player has come to the same person about the same thing since [param since_day].
func times(player_id: String, leader_id: String, topic: String, since_day: int) -> int:
	return int(db.scalar("""SELECT COUNT(*) FROM player_talk WHERE player_id = ? AND leader_id = ? AND topic = ? AND answer <> '' AND day >= ?;""",
		[player_id, leader_id, topic, since_day], 0))


## Players told since [param since_day] that they may leave the club they are at: {player_id: true}.
func may_leave(since_day: int) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("""SELECT DISTINCT t.player_id FROM player_talk t JOIN contract c ON c.player_id = t.player_id AND c.status = 'active'
			AND c.organisation_id = t.organisation_id JOIN person x ON x.player_id = t.player_id AND x.wants_move = 1
			WHERE t.answer = 'let_go' AND t.day >= ?;""", [since_day]):
		found[str(row["player_id"])] = true
	return found


func forget(before_day: int) -> bool:
	return db.execute("DELETE FROM player_talk WHERE day < ?;", [before_day])


## A contract's pay from now on.
func set_salary(contract_id: String, salary: int) -> bool:
	return db.execute("UPDATE contract SET monthly_salary = ? WHERE id = ?;", [salary, contract_id])
