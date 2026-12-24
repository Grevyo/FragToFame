class_name NationStore
extends RefCounted
## National teams ([NationTeams]) and the Nations Cup ([NationsCup]): coaches, squads, and every series played for a country.
## Reached as [member CareerRepository.nations]. Nations are the ids of [constant CareerCatalog.NATIONS].

const TABLES: PackedStringArray = [
	"""CREATE TABLE nation_team (
		nation_id TEXT PRIMARY KEY,
		points REAL NOT NULL,
		coach_id TEXT REFERENCES staff(id) ON DELETE SET NULL,
		coach_since INTEGER NOT NULL DEFAULT -1,
		coach_points REAL NOT NULL DEFAULT 0,
		asked_id TEXT,
		asked_day INTEGER NOT NULL DEFAULT -1
	) WITHOUT ROWID;""",
	"""CREATE TABLE nation_entry (
		year INTEGER NOT NULL,
		nation_id TEXT NOT NULL,
		seed INTEGER NOT NULL,
		qualifying TEXT NOT NULL DEFAULT '',
		grp TEXT NOT NULL DEFAULT '',
		result TEXT NOT NULL DEFAULT '',
		PRIMARY KEY (year, nation_id)
	) WITHOUT ROWID;""",
	"""CREATE TABLE nation_squad (
		year INTEGER NOT NULL,
		event TEXT NOT NULL CHECK (event IN ('qualifying', 'finals')),
		nation_id TEXT NOT NULL,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		starter INTEGER NOT NULL CHECK (starter IN (0, 1)),
		status TEXT NOT NULL DEFAULT 'in' CHECK (status IN ('in', 'called', 'refused')),
		PRIMARY KEY (year, event, nation_id, player_id)
	) WITHOUT ROWID;""",
	"CREATE INDEX nation_squad_by_player ON nation_squad(player_id, year);",
	"""CREATE TABLE nation_series (
		id INTEGER PRIMARY KEY,
		year INTEGER NOT NULL,
		event TEXT NOT NULL,
		stage TEXT NOT NULL,
		grp TEXT NOT NULL DEFAULT '',
		slot INTEGER NOT NULL,
		day INTEGER NOT NULL,
		kick_off INTEGER NOT NULL,
		best_of INTEGER NOT NULL CHECK (best_of IN (1, 3, 5)),
		home_id TEXT NOT NULL,
		away_id TEXT NOT NULL,
		home_maps INTEGER,
		away_maps INTEGER,
		CHECK (home_id <> away_id),
		CHECK ((home_maps IS NULL) = (away_maps IS NULL))
	);""",
	"CREATE INDEX nation_series_open ON nation_series(day) WHERE home_maps IS NULL;",
	# match_key: the career fixture a human plays the map in, or N<series>:<map>. It is what the players' lines are kept under.
	"""CREATE TABLE nation_map (
		series_id INTEGER NOT NULL REFERENCES nation_series(id) ON DELETE CASCADE,
		map_number INTEGER NOT NULL,
		map_id TEXT NOT NULL,
		match_key TEXT NOT NULL UNIQUE,
		human_id TEXT NOT NULL DEFAULT '',
		human_home INTEGER NOT NULL DEFAULT 0,
		home_rounds INTEGER,
		away_rounds INTEGER,
		PRIMARY KEY (series_id, map_number)
	) WITHOUT ROWID;""",
	"""CREATE TABLE nation_cap (
		series_id INTEGER NOT NULL REFERENCES nation_series(id) ON DELETE CASCADE,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		nation_id TEXT NOT NULL,
		PRIMARY KEY (series_id, player_id)
	) WITHOUT ROWID;""",
	"CREATE INDEX nation_cap_by_player ON nation_cap(player_id);",
	"""CREATE TABLE nations_cup (
		year INTEGER PRIMARY KEY,
		winner_id TEXT NOT NULL,
		runner_up_id TEXT NOT NULL,
		coach_id TEXT,
		mvp_id TEXT REFERENCES player(id) ON DELETE SET NULL,
		mvp_rating REAL NOT NULL DEFAULT 0,
		day INTEGER NOT NULL
	) WITHOUT ROWID;""",
	# Only maps for a club count as such: simulated matchmaking and matches for a country are kept in the same table.
	"DROP VIEW club_map_line;",
]
## Everybody's rating on every map played for a country, simulated or played by a human.
const _LINES: String = """SELECT m.series_id, m.map_number, s.player_id, s.rating, s.kills, s.deaths FROM nation_map m JOIN sim_player_map s ON s.career_fixture_id = m.match_key
	UNION ALL SELECT m.series_id, m.map_number, r.player_id, r.rating, json_extract(t.counts_json, '$.kills'), json_extract(t.counts_json, '$.deaths') FROM nation_map m
		JOIN career_match_rating r ON r.fixture_id = m.match_key JOIN career_match_stat t ON t.fixture_id = r.fixture_id AND t.player_id = r.player_id
		WHERE NOT EXISTS (SELECT 1 FROM sim_player_map z WHERE z.career_fixture_id = m.match_key)"""

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


