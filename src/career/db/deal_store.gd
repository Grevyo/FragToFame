class_name DealStore
extends RefCounted
## The human manager's dealings: talks with players and clubs, and the players they asked their staff to
## watch. The world's own transfers happen in one step and leave no row here. Reached as
## [member CareerRepository.deals].

## Stages: 'bid' (their club is thinking), 'counter' (it named a price), 'terms' (talks with the player),
## 'offered' (someone bid for ours). Outcomes: 'done', 'failed'.
const TABLES: PackedStringArray = [
	"""CREATE TABLE player_deal (
		id TEXT PRIMARY KEY,
		organisation_id TEXT NOT NULL REFERENCES organisation(id),
		player_id TEXT NOT NULL REFERENCES player(id),
		kind TEXT NOT NULL CHECK (kind IN ('buy', 'sell', 'renew')),
		other_id TEXT REFERENCES organisation(id),
		stage TEXT NOT NULL CHECK (stage IN ('bid', 'counter', 'terms', 'offered', 'done', 'failed')),
		fee INTEGER NOT NULL DEFAULT 0 CHECK (fee >= 0),
		tries INTEGER NOT NULL DEFAULT 0,
		made_day INTEGER NOT NULL,
		answer_day INTEGER NOT NULL,
		expires_day INTEGER NOT NULL,
		note TEXT NOT NULL DEFAULT ''
	) WITHOUT ROWID;""",
	"CREATE INDEX player_deal_by_player ON player_deal(player_id, stage);",
	"""CREATE TABLE watchlist (
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		added_day INTEGER NOT NULL,
		PRIMARY KEY (organisation_id, player_id)
	) WITHOUT ROWID;""",
]
const _ROW: String = """SELECT d.*, p.nickname, o.name AS other_name, b.name AS org_name FROM player_deal d JOIN player p ON p.id = d.player_id
	JOIN organisation b ON b.id = d.organisation_id
	LEFT JOIN organisation o ON o.id = d.other_id """
const _OPEN: String = "d.stage NOT IN ('done', 'failed')"

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


func deal(id: String) -> Dictionary:
	return db.row(_ROW + "WHERE d.id = ?;", [id])


## What is still being talked about, oldest first.
func open(org_id: String) -> Array[Dictionary]:
	return db.rows(_ROW + "WHERE d.organisation_id = ? AND %s ORDER BY d.made_day, d.id;" % _OPEN, [org_id])


## Bids of other humans' clubs for players of [param org_id], waiting for an answer.
func asked_of(org_id: String) -> Array[Dictionary]:
	return db.rows(_ROW + "WHERE d.other_id = ? AND d.kind = 'buy' AND d.stage = 'bid' ORDER BY d.made_day, d.id;", [org_id])


## The open talks of [param org_id] about a player, or {}.
func open_for(org_id: String, player_id: String) -> Dictionary:
	return db.row(_ROW + "WHERE d.organisation_id = ? AND d.player_id = ? AND %s ORDER BY d.made_day DESC LIMIT 1;" % _OPEN, [org_id, player_id])


## Talks that are over, latest first; another human's bid for one of ours counts too.
func finished(org_id: String, limit: int) -> Array[Dictionary]:
	return db.rows(_ROW + "WHERE (d.organisation_id = ? OR (d.kind = 'buy' AND d.other_id = ?)) AND NOT (%s) ORDER BY d.answer_day DESC, d.id LIMIT ?;" % _OPEN,
		[org_id, org_id, limit])


## Whether talks of [param kind] about a player broke down after [param since_day] (with [param other_id],
## if given).
func failed_since(org_id: String, player_id: String, kind: String, since_day: int, other_id: String = "") -> bool:
	return int(db.scalar("""SELECT COUNT(*) FROM player_deal WHERE organisation_id = ? AND player_id = ? AND kind = ? AND stage = 'failed'
		AND answer_day >= ? AND (? = '' OR other_id = ?);""", [org_id, player_id, kind, since_day, other_id, other_id], 0)) > 0


## [param other_id] "" = no other club.
func insert(id: String, org_id: String, player_id: String, kind: String, other_id: String, stage: String, fee: int, day: int,
		answer_day: int, expires_day: int) -> bool:
	return db.execute("""INSERT INTO player_deal (id, organisation_id, player_id, kind, other_id, stage, fee, made_day, answer_day, expires_day)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);""", [id, org_id, player_id, kind, null if other_id.is_empty() else other_id, stage, fee, day, answer_day, expires_day])


func move_on(id: String, stage: String, fee: int, day: int, note: String = "") -> bool:
	return db.execute("UPDATE player_deal SET stage = ?, fee = ?, answer_day = ?, note = ? WHERE id = ?;", [stage, fee, day, note, id])


func count_try(id: String) -> bool:
	return db.execute("UPDATE player_deal SET tries = tries + 1 WHERE id = ?;", [id])


## Every open deal of any club, for the daily round.
func all_open() -> Array[Dictionary]:
	return db.rows(_ROW + "WHERE %s ORDER BY d.made_day, d.id;" % _OPEN)


func watch(org_id: String, player_id: String, day: int) -> bool:
	return db.execute("INSERT OR IGNORE INTO watchlist VALUES (?, ?, ?);", [org_id, player_id, day])


func unwatch(org_id: String, player_id: String) -> bool:
	return db.execute("DELETE FROM watchlist WHERE organisation_id = ? AND player_id = ?;", [org_id, player_id])


## Players a club's staff were asked to watch, longest waiting first.
func watched(org_id: String) -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in db.rows("""SELECT w.player_id FROM watchlist w JOIN player p ON p.id = w.player_id
			WHERE w.organisation_id = ? AND p.status = 'active' ORDER BY w.added_day, w.player_id;""", [org_id]):
		found.append(str(row["player_id"]))
	return found
