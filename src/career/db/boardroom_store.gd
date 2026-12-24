class_name BoardroomStore
extends RefCounted
## The business behind each organisation: its sponsors, what the owner plans and expects, building
## work at the club, and the young players in its academy. Reached as [member CareerRepository.board].

const TABLES: PackedStringArray = [
	"""CREATE TABLE sponsor (
		id TEXT PRIMARY KEY,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		name TEXT NOT NULL,
		kind TEXT NOT NULL CHECK (kind IN ('main', 'partner')),
		monthly INTEGER NOT NULL CHECK (monthly >= 0),
		start_day INTEGER NOT NULL,
		end_day INTEGER NOT NULL,
		target INTEGER NOT NULL CHECK (target > 0),
		bonus INTEGER NOT NULL CHECK (bonus >= 0),
		status TEXT NOT NULL CHECK (status IN ('active', 'ended')),
		CHECK (end_day > start_day)
	) WITHOUT ROWID;""",
	"CREATE INDEX sponsor_by_organisation ON sponsor(organisation_id, status);",
	"""CREATE TABLE club_plan (
		organisation_id TEXT PRIMARY KEY REFERENCES organisation(id) ON DELETE CASCADE,
		target INTEGER NOT NULL CHECK (target > 0),
		wage_budget INTEGER NOT NULL,
		transfer_budget INTEGER NOT NULL,
		planned_day INTEGER NOT NULL,
		debt_months INTEGER NOT NULL DEFAULT 0,
		rescued_day INTEGER NOT NULL DEFAULT -10000
	) WITHOUT ROWID;""",
	"""CREATE TABLE facility_work (
		organisation_id TEXT PRIMARY KEY REFERENCES organisation(id) ON DELETE CASCADE,
		facility TEXT NOT NULL,
		cost INTEGER NOT NULL,
		start_day INTEGER NOT NULL,
		done_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"""CREATE TABLE academy_place (
		amateur_id TEXT PRIMARY KEY REFERENCES amateur(id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		since_day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"CREATE INDEX academy_by_organisation ON academy_place(organisation_id);",
]
## Meetings of a human manager with the owner ([Boardroom]), what their scouts look for and whom they have named ([ScoutBrief]).
const MEETINGS: PackedStringArray = [
	"""CREATE TABLE board_meeting (
		id INTEGER PRIMARY KEY,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		staff_id TEXT NOT NULL REFERENCES staff(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		about TEXT NOT NULL CHECK (about IN ('transfers', 'wages', 'build', 'goal')),
		granted INTEGER NOT NULL CHECK (granted IN (0, 1)),
		text TEXT NOT NULL
	);""",
	"CREATE INDEX board_meeting_by_club ON board_meeting(organisation_id, staff_id, day);",
	"""CREATE TABLE scout_brief (
		organisation_id TEXT PRIMARY KEY REFERENCES organisation(id) ON DELETE CASCADE,
		role TEXT NOT NULL DEFAULT '',
		region_id TEXT NOT NULL DEFAULT '',
		max_age INTEGER NOT NULL DEFAULT 0,
		easy INTEGER NOT NULL DEFAULT 0 CHECK (easy IN (0, 1)),
		day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	"""CREATE TABLE scout_tip (
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		PRIMARY KEY (organisation_id, player_id)
	) WITHOUT ROWID;""",
]
const FACILITIES: Array[String] = ["training_level", "analysis_level", "wellbeing_level", "youth_level"]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


# --- Sponsors --------------------------------------------------------------------------------

## Running deals of one organisation, the biggest first.
func sponsors(org_id: String) -> Array[Dictionary]:
	return db.rows("SELECT * FROM sponsor WHERE organisation_id = ? AND status = 'active' ORDER BY monthly DESC, id;", [org_id])


## Every running deal by organisation: {org_id: [row]}.
func all_sponsors() -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for row: Dictionary in db.rows("SELECT * FROM sponsor WHERE status = 'active' ORDER BY id;"):
		(found.get_or_add(str(row["organisation_id"]), []) as Array).append(row)
	return found


func insert_sponsor(deal: Dictionary) -> bool:
	return db.execute("INSERT INTO sponsor VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'active');", [deal["id"], deal["organisation_id"], deal["name"],
		deal["kind"], deal["monthly"], deal["start_day"], deal["end_day"], deal["target"], deal["bonus"]])


func end_sponsor(id: String) -> bool:
	return db.execute("UPDATE sponsor SET status = 'ended' WHERE id = ?;", [id])


# --- Plans -----------------------------------------------------------------------------------

func plans() -> Dictionary[String, Dictionary]:
	return _by_organisation(db.rows("SELECT * FROM club_plan;"))


func plan(org_id: String) -> Dictionary:
	return db.row("SELECT * FROM club_plan WHERE organisation_id = ?;", [org_id])


func set_plan(org_id: String, target: int, wage_budget: int, transfer_budget: int, day: int) -> bool:
	return db.execute("""INSERT INTO club_plan (organisation_id, target, wage_budget, transfer_budget, planned_day) VALUES (?, ?, ?, ?, ?)
		ON CONFLICT(organisation_id) DO UPDATE SET target = excluded.target, wage_budget = excluded.wage_budget,
			transfer_budget = excluded.transfer_budget, planned_day = excluded.planned_day;""",
		[org_id, maxi(target, 1), maxi(wage_budget, 0), maxi(transfer_budget, 0), day])


func set_trouble(org_id: String, debt_months: int, rescued_day: int) -> bool:
	return db.execute("UPDATE club_plan SET debt_months = ?, rescued_day = ? WHERE organisation_id = ?;", [debt_months, rescued_day, org_id])


## Moves the transfer budget by [param amount]; organisations without a plan have none to move.
func add_transfer_budget(org_id: String, amount: int) -> bool:
	return db.execute("UPDATE club_plan SET transfer_budget = MAX(transfer_budget + ?, 0) WHERE organisation_id = ?;", [amount, org_id])


## Moves both budgets; neither goes below nothing.
func change_budgets(org_id: String, transfers: int, wages: int) -> bool:
	return db.execute("UPDATE club_plan SET transfer_budget = MAX(transfer_budget + ?, 0), wage_budget = MAX(wage_budget + ?, 0) WHERE organisation_id = ?;", [transfers, wages, org_id])


func add_meeting(org_id: String, staff_id: String, day: int, about: String, granted: bool, text: String) -> bool:
	return db.execute("INSERT INTO board_meeting (organisation_id, staff_id, day, about, granted, text) VALUES (?, ?, ?, ?, ?, ?);", [org_id, staff_id, day, about, 1 if granted else 0, text])


## What a manager asked the owner for, the latest first: day, about, granted, text.
func meetings(org_id: String, staff_id: String, count: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM board_meeting WHERE organisation_id = ? AND staff_id = ? ORDER BY id DESC LIMIT ?;", [org_id, staff_id, count])


func last_meeting(org_id: String, staff_id: String) -> Dictionary:
	var found := meetings(org_id, staff_id, 1)
	return {} if found.is_empty() else found[0]


## Money in and out of the last [param count] months up to [param day], the oldest first: {label, came, went}.
func months(org_id: String, day: int, count: int) -> Array[Dictionary]:
	var last := GameDate.month_and_day(day)
	var found: Array[Dictionary] = []
	var month := (GameDate.year_of(day) - 1) * 12 + last.x
	var from := maxi(month - count + 1, 0)
	for index: int in range(from, month + 1):
		found.append({"label": GameDate.MONTH_NAMES[index % 12], "came": 0, "went": 0})
	@warning_ignore("integer_division")
	var first_day := GameDate.make(from / 12 + 1, from % 12 + 1, 1)
	for row: Dictionary in db.rows("""SELECT day, SUM(MAX(amount, 0)) AS came, -SUM(MIN(amount, 0)) AS went FROM finance_ledger
			WHERE organisation_id = ? AND kind <> 'opening' AND day BETWEEN ? AND ? GROUP BY day;""", [org_id, first_day, day]):
		var at := (GameDate.year_of(int(row["day"])) - 1) * 12 + GameDate.month_and_day(int(row["day"])).x - from
		found[at]["came"] = int(found[at]["came"]) + int(row["came"])
		found[at]["went"] = int(found[at]["went"]) + int(row["went"])
	return found


# --- What scouts look for --------------------------------------------------------------------

func brief(org_id: String) -> Dictionary:
	return db.row("SELECT * FROM scout_brief WHERE organisation_id = ?;", [org_id])


func set_brief(org_id: String, role: String, region_id: String, max_age: int, easy: bool, day: int) -> bool:
	return db.execute("INSERT OR REPLACE INTO scout_brief VALUES (?, ?, ?, ?, ?, ?);", [org_id, role, region_id, max_age, 1 if easy else 0, day])


func clear_brief(org_id: String) -> bool:
	return db.execute("DELETE FROM scout_brief WHERE organisation_id = ?;", [org_id])


## Players the staff have already named: {player_id: day}.
func tips(org_id: String) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("SELECT player_id, day FROM scout_tip WHERE organisation_id = ?;", [org_id]):
		found[str(row["player_id"])] = int(row["day"])
	return found


func add_tip(org_id: String, player_id: String, day: int) -> bool:
	return db.execute("INSERT OR IGNORE INTO scout_tip VALUES (?, ?, ?);", [org_id, player_id, day])


func set_owner(org_id: String, name: String, kind: String, ambition: int, patience: int) -> bool:
	return db.execute("UPDATE club SET owner_name = ?, owner_kind = ?, ambition = ?, patience = ? WHERE organisation_id = ?;",
		[name, kind, clampi(ambition, 1, 20), clampi(patience, 1, 20), org_id])


# --- Facilities ------------------------------------------------------------------------------

func works() -> Dictionary[String, Dictionary]:
	return _by_organisation(db.rows("SELECT * FROM facility_work;"))


func work_at(org_id: String) -> Dictionary:
	return db.row("SELECT * FROM facility_work WHERE organisation_id = ?;", [org_id])


func start_work(org_id: String, facility: String, cost: int, day: int, done_day: int) -> bool:
	return db.execute("INSERT INTO facility_work VALUES (?, ?, ?, ?, ?);", [org_id, facility, cost, day, done_day])


func finish_work(org_id: String) -> bool:
	return db.execute("DELETE FROM facility_work WHERE organisation_id = ?;", [org_id])


func change_facility(org_id: String, facility: String, step: int) -> bool:
	return FACILITIES.has(facility) and db.execute("UPDATE club SET %s = MIN(MAX(%s + ?, 1), 20) WHERE organisation_id = ?;" % [facility, facility], [step, org_id])


# --- Academies -------------------------------------------------------------------------------

## Who is in an academy: {amateur_id: organisation_id}.
func academy_places() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for row: Dictionary in db.rows("SELECT amateur_id, organisation_id FROM academy_place;"):
		found[str(row["amateur_id"])] = str(row["organisation_id"])
	return found


## One organisation's academy players, the best first: amateur rows with since_day.
func academy(org_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT a.*, p.since_day FROM academy_place p JOIN amateur a ON a.id = p.amateur_id
		WHERE p.organisation_id = ? ORDER BY a.believed DESC, a.id;""", [org_id])


func join_academy(amateur_id: String, org_id: String, day: int) -> bool:
	return db.execute("INSERT INTO academy_place VALUES (?, ?, ?);", [amateur_id, org_id, day])


func leave_academy(amateur_id: String) -> bool:
	return db.execute("DELETE FROM academy_place WHERE amateur_id = ?;", [amateur_id])


# --- The end of a club -----------------------------------------------------------------------

## Unplayed series, unfinished seasons aside, that still need the organisation.
func open_series(org_id: String) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM league_fixture WHERE home_maps IS NULL AND (home_id = ? OR away_id = ?);", [org_id, org_id], 0)) \
		+ int(db.scalar("""SELECT COUNT(*) FROM league_entrant e WHERE e.organisation_id = ? AND NOT EXISTS (SELECT 1 FROM league_record r
			WHERE r.competition_id = e.competition_id AND r.season_year = e.season_year);""", [org_id], 0))


## Takes a club out of the world's life. Its history stays.
func close_club(org_id: String, day: int) -> bool:
	return db.execute("UPDATE organisation SET active = 0 WHERE id = ?;", [org_id]) \
		and db.execute("DELETE FROM academy_place WHERE organisation_id = ?;", [org_id]) \
		and db.execute("DELETE FROM facility_work WHERE organisation_id = ?;", [org_id]) \
		and db.execute("UPDATE sponsor SET status = 'ended' WHERE organisation_id = ?;", [org_id]) \
		and db.execute("DELETE FROM team_session WHERE day >= ? AND (organisation_id = ? OR partner_id = ?);", [day, org_id, org_id]) \
		and db.execute("UPDATE staff_contract SET status = 'terminated', end_day = MAX(start_day, MIN(end_day, ?)) WHERE organisation_id = ? AND status = 'active';", [day, org_id]) \
		and db.execute("UPDATE career_offer SET status = 'withdrawn', resolved_day = ? WHERE organisation_id = ? AND status = 'pending';", [day, org_id])


func organisation_names() -> Dictionary[String, bool]:
	var used: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("SELECT name FROM organisation;"):
		used[str(row["name"])] = true
	return used


static func _by_organisation(rows: Array[Dictionary]) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for row: Dictionary in rows:
		found[str(row["organisation_id"])] = row
	return found
