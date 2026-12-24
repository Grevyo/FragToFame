class_name StandingStore
extends RefCounted
## Where each human professional stands with whoever leads their team ([OwnManager]): what is between them, the
## goal they were set, and what was said last. Reached as [member CareerRepository.standing].

const TABLES: PackedStringArray = [
	"""CREATE TABLE player_standing (
		player_id TEXT PRIMARY KEY REFERENCES player(id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL,
		leader_id TEXT NOT NULL,
		since_day INTEGER NOT NULL,
		bond REAL NOT NULL DEFAULT 0 CHECK (bond BETWEEN -60 AND 60),
		bond_day INTEGER NOT NULL,
		goal TEXT NOT NULL DEFAULT '',
		stake TEXT NOT NULL DEFAULT '',
		target REAL NOT NULL DEFAULT 0,
		made_day INTEGER NOT NULL DEFAULT 0,
		due_day INTEGER NOT NULL DEFAULT 0,
		before_count INTEGER NOT NULL DEFAULT 0,
		before_total REAL NOT NULL DEFAULT 0,
		listed_day INTEGER NOT NULL DEFAULT -1,
		said TEXT NOT NULL DEFAULT '',
		said_day INTEGER NOT NULL DEFAULT 0
	);""",
	# What a human professional and agents have going ([OwnAgent]).
	"""CREATE TABLE agent_talk (
		player_id TEXT PRIMARY KEY REFERENCES player(id) ON DELETE CASCADE,
		looking INTEGER NOT NULL DEFAULT 0 CHECK (looking IN (0, 1)),
		approached_by TEXT NOT NULL DEFAULT '',
		approached_day INTEGER NOT NULL DEFAULT -1
	);""",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


## The row of a human professional, or {} when they have had no manager yet.
func of(player_id: String) -> Dictionary:
	return db.row("SELECT * FROM player_standing WHERE player_id = ?;", [player_id])


## A new start: with a new club, or a new person in charge.
func begin(player_id: String, org_id: String, leader_id: String, day: int) -> bool:
	return db.execute("""INSERT OR REPLACE INTO player_standing (player_id, organisation_id, leader_id, since_day, bond_day)
		VALUES (?, ?, ?, ?, ?);""", [player_id, org_id, leader_id, day, day])


func forget(player_id: String) -> bool:
	return db.execute("DELETE FROM player_standing WHERE player_id = ?;", [player_id])


func set_bond(player_id: String, bond: float, day: int) -> bool:
	return db.execute("UPDATE player_standing SET bond = ?, bond_day = ? WHERE player_id = ?;", [clampf(bond, -60.0, 60.0), day, player_id])


## [param before]: what counted on the day the goal was set, before it was: (how many, their sum).
func set_goal(player_id: String, goal: String, stake: String, target: float, day: int, due_day: int, before: Vector2) -> bool:
	return db.execute("""UPDATE player_standing SET goal = ?, stake = ?, target = ?, made_day = ?, due_day = ?, before_count = ?, before_total = ?
		WHERE player_id = ?;""", [goal, stake, target, day, due_day, int(before.x), before.y, player_id])


func clear_goal(player_id: String) -> bool:
	return db.execute("UPDATE player_standing SET goal = '', stake = '' WHERE player_id = ?;", [player_id])


## Other clubs hear that the player may leave.
func set_listed(player_id: String, day: int) -> bool:
	return db.execute("UPDATE player_standing SET listed_day = ? WHERE player_id = ?;", [day, player_id])


func set_said(player_id: String, text: String, day: int) -> bool:
	return db.execute("UPDATE player_standing SET said = ?, said_day = ? WHERE player_id = ?;", [text, day, player_id])


## The day a player last asked the same person about [param topic], or -1.
func last_asked(player_id: String, leader_id: String, topic: String) -> int:
	return int(db.scalar("SELECT COALESCE(MAX(day), -1) FROM player_talk WHERE player_id = ? AND leader_id = ? AND topic = ?;", [player_id, leader_id, topic], -1))


## What is going on between a player and agents: {looking, approached_by, approached_day}, or {}.
func agent_talks(player_id: String) -> Dictionary:
	return db.row("SELECT * FROM agent_talk WHERE player_id = ?;", [player_id])


## Whether the agent looks for another club for the player.
func set_looking(player_id: String, looking: bool) -> bool:
	return db.execute("INSERT INTO agent_talk (player_id, looking) VALUES (?, ?) ON CONFLICT(player_id) DO UPDATE SET looking = excluded.looking;",
		[player_id, 1 if looking else 0])


func set_approached(player_id: String, agent_id: String, day: int) -> bool:
	return db.execute("""INSERT INTO agent_talk (player_id, approached_by, approached_day) VALUES (?, ?, ?)
		ON CONFLICT(player_id) DO UPDATE SET approached_by = excluded.approached_by, approached_day = excluded.approached_day;""", [player_id, agent_id, day])


## Drills and scrims a player finished since [param day].
func sessions_since(player_id: String, day: int) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM training_session WHERE player_id = ? AND day >= ?;", [player_id, day], 0))
