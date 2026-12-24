class_name ManagerStore
extends RefCounted
## The human manager of a Manager Career: which member of staff they are, what they decide themselves,
## how they want the week planned, and the jobs they are offered or have asked for. Everything else about
## them (reputation, abilities, contracts, trust) is kept like any other manager's. Reached as
## [member CareerRepository.manager].

const TABLES: PackedStringArray = [
	"""CREATE TABLE human_manager (
		staff_id TEXT PRIMARY KEY REFERENCES staff(id),
		slot INTEGER NOT NULL UNIQUE,
		background TEXT NOT NULL,
		created_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"""CREATE TABLE manager_duty (
		staff_id TEXT NOT NULL REFERENCES human_manager(staff_id) ON DELETE CASCADE,
		duty TEXT NOT NULL,
		PRIMARY KEY (staff_id, duty)
	) WITHOUT ROWID;""",
	"""CREATE TABLE training_orders (
		organisation_id TEXT PRIMARY KEY REFERENCES organisation(id) ON DELETE CASCADE,
		intensity TEXT NOT NULL,
		focus TEXT NOT NULL,
		camp INTEGER NOT NULL DEFAULT 0 CHECK (camp IN (0, 1))
	) WITHOUT ROWID;""",
	"""CREATE TABLE manager_offer (
		id TEXT PRIMARY KEY,
		staff_id TEXT NOT NULL REFERENCES human_manager(staff_id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL REFERENCES organisation(id),
		kind TEXT NOT NULL CHECK (kind IN ('job', 'renewal')),
		monthly_salary INTEGER NOT NULL CHECK (monthly_salary >= 0),
		end_day INTEGER NOT NULL,
		made_day INTEGER NOT NULL,
		expires_day INTEGER NOT NULL,
		status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'accepted', 'declined', 'expired'))
	) WITHOUT ROWID;""",
	"""CREATE TABLE manager_application (
		staff_id TEXT NOT NULL REFERENCES human_manager(staff_id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL REFERENCES organisation(id),
		day INTEGER NOT NULL,
		PRIMARY KEY (staff_id, organisation_id)
	) WITHOUT ROWID;""",
]
const MATCH_DAY: PackedStringArray = [
	"""CREATE TABLE map_plan (
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		map_id TEXT NOT NULL,
		pace REAL NOT NULL,
		daring REAL NOT NULL,
		structure REAL NOT NULL,
		PRIMARY KEY (organisation_id, map_id)
	) WITHOUT ROWID;""",
	"ALTER TABLE human_manager ADD COLUMN seen_series INTEGER NOT NULL DEFAULT 0;",
]
const OWN_CLUB: PackedStringArray = [
	"ALTER TABLE human_manager ADD COLUMN owns TEXT REFERENCES organisation(id);",
]
## Friends in one world: whose game each human manager belongs to, and news meant for one of them only.
const SHARED_WORLD: PackedStringArray = [
	"""CREATE TABLE coop_member (
		friend_key TEXT PRIMARY KEY,
		staff_id TEXT NOT NULL UNIQUE REFERENCES human_manager(staff_id) ON DELETE CASCADE,
		joined_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"ALTER TABLE world_news ADD COLUMN manager_id TEXT REFERENCES staff(id);",
]
## A friend is a manager (staff) or a professional (player), so neither table can be referenced.
const SHARED_WORLD_PLAYERS: PackedStringArray = [
	"""CREATE TABLE coop_friend (
		friend_key TEXT PRIMARY KEY,
		human_id TEXT NOT NULL UNIQUE,
		joined_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"INSERT INTO coop_friend SELECT friend_key, staff_id, joined_day FROM coop_member;",
	"DROP TABLE coop_member;",
	"""CREATE TABLE world_news_next (
		id INTEGER PRIMARY KEY,
		day INTEGER NOT NULL CHECK (day >= 0),
		kind TEXT NOT NULL,
		importance INTEGER NOT NULL CHECK (importance BETWEEN 1 AND 3),
		headline TEXT NOT NULL,
		player_id TEXT REFERENCES player(id),
		organisation_id TEXT REFERENCES organisation(id),
		human_id TEXT
	);""",
	"INSERT INTO world_news_next SELECT * FROM world_news;",
	"DROP TABLE world_news;",
	"ALTER TABLE world_news_next RENAME TO world_news;",
	"CREATE INDEX world_news_by_day ON world_news(day DESC, id DESC);",
	"CREATE INDEX world_news_by_player ON world_news(player_id, day DESC);",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


## The manager whose career the save is, or "" in a Player Career. Friends may manage in the same world
## ([method humans]).
func human_id() -> String:
	return str(db.scalar("""SELECT staff_id FROM human_manager WHERE staff_id NOT IN (SELECT human_id FROM coop_friend)
		ORDER BY slot LIMIT 1;""", [], ""))


## Every human manager of this world: {staff_id: true}.
func humans() -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("SELECT staff_id FROM human_manager ORDER BY slot;"):
		found[str(row["staff_id"])] = true
	return found


## Who a friend's game plays as in this world ([param friend_key]: see [CoopIdentity]), or "".
func member(friend_key: String) -> String:
	return str(db.scalar("SELECT human_id FROM coop_friend WHERE friend_key = ?;", [friend_key], ""))


func add_member(friend_key: String, human: String, day: int) -> bool:
	return db.execute("INSERT INTO coop_friend VALUES (?, ?, ?);", [friend_key, human, day])


## Humans of this world who are friends of whoever owns the save, managers and professionals.
func friends() -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in db.rows("SELECT human_id FROM coop_friend ORDER BY joined_day, human_id;"):
		found.append(str(row["human_id"]))
	return found


func next_slot() -> int:
	return int(db.scalar("SELECT COALESCE(MAX(slot), 0) + 1 FROM human_manager;", [], 1))


func profile(staff_id: String) -> Dictionary:
	return db.row("SELECT * FROM human_manager WHERE staff_id = ?;", [staff_id])


## The clubs with a human manager: {organisation_id: staff_id}.
func clubs() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for row: Dictionary in db.rows("""SELECT c.organisation_id, h.staff_id FROM human_manager h JOIN staff_contract c ON c.staff_id = h.staff_id
			AND c.status = 'active' AND c.job = 'manager' ORDER BY h.slot;"""):
		found[str(row["organisation_id"])] = str(row["staff_id"])
	return found


## The club [param staff_id] manages now, or "".
func club_of(staff_id: String) -> String:
	return str(db.scalar("""SELECT c.organisation_id FROM human_manager h JOIN staff_contract c ON c.staff_id = h.staff_id
		AND c.status = 'active' AND c.job = 'manager' WHERE h.staff_id = ?;""", [staff_id], ""))


## The human who manages [param org_id], or "".
func manager_of(org_id: String) -> String:
	return str(db.scalar("""SELECT h.staff_id FROM human_manager h JOIN staff_contract c ON c.staff_id = h.staff_id
		AND c.status = 'active' AND c.job = 'manager' WHERE c.organisation_id = ?;""", [org_id], ""))


## The human who started [param org_id] and still owns it ([OwnClub]), or "".
func owner_of(org_id: String) -> String:
	return str(db.scalar("SELECT staff_id FROM human_manager WHERE owns = ?;", [org_id], ""))


## Open clubs that belong to a human: {org_id: staff_id}.
func owned_clubs() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for row: Dictionary in db.rows("SELECT h.owns, h.staff_id FROM human_manager h JOIN organisation o ON o.id = h.owns AND o.active = 1;"):
		found[str(row["owns"])] = str(row["staff_id"])
	return found


## The open club [param staff_id] owns, or "".
func owned_by(staff_id: String) -> String:
	return str(db.scalar("SELECT o.id FROM human_manager h JOIN organisation o ON o.id = h.owns AND o.active = 1 WHERE h.staff_id = ?;", [staff_id], ""))


func set_owned(staff_id: String, org_id: String) -> bool:
	return db.execute("UPDATE human_manager SET owns = ? WHERE staff_id = ?;", [org_id, staff_id])


## Somebody else owns [param org_id] from now on.
func clear_owner(org_id: String) -> bool:
	return db.execute("UPDATE human_manager SET owns = NULL WHERE owns = ?;", [org_id])


## Leagues and cups a manager's clubs won while they were in charge.
func titles(staff_id: String) -> int:
	return int(db.scalar("""SELECT COUNT(*) FROM league_record r JOIN staff_contract c ON c.organisation_id = r.organisation_id AND c.job = 'manager'
		AND r.completed_day >= c.start_day AND (c.status = 'active' OR r.completed_day <= c.end_day) WHERE c.staff_id = ? AND r.position = 1;""", [staff_id], 0))


## Whether a team of theirs has won a series under them.
func has_won(staff_id: String) -> bool:
	return not db.row("""SELECT 1 AS won FROM staff_contract c JOIN league_fixture f ON c.organisation_id = CASE WHEN f.home_maps > f.away_maps
		THEN f.home_id ELSE f.away_id END WHERE c.staff_id = ? AND c.job = 'manager' AND f.home_maps IS NOT NULL
		AND f.scheduled_day >= c.start_day AND (c.status = 'active' OR f.scheduled_day < c.end_day) LIMIT 1;""", [staff_id]).is_empty()


## Whether the human decides [param duty] ([HumanManager]) at [param org_id], so that the world must not.
func runs(org_id: String, duty: String) -> bool:
	return int(db.scalar("""SELECT COUNT(*) FROM manager_duty d JOIN staff_contract c ON c.staff_id = d.staff_id AND c.status = 'active'
		AND c.job = 'manager' WHERE c.organisation_id = ? AND d.duty = ?;""", [org_id, duty], 0)) > 0


func duties(staff_id: String) -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in db.rows("SELECT duty FROM manager_duty WHERE staff_id = ? ORDER BY duty;", [staff_id]):
		found.append(str(row["duty"]))
	return found


func set_duty(staff_id: String, duty: String, own: bool) -> bool:
	if own:
		return db.execute("INSERT OR IGNORE INTO manager_duty VALUES (?, ?);", [staff_id, duty])
	return db.execute("DELETE FROM manager_duty WHERE staff_id = ? AND duty = ?;", [staff_id, duty])


## How the club's week is to be planned: {intensity, focus, camp}, or {} when nobody gave orders.
func orders(org_id: String) -> Dictionary:
	return db.row("SELECT * FROM training_orders WHERE organisation_id = ?;", [org_id])


func set_orders(org_id: String, intensity: String, focus: String, camp: bool) -> bool:
	return db.execute("INSERT OR REPLACE INTO training_orders VALUES (?, ?, ?, ?);", [org_id, intensity, focus, 1 if camp else 0])


func clear_orders(org_id: String) -> bool:
	return db.execute("DELETE FROM training_orders WHERE organisation_id = ?;", [org_id])


## How the team plays on one map when that differs from its usual way, or {}.
func map_plan(org_id: String, map_id: String) -> Dictionary:
	return db.row("SELECT * FROM map_plan WHERE organisation_id = ? AND map_id = ?;", [org_id, map_id])


func set_map_plan(org_id: String, map_id: String, style: Dictionary) -> bool:
	return db.execute("INSERT OR REPLACE INTO map_plan VALUES (?, ?, ?, ?, ?);",
		[org_id, map_id, style[TeamStyle.PACE], style[TeamStyle.DARING], style[TeamStyle.STRUCTURE]])


func drop_map_plan(org_id: String, map_id: String) -> bool:
	return db.execute("DELETE FROM map_plan WHERE organisation_id = ? AND map_id = ?;", [org_id, map_id])


## A series the human led themselves, whose result is no news to them.
func set_seen_series(staff_id: String, series_id: int) -> bool:
	return db.execute("UPDATE human_manager SET seen_series = ? WHERE staff_id = ?;", [series_id, staff_id])


func has_seen(staff_id: String, series_id: int) -> bool:
	return int(db.scalar("SELECT COUNT(*) FROM human_manager WHERE seen_series = ? AND staff_id = ?;", [series_id, staff_id], 0)) > 0


# --- Jobs ------------------------------------------------------------------------------------

## Offers to [param staff_id], newest first, with org_name and tier.
func offers(staff_id: String, only_open: bool = true) -> Array[Dictionary]:
	return db.rows("""SELECT m.*, o.name AS org_name, o.tier FROM manager_offer m JOIN organisation o ON o.id = m.organisation_id
		WHERE m.staff_id = ? %s ORDER BY m.made_day DESC, m.id;""" % ("AND m.status = 'open'" if only_open else ""), [staff_id])


func offer(id: String) -> Dictionary:
	return db.row("""SELECT m.*, o.name AS org_name, o.tier, o.active FROM manager_offer m JOIN organisation o ON o.id = m.organisation_id
		WHERE m.id = ?;""", [id])


## Whether [param org_id] made this manager an offer of [param kind] after [param since_day].
func approached_since(staff_id: String, org_id: String, kind: String, since_day: int) -> bool:
	return int(db.scalar("SELECT COUNT(*) FROM manager_offer WHERE staff_id = ? AND organisation_id = ? AND kind = ? AND made_day >= ?;",
		[staff_id, org_id, kind, since_day], 0)) > 0


## Clubs waiting for an answer: {org_id: true}.
func waiting() -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("SELECT organisation_id FROM manager_offer WHERE status = 'open' AND kind = 'job';"):
		found[str(row["organisation_id"])] = true
	return found


func insert_offer(values: Dictionary) -> bool:
	return db.execute("""INSERT INTO manager_offer (id, staff_id, organisation_id, kind, monthly_salary, end_day, made_day, expires_day)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?);""", [values["id"], values["staff_id"], values["organisation_id"], values["kind"],
		values["monthly_salary"], values["end_day"], values["made_day"], values["expires_day"]])


func set_offer_status(id: String, status: String) -> bool:
	return db.execute("UPDATE manager_offer SET status = ? WHERE id = ? AND status = 'open';", [status, id])


## Offers nobody answered in time, or from clubs that no longer exist.
func expire_offers(day: int) -> bool:
	return db.execute("""UPDATE manager_offer SET status = 'expired' WHERE status = 'open' AND (expires_day < ?
		OR organisation_id IN (SELECT id FROM organisation WHERE active = 0));""", [day])


## Every offer still open falls away, and so does every application.
func close_search(staff_id: String) -> bool:
	return db.execute("UPDATE manager_offer SET status = 'expired' WHERE status = 'open' AND staff_id = ?;", [staff_id]) \
		and db.execute("DELETE FROM manager_application WHERE staff_id = ?;", [staff_id])


func apply(staff_id: String, org_id: String, day: int) -> bool:
	return db.execute("INSERT OR REPLACE INTO manager_application VALUES (?, ?, ?);", [staff_id, org_id, day])


func withdraw(staff_id: String, org_id: String) -> bool:
	return db.execute("DELETE FROM manager_application WHERE staff_id = ? AND organisation_id = ?;", [staff_id, org_id])


## Clubs the manager has asked for a job: {org_id: day}.
func applications(staff_id: String) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("SELECT * FROM manager_application WHERE staff_id = ?;", [staff_id]):
		found[str(row["organisation_id"])] = int(row["day"])
	return found


## Clubs without a manager, best first, with their reputation.
func vacancies() -> Array[Dictionary]:
	return db.rows("""SELECT o.id, o.name, o.tier, o.region_id, COALESCE(r.value, 0) AS reputation FROM organisation o
		LEFT JOIN organisation_reputation r ON r.organisation_id = o.id WHERE o.active = 1 AND NOT EXISTS
		(SELECT 1 FROM staff_contract c WHERE c.organisation_id = o.id AND c.job = 'manager' AND c.status = 'active')
		ORDER BY o.tier, reputation DESC, o.id;""")


## Whether a human was told something about a club since [param since_day].
func has_heard(human_id: String, org_id: String, since_day: int) -> bool:
	return int(db.scalar("SELECT COUNT(*) FROM world_news WHERE human_id = ? AND organisation_id = ? AND day >= ?;", [human_id, org_id, since_day], 0)) > 0


# --- Matches ---------------------------------------------------------------------------------

## The club's series on [param day], or {}.
func is_played(series_id: int) -> bool:
	return int(db.scalar("SELECT COUNT(*) FROM league_fixture WHERE id = ? AND home_maps IS NOT NULL;", [series_id], 0)) > 0


## Whether a human player plays this series themself, map by map.
func played_by_hand(series_id: int) -> bool:
	return int(db.scalar("SELECT COUNT(*) FROM league_series_map WHERE league_fixture_id = ?;", [series_id], 0)) > 0


func series_on(org_id: String, day: int) -> Dictionary:
	return db.row(_SERIES + "WHERE (f.home_id = ? OR f.away_id = ?) AND f.scheduled_day = ? ORDER BY f.kick_off LIMIT 1;", [org_id, org_id, day])


## The next series still to be played from [param day], or {}.
func next_series(org_id: String, day: int) -> Dictionary:
	return db.row(_SERIES + """WHERE (f.home_id = ? OR f.away_id = ?) AND f.scheduled_day >= ? AND f.home_maps IS NULL
		ORDER BY f.scheduled_day, f.kick_off LIMIT 1;""", [org_id, org_id, day])


func last_series(org_id: String, count: int) -> Array[Dictionary]:
	return db.rows(_SERIES + """WHERE (f.home_id = ? OR f.away_id = ?) AND f.home_maps IS NOT NULL
		ORDER BY f.scheduled_day DESC, f.kick_off DESC LIMIT ?;""", [org_id, org_id, count])


## Maps an organisation has played since [param since], best first: [{map_id, won, played}].
func map_record(org_id: String, since: int) -> Array[Dictionary]:
	return db.rows("""SELECT m.map_id, COUNT(*) AS played, SUM((m.home_rounds > m.away_rounds) = (f.home_id = ?)) AS won
		FROM sim_map m JOIN league_fixture f ON f.id = m.league_fixture_id
		WHERE (f.home_id = ? OR f.away_id = ?) AND f.scheduled_day >= ? GROUP BY m.map_id
		ORDER BY won * 1.0 / COUNT(*) DESC, played DESC, m.map_id;""", [org_id, org_id, org_id, since])


## The best rated of an organisation's present players since [param since], from the records.
func best_players(org_id: String, since: int, least_maps: int, count: int) -> Array[Dictionary]:
	return db.rows("""SELECT p.id, p.nickname, c.role, AVG(s.rating) AS rating, COUNT(*) AS maps
		FROM contract c JOIN player p ON p.id = c.player_id JOIN sim_player_map s ON s.player_id = p.id
		WHERE c.organisation_id = ? AND c.status = 'active' AND s.day >= ? GROUP BY p.id
		HAVING COUNT(*) >= ? ORDER BY rating DESC, p.id LIMIT ?;""", [org_id, since, least_maps, count])


const _SERIES: String = """SELECT f.*, c.name AS competition_name, COALESCE(f.series_length, s.best_of) AS best_of, h.name AS home_name, a.name AS away_name FROM league_fixture f
	JOIN league_season s ON s.competition_id = f.competition_id AND s.season_year = f.season_year
	JOIN competition c ON c.id = f.competition_id JOIN organisation h ON h.id = f.home_id JOIN organisation a ON a.id = f.away_id """
