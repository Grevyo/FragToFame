class_name MarketStore
extends RefCounted
## What clubs know about players, players out on loan, agents, and promises made to players. Reached
## as [member CareerRepository.market].

const TABLES: PackedStringArray = [
	"""CREATE TABLE club_report (
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		estimate REAL NOT NULL,
		confidence REAL NOT NULL CHECK (confidence BETWEEN 0 AND 100),
		updated_day INTEGER NOT NULL,
		PRIMARY KEY (organisation_id, player_id)
	) WITHOUT ROWID;""",
	"""CREATE TABLE loan (
		id TEXT PRIMARY KEY,
		player_id TEXT NOT NULL REFERENCES player(id),
		parent_id TEXT NOT NULL REFERENCES organisation(id),
		host_id TEXT NOT NULL REFERENCES organisation(id),
		contract_id TEXT NOT NULL REFERENCES contract(id),
		start_day INTEGER NOT NULL,
		until_day INTEGER NOT NULL,
		parent_role TEXT NOT NULL,
		parent_salary INTEGER NOT NULL,
		parent_share INTEGER NOT NULL CHECK (parent_share >= 0),
		parent_end_day INTEGER NOT NULL,
		status TEXT NOT NULL CHECK (status IN ('open', 'ended')),
		CHECK (until_day > start_day)
	) WITHOUT ROWID;""",
	"CREATE UNIQUE INDEX loan_one_open ON loan(player_id) WHERE status = 'open';",
	"""CREATE TABLE agent (
		id TEXT PRIMARY KEY,
		first_name TEXT NOT NULL,
		last_name TEXT NOT NULL,
		nation_id TEXT NOT NULL REFERENCES nation(id),
		negotiation INTEGER NOT NULL CHECK (negotiation BETWEEN 1 AND 100),
		greed INTEGER NOT NULL CHECK (greed BETWEEN 1 AND 20),
		contacts INTEGER NOT NULL CHECK (contacts BETWEEN 1 AND 20)
	) WITHOUT ROWID;""",
	"""CREATE TABLE player_agent (
		player_id TEXT PRIMARY KEY REFERENCES player(id) ON DELETE CASCADE,
		agent_id TEXT NOT NULL REFERENCES agent(id),
		since_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"""CREATE TABLE squad_promise (
		player_id TEXT PRIMARY KEY REFERENCES player(id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		kind TEXT NOT NULL CHECK (kind IN ('starting', 'chances')),
		made_day INTEGER NOT NULL,
		due_day INTEGER NOT NULL,
		CHECK (due_day > made_day)
	) WITHOUT ROWID;""",
]

## Buy-out clauses ([Buyouts]).
const BUYOUTS: PackedStringArray = [
	"""CREATE TABLE contract_buyout (
		contract_id TEXT PRIMARY KEY REFERENCES contract(id) ON DELETE CASCADE,
		amount INTEGER NOT NULL CHECK (amount > 0)
	) WITHOUT ROWID;""",
	"ALTER TABLE career_offer ADD COLUMN buyout INTEGER NOT NULL DEFAULT 0;",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


# --- Reports ---------------------------------------------------------------------------------

## Everything every club knows: {organisation_id: {player_id: row}}.
func reports() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT * FROM club_report;"):
		(found.get_or_add(str(row["organisation_id"]), {}) as Dictionary)[str(row["player_id"])] = row
	return found


## The active players a club knows best, with nickname, role, age data and their current club.
func reports_of(org_id: String, limit: int) -> Array[Dictionary]:
	return db.rows("""SELECT q.*, p.nickname, p.preferred_role, p.birth_day, o.name AS org_name, c.organisation_id AS current_id, c.end_day
		FROM club_report q JOIN player p ON p.id = q.player_id LEFT JOIN contract c ON c.player_id = p.id AND c.status = 'active'
		LEFT JOIN organisation o ON o.id = c.organisation_id
		WHERE q.organisation_id = ? AND p.status = 'active' AND COALESCE(c.organisation_id, '') <> q.organisation_id
		ORDER BY q.estimate * q.confidence DESC, q.player_id LIMIT ?;""", [org_id, limit])


func set_report(org_id: String, player_id: String, estimate: float, confidence: float, day: int) -> bool:
	return db.execute("""INSERT INTO club_report VALUES (?, ?, ?, ?, ?) ON CONFLICT(organisation_id, player_id)
		DO UPDATE SET estimate = excluded.estimate, confidence = excluded.confidence, updated_day = excluded.updated_day;""",
		[org_id, player_id, estimate, clampf(confidence, 0.0, 100.0), day])


## Players change and memories fade; what is hardly known any more is forgotten.
func fade_reports(keep: float, forget_below: float) -> bool:
	return db.execute("UPDATE club_report SET confidence = confidence * ?;", [keep]) \
		and db.execute("DELETE FROM club_report WHERE confidence < ? OR player_id IN (SELECT id FROM player WHERE status <> 'active');", [forget_below])


# --- Loans -----------------------------------------------------------------------------------

## Open loans by player: {player_id: row with parent_name and host_name}.
func loans() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("""SELECT l.*, a.name AS parent_name, b.name AS host_name, p.nickname FROM loan l JOIN organisation a ON a.id = l.parent_id
			JOIN organisation b ON b.id = l.host_id JOIN player p ON p.id = l.player_id WHERE l.status = 'open' ORDER BY l.until_day, l.id;"""):
		found[str(row["player_id"])] = row
	return found


func insert_loan(loan: Dictionary) -> bool:
	return db.execute("INSERT INTO loan VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'open');", [loan["id"], loan["player_id"], loan["parent_id"],
		loan["host_id"], loan["contract_id"], loan["start_day"], loan["until_day"], loan["parent_role"], loan["parent_salary"], loan["parent_share"], loan["parent_end_day"]])


func end_loan(id: String) -> bool:
	return db.execute("UPDATE loan SET status = 'ended' WHERE id = ?;", [id])


## What clubs still pay each month for players they have out on loan: {organisation_id: amount}.
func loan_shares() -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("SELECT parent_id, SUM(parent_share) AS total FROM loan WHERE status = 'open' GROUP BY parent_id;"):
		found[str(row["parent_id"])] = int(row["total"])
	return found


# --- Agents ----------------------------------------------------------------------------------

func agents() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("SELECT a.*, (SELECT COUNT(*) FROM player_agent q WHERE q.agent_id = a.id) AS clients FROM agent a ORDER BY a.id;"):
		found[str(row["id"])] = row
	return found


func insert_agent(agent: Dictionary) -> bool:
	return db.execute("INSERT INTO agent VALUES (?, ?, ?, ?, ?, ?, ?);", [agent["id"], agent["first_name"], agent["last_name"], agent["nation_id"],
		agent["negotiation"], agent["greed"], agent["contacts"]])


## The agent of a player, or {} for one who speaks for themselves.
func agent_of(player_id: String) -> Dictionary:
	return db.row("SELECT a.* FROM player_agent q JOIN agent a ON a.id = q.agent_id WHERE q.player_id = ?;", [player_id])


func set_agent(player_id: String, agent_id: String, day: int) -> bool:
	return db.execute("INSERT INTO player_agent VALUES (?, ?, ?) ON CONFLICT(player_id) DO UPDATE SET agent_id = excluded.agent_id, since_day = excluded.since_day;",
		[player_id, agent_id, day])


## The day a player signed with their agent, or -1.
func agent_since(player_id: String) -> int:
	return int(db.scalar("SELECT since_day FROM player_agent WHERE player_id = ?;", [player_id], -1))


func drop_agent(player_id: String) -> bool:
	return db.execute("DELETE FROM player_agent WHERE player_id = ?;", [player_id])


## Active AI players without an agent: id, nation_id, reputation.
func players_without_agent() -> Array[Dictionary]:
	return db.rows("""SELECT p.id, p.nation_id, COALESCE(r.value, 0) AS reputation FROM player p LEFT JOIN player_reputation r ON r.player_id = p.id
		WHERE p.status = 'active' AND p.is_human = 0 AND NOT EXISTS (SELECT 1 FROM player_agent q WHERE q.player_id = p.id) ORDER BY p.id;""")


## Unsettled players who have an agent: player_id, agent_id, organisation_id, contacts, greed, negotiation.
func restless_clients() -> Array[Dictionary]:
	return db.rows("""SELECT x.player_id, c.organisation_id, a.id AS agent_id, a.contacts, a.greed, a.negotiation FROM person x
		JOIN contract c ON c.player_id = x.player_id AND c.status = 'active' JOIN player_agent q ON q.player_id = x.player_id
		JOIN agent a ON a.id = q.agent_id WHERE x.wants_move = 1 ORDER BY x.player_id;""")


# --- Promises --------------------------------------------------------------------------------

## Every open promise by player.
func promises() -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in db.rows("""SELECT q.*, p.nickname, c.organisation_id AS current_id, c.is_substitute FROM squad_promise q JOIN player p ON p.id = q.player_id
			LEFT JOIN contract c ON c.player_id = q.player_id AND c.status = 'active' ORDER BY q.player_id;"""):
		found[str(row["player_id"])] = row
	return found


func set_promise(player_id: String, org_id: String, kind: String, day: int, due_day: int) -> bool:
	return db.execute("INSERT OR REPLACE INTO squad_promise VALUES (?, ?, ?, ?, ?);", [player_id, org_id, kind, day, due_day])


func drop_promise(player_id: String) -> bool:
	return db.execute("DELETE FROM squad_promise WHERE player_id = ?;", [player_id])


## Share of the team's maps a player was in since [param day] (0-1), or -1 when the team played none.
func share_played(player_id: String, org_id: String, day: int) -> float:
	var team := int(db.scalar("SELECT COUNT(DISTINCT COALESCE(league_fixture_id, career_fixture_id) || '|' || map_number) FROM club_map_line WHERE organisation_id = ? AND day >= ?;",
		[org_id, day], 0))
	if team == 0:
		return -1.0
	return float(db.scalar("SELECT COUNT(*) FROM club_map_line WHERE organisation_id = ? AND player_id = ? AND day >= ?;", [org_id, player_id, day], 0)) / team


# --- Buy-out clauses ---------------------------------------------------------------------------

## {player_id: amount} of contracts that run now.
func buyouts() -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("SELECT c.player_id, b.amount FROM contract_buyout b JOIN contract c ON c.id = b.contract_id AND c.status = 'active' ORDER BY c.player_id;"):
		found[str(row["player_id"])] = int(row["amount"])
	return found


## 0 without a clause.
func buyout_of(player_id: String) -> int:
	return int(db.scalar("SELECT b.amount FROM contract_buyout b JOIN contract c ON c.id = b.contract_id WHERE c.player_id = ? AND c.status = 'active';", [player_id], 0))


func set_buyout(contract_id: String, amount: int) -> bool:
	return db.execute("INSERT INTO contract_buyout (contract_id, amount) VALUES (?1, ?2) ON CONFLICT(contract_id) DO UPDATE SET amount = excluded.amount;", [contract_id, amount])


## The talks about an offer end with this (0: they said no).
func set_offer_buyout(offer_id: String, amount: int) -> bool:
	return db.execute("UPDATE career_offer SET buyout = ?, negotiated = 1 WHERE id = ? AND status = 'pending';", [amount, offer_id])
