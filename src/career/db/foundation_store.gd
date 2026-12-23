class_name FoundationStore
extends RefCounted
## The world around the players: cities, venues, clubs (what stands behind an organisation), staff,
## earlier careers and the amateur scene. The same tables exist in a world database and in a save
## ([constant TABLES]), so content made for one can be copied into the other as it is.
##
## True staff abilities and an amateur's level and ceiling are hidden; `believed` is what the world
## thinks, and the only one shown.

## Creation order (later tables refer to earlier ones).
const NAMES: Array[String] = ["city", "venue", "competition_venue", "club", "staff", "staff_ability", "staff_contract",
	"past_club", "amateur"]

const TABLES: PackedStringArray = [
	"""CREATE TABLE city (
		id TEXT PRIMARY KEY,
		name TEXT NOT NULL,
		nation_id TEXT NOT NULL
	) WITHOUT ROWID;""",
	"""CREATE TABLE venue (
		id TEXT PRIMARY KEY,
		name TEXT NOT NULL UNIQUE,
		city_id TEXT NOT NULL REFERENCES city(id),
		capacity INTEGER NOT NULL CHECK (capacity > 0)
	) WITHOUT ROWID;""",
	"""CREATE TABLE competition_venue (
		competition_id TEXT PRIMARY KEY REFERENCES competition(id) ON DELETE CASCADE,
		venue_id TEXT NOT NULL REFERENCES venue(id)
	) WITHOUT ROWID;""",
	"""CREATE TABLE club (
		organisation_id TEXT PRIMARY KEY REFERENCES organisation(id) ON DELETE CASCADE,
		city_id TEXT NOT NULL REFERENCES city(id),
		owner_name TEXT NOT NULL,
		owner_kind TEXT NOT NULL CHECK (owner_kind IN ('founder', 'investor', 'company', 'community')),
		ambition INTEGER NOT NULL CHECK (ambition BETWEEN 1 AND 20),
		patience INTEGER NOT NULL CHECK (patience BETWEEN 1 AND 20),
		youth_focus INTEGER NOT NULL CHECK (youth_focus BETWEEN 1 AND 20),
		training_level INTEGER NOT NULL CHECK (training_level BETWEEN 1 AND 20),
		analysis_level INTEGER NOT NULL CHECK (analysis_level BETWEEN 1 AND 20),
		wellbeing_level INTEGER NOT NULL CHECK (wellbeing_level BETWEEN 1 AND 20),
		youth_level INTEGER NOT NULL CHECK (youth_level BETWEEN 1 AND 20),
		fans INTEGER NOT NULL CHECK (fans >= 0)
	) WITHOUT ROWID;""",
	"""CREATE TABLE staff (
		id TEXT PRIMARY KEY,
		first_name TEXT NOT NULL,
		last_name TEXT NOT NULL,
		nation_id TEXT NOT NULL,
		birth_day INTEGER NOT NULL,
		job TEXT NOT NULL,
		player_id TEXT UNIQUE REFERENCES player(id),
		reputation INTEGER NOT NULL CHECK (reputation BETWEEN 0 AND 100),
		ambition INTEGER NOT NULL CHECK (ambition BETWEEN 1 AND 20),
		loyalty INTEGER NOT NULL CHECK (loyalty BETWEEN 1 AND 20),
		professionalism INTEGER NOT NULL CHECK (professionalism BETWEEN 1 AND 20),
		temperament INTEGER NOT NULL CHECK (temperament BETWEEN 1 AND 20),
		youth_trust INTEGER NOT NULL CHECK (youth_trust BETWEEN 1 AND 20),
		status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'retired')),
		created_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"""CREATE TABLE staff_ability (
		staff_id TEXT NOT NULL REFERENCES staff(id) ON DELETE CASCADE,
		ability TEXT NOT NULL,
		value INTEGER NOT NULL CHECK (value BETWEEN 1 AND 100),
		believed INTEGER NOT NULL CHECK (believed BETWEEN 1 AND 100),
		PRIMARY KEY (staff_id, ability)
	) WITHOUT ROWID;""",
	"""CREATE TABLE staff_contract (
		id TEXT PRIMARY KEY,
		staff_id TEXT NOT NULL REFERENCES staff(id),
		organisation_id TEXT NOT NULL REFERENCES organisation(id),
		job TEXT NOT NULL,
		monthly_salary INTEGER NOT NULL CHECK (monthly_salary >= 0),
		start_day INTEGER NOT NULL,
		end_day INTEGER NOT NULL,
		status TEXT NOT NULL CHECK (status IN ('active', 'expired', 'terminated')),
		CHECK (end_day >= start_day)
	) WITHOUT ROWID;""",
	"CREATE UNIQUE INDEX staff_contract_one_active ON staff_contract(staff_id) WHERE status = 'active';",
	"CREATE UNIQUE INDEX staff_contract_one_job ON staff_contract(organisation_id, job) WHERE status = 'active';",
	"""CREATE TABLE past_club (
		person_id TEXT NOT NULL,
		start_day INTEGER NOT NULL,
		end_day INTEGER NOT NULL,
		organisation_id TEXT NOT NULL REFERENCES organisation(id),
		job TEXT NOT NULL,
		PRIMARY KEY (person_id, start_day),
		CHECK (end_day > start_day)
	) WITHOUT ROWID;""",
	"""CREATE TABLE amateur (
		id TEXT PRIMARY KEY,
		first_name TEXT NOT NULL,
		last_name TEXT NOT NULL,
		nickname TEXT NOT NULL,
		nation_id TEXT NOT NULL,
		birth_day INTEGER NOT NULL,
		role TEXT NOT NULL,
		level REAL NOT NULL CHECK (level BETWEEN 1 AND 100),
		ceiling INTEGER NOT NULL CHECK (ceiling BETWEEN 1 AND 100),
		believed INTEGER NOT NULL CHECK (believed BETWEEN 1 AND 100),
		dedication INTEGER NOT NULL CHECK (dedication BETWEEN 1 AND 20)
	) WITHOUT ROWID;""",
]

const _STAFF_ROW: String = """SELECT s.*, c.id AS contract_id, c.organisation_id, c.job AS current_job, c.monthly_salary,
	c.start_day, c.end_day, o.name AS org_name, o.tier FROM staff s
	LEFT JOIN staff_contract c ON c.staff_id = s.id AND c.status = 'active'
	LEFT JOIN organisation o ON o.id = c.organisation_id"""

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


func count(table: String) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM %s;" % table, [], 0)) if NAMES.has(table) else 0


## Every row of one of [constant NAMES], in key order.
func table_rows(table: String) -> Array[Dictionary]:
	if not NAMES.has(table):
		return []
	var key := "1, 2" if table in ["staff_ability", "past_club"] else "1"
	return db.rows("SELECT * FROM %s ORDER BY %s;" % [table, key])


## Inserts [param values] ({column: value}) into one of [constant NAMES].
func insert(table: String, values: Dictionary) -> bool:
	if not NAMES.has(table):
		return false
	var marks: PackedStringArray = []
	marks.resize(values.size())
	marks.fill("?")
	return db.execute("INSERT INTO %s (%s) VALUES (%s);" % [table, ", ".join(PackedStringArray(values.keys())), ", ".join(marks)],
		values.values())


# --- Clubs and places ------------------------------------------------------------------------

## The club behind an organisation with its city ({} when unknown).
func club(org_id: String) -> Dictionary:
	return db.row("""SELECT c.*, t.name AS city_name, t.nation_id FROM club c JOIN city t ON t.id = c.city_id
		WHERE c.organisation_id = ?;""", [org_id])


## Active organisations without a club: id, name, region_id, tier, founded_day, reputation.
func organisations_without_club() -> Array[Dictionary]:
	return db.rows("""SELECT o.id, o.region_id, o.tier, o.founded_day, COALESCE(r.value, 0) AS reputation FROM organisation o
		LEFT JOIN organisation_reputation r ON r.organisation_id = o.id
		LEFT JOIN club c ON c.organisation_id = o.id WHERE c.organisation_id IS NULL ORDER BY o.id;""")


func set_fans(org_id: String, fans: int) -> bool:
	return db.execute("UPDATE club SET fans = ? WHERE organisation_id = ?;", [maxi(fans, 0), org_id])


## A venue with its city: id, name, capacity, city_name, nation_id, or {}.
func venue(venue_id: String) -> Dictionary:
	return db.row("""SELECT v.id, v.name, v.capacity, t.name AS city_name, t.nation_id FROM venue v
		JOIN city t ON t.id = v.city_id WHERE v.id = ?;""", [venue_id])


## Where a competition is hosted: id, name, capacity, city_name, nation_id ({} when it is played online).
func host_venue(competition_id: String) -> Dictionary:
	return db.row("""SELECT v.id, v.name, v.capacity, t.name AS city_name, t.nation_id FROM competition_venue cv
		JOIN venue v ON v.id = cv.venue_id JOIN city t ON t.id = v.city_id WHERE cv.competition_id = ?;""", [competition_id])


# --- Staff -----------------------------------------------------------------------------------

## One staff member with their current contract (contract columns null between jobs), or {}.
func staff_member(staff_id: String) -> Dictionary:
	return db.row(_STAFF_ROW + " WHERE s.id = ?;", [staff_id])


## The staff member a former player became, or {}.
func staff_of_player(player_id: String) -> Dictionary:
	return db.row(_STAFF_ROW + " WHERE s.player_id = ?;", [player_id])


func active_staff() -> Array[Dictionary]:
	return db.rows(_STAFF_ROW + " WHERE s.status = 'active' ORDER BY s.reputation DESC, s.id;")


func staff_at(org_id: String) -> Array[Dictionary]:
	return db.rows(_STAFF_ROW + " WHERE c.organisation_id = ? ORDER BY c.monthly_salary DESC, s.id;", [org_id])


## Everyone's abilities: {staff_id: {ability: value}}; [param believed]: what the world thinks instead.
func staff_abilities(believed: bool) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for found: Dictionary in db.rows("SELECT staff_id, ability, %s AS value FROM staff_ability;" % ("believed" if believed else "value")):
		(result.get_or_add(str(found["staff_id"]), {}) as Dictionary)[StringName(str(found["ability"]))] = int(found["value"])
	return result


func believed_abilities(staff_id: String) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for found: Dictionary in db.rows("SELECT ability, believed FROM staff_ability WHERE staff_id = ?;", [staff_id]):
		result[StringName(str(found["ability"]))] = int(found["believed"])
	return result


## Every job held in this career, newest first.
func staff_contracts(staff_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT c.*, o.name AS org_name FROM staff_contract c JOIN organisation o ON o.id = c.organisation_id
		WHERE c.staff_id = ? ORDER BY c.start_day DESC;""", [staff_id])