# --- Teams and coaches ---------------------------------------------------------------------------

## Active professionals of every nation: {nation_id: [{player_id, nickname, role, is_human, reputation, rating (believed), org_id, org_name, form_maps, form}]}.
func professionals(since_day: int) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for row: Dictionary in db.rows("""SELECT p.id AS player_id, p.nickname, p.nation_id, p.preferred_role AS role, p.is_human, COALESCE(r.value, 0) AS reputation,
			COALESCE((SELECT AVG(v.value) FROM player_perceived v WHERE v.player_id = p.id), 0) AS rating, COALESCE(o.id, '') AS org_id, COALESCE(o.name, '') AS org_name,
			COALESCE(f.maps, 0) AS form_maps, COALESCE(f.rating, 1.0) AS form
		FROM player p LEFT JOIN player_reputation r ON r.player_id = p.id LEFT JOIN contract c ON c.player_id = p.id AND c.status = 'active'
			LEFT JOIN organisation o ON o.id = c.organisation_id
			LEFT JOIN (SELECT player_id, COUNT(*) AS maps, AVG(rating) AS rating FROM club_map_line WHERE day >= ? GROUP BY player_id) f ON f.player_id = p.id
		WHERE p.status = 'active' AND (p.is_human = 0 OR o.id IS NOT NULL) ORDER BY p.nation_id, p.id;""", [since_day]):
		(found.get_or_add(str(row["nation_id"]), []) as Array).append(row)
	return found


## Every national team, the best first: nation_id, points, coach_id, coach_name, coach_since, coach_points, asked_id, asked_day.
func teams() -> Array[Dictionary]:
	return db.rows("""SELECT n.*, COALESCE(s.first_name || ' ' || s.last_name, '') AS coach_name FROM nation_team n LEFT JOIN staff s ON s.id = n.coach_id
		ORDER BY n.points DESC, n.nation_id;""")


func team(nation_id: String) -> Dictionary:
	return db.row("""SELECT n.*, COALESCE(s.first_name || ' ' || s.last_name, '') AS coach_name FROM nation_team n LEFT JOIN staff s ON s.id = n.coach_id
		WHERE n.nation_id = ?;""", [nation_id])


func add_team(nation_id: String, points: float) -> bool:
	return db.execute("INSERT OR IGNORE INTO nation_team (nation_id, points) VALUES (?, ?);", [nation_id, points])


func set_points(nation_id: String, points: float) -> bool:
	return db.execute("UPDATE nation_team SET points = ? WHERE nation_id = ?;", [points, nation_id])


## [param staff_id] "" leaves the place empty.
func set_coach(nation_id: String, staff_id: String, day: int) -> bool:
	return db.execute("UPDATE nation_team SET coach_id = ?, coach_since = ?, coach_points = points, asked_id = NULL, asked_day = -1 WHERE nation_id = ?;",
		[null if staff_id.is_empty() else staff_id, day, nation_id])


