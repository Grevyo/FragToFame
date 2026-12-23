class_name LobbyStore
extends RefCounted
## The people humans met in matchmaking, and which of them are friends ([MatchLobby]).
## Reached as [member CareerRepository.lobby]. A person is an amateur or a professional.

const TABLES: PackedStringArray = [
	"""CREATE TABLE lobby_contact (
		human_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		person_id TEXT NOT NULL,
		together INTEGER NOT NULL DEFAULT 0,
		against INTEGER NOT NULL DEFAULT 0,
		won INTEGER NOT NULL DEFAULT 0,
		liking REAL NOT NULL DEFAULT 0 CHECK (liking BETWEEN -100 AND 100),
		last_day INTEGER NOT NULL,
		friend INTEGER NOT NULL DEFAULT 0 CHECK (friend IN (0, 1)),
		PRIMARY KEY (human_id, person_id)
	) WITHOUT ROWID;""",
]

const _PERSON: String = """SELECT k.*, COALESCE(p.nickname, a.nickname) AS nickname, COALESCE(p.preferred_role, a.role) AS role, a.id IS NOT NULL AS amateur,
	COALESCE(a.believed, (SELECT ROUND(AVG(value)) FROM player_perceived v WHERE v.player_id = p.id), 0) AS rating,
	COALESCE(a.dedication, x.professionalism, 10) AS dedication, COALESCE(x.sociability, 10) AS sociability,
	COALESCE(c.organisation_id, '') AS organisation_id, COALESCE(o.name, '') AS club
	FROM lobby_contact k LEFT JOIN amateur a ON a.id = k.person_id LEFT JOIN player p ON p.id = k.person_id AND p.status = 'active'
	LEFT JOIN person x ON x.player_id = p.id LEFT JOIN contract c ON c.player_id = p.id AND c.status = 'active'
	LEFT JOIN organisation o ON o.id = c.organisation_id WHERE k.human_id = ? AND (a.id IS NOT NULL OR p.id IS NOT NULL) """

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


## Friends by how much they like the human. Who gave up the game is not among them.
func friends(human_id: String) -> Array[Dictionary]:
	return db.rows(_PERSON + "AND k.friend = 1 ORDER BY k.liking DESC, k.person_id;", [human_id])


## The people met last who are not friends.
func met(human_id: String, limit: int) -> Array[Dictionary]:
	return db.rows(_PERSON + "AND k.friend = 0 ORDER BY k.last_day DESC, k.liking DESC, k.person_id LIMIT ?;", [human_id, limit])


func contact(human_id: String, person_id: String) -> Dictionary:
	return db.row(_PERSON + "AND k.person_id = ?;", [human_id, person_id])


## One more match with or against [param person_id], who liked the human [param felt] more for it.
func played(human_id: String, person_id: String, together: bool, won: bool, felt: float, day: int) -> bool:
	return db.execute("""INSERT INTO lobby_contact (human_id, person_id, together, against, won, liking, last_day) VALUES (?, ?, ?, ?, ?, ?, ?)
		ON CONFLICT(human_id, person_id) DO UPDATE SET together = together + excluded.together, against = against + excluded.against,
		won = won + excluded.won, liking = MIN(MAX(liking + excluded.liking, -100), 100), last_day = excluded.last_day;""",
		[human_id, person_id, int(together), int(not together), int(together and won), clampf(felt, -100.0, 100.0), day])


func set_friend(human_id: String, person_id: String, on: bool) -> bool:
	return db.execute("UPDATE lobby_contact SET friend = ? WHERE human_id = ? AND person_id = ?;", [int(on), human_id, person_id])


## An amateur turned professional and has a new id.
func rename(old_id: String, new_id: String) -> bool:
	return db.execute("UPDATE lobby_contact SET person_id = ? WHERE person_id = ?;", [new_id, old_id])


## Forgets people met before [param day] who never became friends.
func forget(human_id: String, day: int) -> bool:
	return db.execute("DELETE FROM lobby_contact WHERE human_id = ? AND friend = 0 AND last_day < ?;", [human_id, day])