## Contracts that have run out by [param day].
func staff_contracts_ending(day: int) -> Array[Dictionary]:
	return db.rows(_STAFF_ROW + " WHERE c.end_day <= ? ORDER BY s.id;", [day])


## Closes a job. A contract that ran out keeps its end date; an early exit ends today.
func end_staff_contract(contract_id: String, status: String, day: int) -> bool:
	return db.execute("""UPDATE staff_contract SET status = ?, end_day = MAX(start_day, MIN(end_day, ?))
		WHERE id = ? AND status = 'active';""", [status, day, contract_id])


func extend_staff_contract(contract_id: String, end_day: int, monthly_salary: int) -> bool:
	return db.execute("UPDATE staff_contract SET end_day = ?, monthly_salary = ? WHERE id = ? AND status = 'active';",
		[end_day, monthly_salary, contract_id])


func set_staff_job(staff_id: String, job: StringName) -> bool:
	return db.execute("UPDATE staff SET job = ? WHERE id = ?;", [String(job), staff_id])


func set_staff_reputation(staff_id: String, value: int) -> bool:
	return db.execute("UPDATE staff SET reputation = ? WHERE id = ?;", [clampi(value, 0, 100), staff_id])


func retire_staff(staff_id: String) -> bool:
	return db.execute("UPDATE staff SET status = 'retired' WHERE id = ?;", [staff_id])