func ask(nation_id: String, staff_id: String, day: int) -> bool:
	return db.execute("UPDATE nation_team SET asked_id = ?, asked_day = ? WHERE nation_id = ?;", [null if staff_id.is_empty() else staff_id, day, nation_id])


## The nation [param staff_id] coaches, or "".
func coached_by(staff_id: String) -> String:
	return "" if staff_id.is_empty() else str(db.scalar("SELECT nation_id FROM nation_team WHERE coach_id = ?;", [staff_id], ""))


## The nation that wants [param staff_id] as its coach: {nation_id, asked_day}, or {}.
func asking(staff_id: String) -> Dictionary:
	return {} if staff_id.is_empty() else db.row("SELECT nation_id, asked_day FROM nation_team WHERE asked_id = ?;", [staff_id])


## Managers and coaches of a nation who do not coach one yet, the best known first: staff_id, name, reputation, is_human.
func possible_coaches(nation_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT s.id AS staff_id, s.first_name || ' ' || s.last_name AS name, s.reputation, EXISTS (SELECT 1 FROM human_manager h WHERE h.staff_id = s.id) AS is_human
		FROM staff s WHERE s.status = 'active' AND s.nation_id = ? AND s.job IN ('manager', 'coach') AND NOT EXISTS (SELECT 1 FROM nation_team t WHERE t.coach_id = s.id)
		ORDER BY s.reputation DESC, s.id;""", [nation_id])


# --- Squads --------------------------------------------------------------------------------------

func call_up(year: int, event: String, nation_id: String, player_id: String, starter: bool, status: String) -> bool:
	return db.execute("INSERT OR REPLACE INTO nation_squad VALUES (?, ?, ?, ?, ?, ?);", [year, event, nation_id, player_id, 1 if starter else 0, status])


func leave_out(year: int, event: String, nation_id: String, player_id: String) -> bool:
	return db.execute("DELETE FROM nation_squad WHERE year = ? AND event = ? AND nation_id = ? AND player_id = ?;", [year, event, nation_id, player_id])


## A squad with who said no left out unless [param everyone]: player_id, nickname, role, is_human, starter, status, org_id, org_name, reputation, caps.
func squad(year: int, event: String, nation_id: String, everyone: bool = false) -> Array[Dictionary]:
	return db.rows("""SELECT q.player_id, p.nickname, p.preferred_role AS role, p.is_human, q.starter, q.status, COALESCE(o.id, '') AS org_id, COALESCE(o.name, '') AS org_name,
			COALESCE(r.value, 0) AS reputation, (SELECT COUNT(*) FROM nation_cap k WHERE k.player_id = q.player_id) AS caps
		FROM nation_squad q JOIN player p ON p.id = q.player_id LEFT JOIN player_reputation r ON r.player_id = p.id
			LEFT JOIN contract c ON c.player_id = p.id AND c.status = 'active' LEFT JOIN organisation o ON o.id = c.organisation_id
		WHERE q.year = ? AND q.event = ? AND q.nation_id = ? AND (? OR q.status <> 'refused') ORDER BY q.starter DESC, reputation DESC, p.id;""", [year, event, nation_id, 1 if everyone else 0])


## The newest squad a nation named: {year, event}, or {}.
func latest_squad(nation_id: String) -> Dictionary:
	return db.row("SELECT year, event FROM nation_squad WHERE nation_id = ? ORDER BY year DESC, event = 'finals' DESC LIMIT 1;", [nation_id])


## Call-ups that wait for a human's answer: year, event, nation_id, player_id.
func unanswered(player_id: String = "") -> Array[Dictionary]:
	return db.rows("SELECT year, event, nation_id, player_id FROM nation_squad WHERE status = 'called' AND (? = '' OR player_id = ?);", [player_id, player_id])


func answer(call: Dictionary, status: String) -> bool:
	return db.execute("UPDATE nation_squad SET status = ? WHERE year = ? AND event = ? AND nation_id = ? AND player_id = ?;",
		[status, call["year"], call["event"], call["nation_id"], call["player_id"]])


func set_starter(year: int, event: String, nation_id: String, player_id: String, starter: bool) -> bool:
	return db.execute("UPDATE nation_squad SET starter = ? WHERE year = ? AND event = ? AND nation_id = ? AND player_id = ?;", [1 if starter else 0, year, event, nation_id, player_id])


## Who said no to their country since [param year]: {player_id: true}.
func refused_since(year: int) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for row: Dictionary in db.rows("SELECT DISTINCT player_id FROM nation_squad WHERE status = 'refused' AND year >= ?;", [year]):
		found[str(row["player_id"])] = true
	return found


# --- The Cup -------------------------------------------------------------------------------------

func enter(year: int, nation_id: String, seed: int, qualifying: String) -> bool:
	return db.execute("INSERT INTO nation_entry (year, nation_id, seed, qualifying) VALUES (?, ?, ?, ?);", [year, nation_id, seed, qualifying])


## The nations of one year's Cup by seed: nation_id, seed, qualifying (group or ''), grp (at the finals, or ''), result.
func entries(year: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM nation_entry WHERE year = ? ORDER BY seed;", [year])


func set_group(year: int, nation_id: String, group: String) -> bool:
	return db.execute("UPDATE nation_entry SET grp = ? WHERE year = ? AND nation_id = ?;", [group, year, nation_id])


func set_result(year: int, nation_id: String, result: String) -> bool:
	return db.execute("UPDATE nation_entry SET result = ? WHERE year = ? AND nation_id = ?;", [result, year, nation_id])


func add_series(row: Dictionary) -> bool:
	return db.execute("INSERT INTO nation_series (year, event, stage, grp, slot, day, kick_off, best_of, home_id, away_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);",
		[row["year"], row["event"], row["stage"], row["grp"], row["slot"], row["day"], row["kick_off"], row["best_of"], row["home_id"], row["away_id"]])


func series(id: int) -> Dictionary:
	return db.row("SELECT * FROM nation_series WHERE id = ?;", [id])


## One year's series in the order they are played, with the rounds of each side; [param stage] "" for all.
func series_of(year: int, stage: String = "") -> Array[Dictionary]:
	return db.rows("""SELECT s.*, (SELECT COALESCE(SUM(m.home_rounds), 0) FROM nation_map m WHERE m.series_id = s.id) AS home_rounds,
			(SELECT COALESCE(SUM(m.away_rounds), 0) FROM nation_map m WHERE m.series_id = s.id) AS away_rounds
		FROM nation_series s WHERE s.year = ? AND (? = '' OR s.stage = ?) ORDER BY s.day, s.kick_off, s.id;""", [year, stage, stage])


## Series due by [param day] that no human plays a map of.
func to_play(day: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM nation_series s WHERE home_maps IS NULL AND day <= ? AND NOT EXISTS (SELECT 1 FROM nation_map m WHERE m.series_id = s.id) ORDER BY day, kick_off, id;", [day])


func set_score(id: int, home: int, away: int) -> bool:
	return db.execute("UPDATE nation_series SET home_maps = ?, away_maps = ? WHERE id = ?;", [home, away, id])


func add_map(series_id: int, number: int, map_id: String, key: String, human_id: String = "", human_home: bool = false) -> bool:
	return db.execute("INSERT INTO nation_map (series_id, map_number, map_id, match_key, human_id, human_home) VALUES (?, ?, ?, ?, ?, ?);",
		[series_id, number, map_id, key, human_id, 1 if human_home else 0])


func set_rounds(series_id: int, number: int, home: int, away: int) -> bool:
	return db.execute("UPDATE nation_map SET home_rounds = ?, away_rounds = ? WHERE series_id = ? AND map_number = ?;", [home, away, series_id, number])


func maps_of(series_id: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM nation_map WHERE series_id = ? ORDER BY map_number;", [series_id])


## The Cup map a career fixture is, or {}.
func map_of(fixture_id: String) -> Dictionary:
	return db.row("SELECT * FROM nation_map WHERE match_key = ?;", [fixture_id])


func add_cap(series_id: int, player_id: String, nation_id: String) -> bool:
	return db.execute("INSERT OR IGNORE INTO nation_cap VALUES (?, ?, ?);", [series_id, player_id, nation_id])


func close_cup(year: int, winner: String, runner_up: String, coach_id: String, mvp: Dictionary, day: int) -> bool:
	return db.execute("INSERT INTO nations_cup VALUES (?, ?, ?, ?, ?, ?, ?);", [year, winner, runner_up, null if coach_id.is_empty() else coach_id,
		mvp.get("player_id"), float(mvp.get("rating", 0.0)), day])


## Every Cup that has been decided, the latest first: year, winner_id, runner_up_id, coach_name, mvp_id, mvp_name, mvp_rating.
func cups() -> Array[Dictionary]:
	return db.rows("""SELECT c.*, COALESCE(p.nickname, '') AS mvp_name, COALESCE(s.first_name || ' ' || s.last_name, '') AS coach_name FROM nations_cup c
		LEFT JOIN player p ON p.id = c.mvp_id LEFT JOIN staff s ON s.id = c.coach_id ORDER BY c.year DESC;""")


# --- Records -------------------------------------------------------------------------------------

## How everybody did in one event: player_id, nickname, nation_id, maps, rating, kills, deaths, the best first.
func leaders(year: int, event: String, least_maps: int, count: int) -> Array[Dictionary]:
	return db.rows("""SELECT l.player_id, p.nickname, k.nation_id, COUNT(*) AS maps, AVG(l.rating) AS rating, SUM(l.kills) AS kills, SUM(l.deaths) AS deaths
		FROM (%s) l JOIN nation_series s ON s.id = l.series_id AND s.year = ? AND s.event = ? JOIN nation_cap k ON k.series_id = s.id AND k.player_id = l.player_id
			JOIN player p ON p.id = l.player_id GROUP BY l.player_id HAVING COUNT(*) >= ? ORDER BY rating DESC, l.player_id LIMIT ?;""" % _LINES, [year, event, least_maps, count])


## What a player has done for their country: {nation_id, caps, maps, rating, won (Cups)}, or {}.
func record_of(player_id: String) -> Dictionary:
	var caps := db.row("SELECT nation_id, COUNT(*) AS caps FROM nation_cap WHERE player_id = ? GROUP BY nation_id ORDER BY caps DESC LIMIT 1;", [player_id])
	if caps.is_empty():
		return {}
	caps.merge(db.row("SELECT COUNT(*) AS maps, COALESCE(AVG(rating), 0) AS rating FROM (%s) WHERE player_id = ?;" % _LINES, [player_id]))
	caps["won"] = cups_won(player_id)
	return caps


func cups_won(player_id: String) -> int:
	return int(db.scalar("""SELECT COUNT(*) FROM nations_cup c WHERE EXISTS (SELECT 1 FROM nation_cap k JOIN nation_series s ON s.id = k.series_id
		WHERE k.player_id = ? AND k.nation_id = c.winner_id AND s.year = c.year AND s.event = 'finals');""", [player_id], 0))


func cups_coached(staff_id: String) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM nations_cup WHERE coach_id = ?;", [staff_id], 0))


## Most series for a country, ever: player_id, nickname, nation_id, caps.
func most_caps(nation_id: String, count: int) -> Array[Dictionary]:
	return db.rows("""SELECT k.player_id, p.nickname, k.nation_id, COUNT(*) AS caps FROM nation_cap k JOIN player p ON p.id = k.player_id
		WHERE ? = '' OR k.nation_id = ? GROUP BY k.player_id ORDER BY caps DESC, p.nickname LIMIT ?;""", [nation_id, nation_id, count])


## How a nation did in every Cup it entered, the latest first: year, result, qualifying, grp.
func history(nation_id: String) -> Array[Dictionary]:
	return db.rows("SELECT year, result, qualifying, grp FROM nation_entry WHERE nation_id = ? ORDER BY year DESC;", [nation_id])