## Monthly staff wages of every organisation: {org_id: total}.
func staff_wages() -> Dictionary[String, int]:
	var bills: Dictionary[String, int] = {}
	for found: Dictionary in db.rows("""SELECT organisation_id, SUM(monthly_salary) AS total FROM staff_contract
			WHERE status = 'active' GROUP BY organisation_id;"""):
		bills[str(found["organisation_id"])] = int(found["total"])
	return bills


# --- Earlier careers -------------------------------------------------------------------------

## Clubs a player or staff member was at before this world's story began, newest first.
func past_clubs(person_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT p.*, o.name AS org_name FROM past_club p JOIN organisation o ON o.id = p.organisation_id
		WHERE p.person_id = ? ORDER BY p.start_day DESC;""", [person_id])


# --- The amateur scene -----------------------------------------------------------------------

func set_amateur_level(id: String, level: float, believed: int) -> bool:
	return db.execute("UPDATE amateur SET level = ?, believed = ? WHERE id = ?;", [clampf(level, 1.0, 100.0), clampi(believed, 1, 100), id])


## One amateur, or {}.
func amateur(id: String) -> Dictionary:
	return db.row("SELECT * FROM amateur WHERE id = ?;", [id])


func remove_amateur(id: String) -> bool:
	return db.execute("DELETE FROM amateur WHERE id = ?;", [id])


## Amateurs the world thinks most promising, born on or before [param born_by]: how good they look for
## their age, each year younger being worth [param youth] rating points.
func best_amateurs(limit: int, born_by: int, youth: float) -> Array[Dictionary]:
	return db.rows("SELECT * FROM amateur WHERE birth_day <= ? ORDER BY believed + birth_day * ? DESC, id LIMIT ?;",
		[born_by, youth / GameDate.DAYS_PER_YEAR, limit])


## Every name in use, lower case, so new people get one of their own.
func used_nicknames() -> Dictionary[String, bool]:
	var used: Dictionary[String, bool] = {}
	for found: Dictionary in db.rows("SELECT nickname FROM player UNION ALL SELECT nickname FROM amateur;"):
		used[str(found["nickname"]).to_lower()] = true
	return used
