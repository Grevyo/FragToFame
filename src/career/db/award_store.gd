class_name AwardStore
extends RefCounted
## Who won the prizes of each year ([SeasonAwards]), and the lists of the best there have ever been.
## Reached as [member CareerRepository.awards].

const TABLES: PackedStringArray = [
	"""CREATE TABLE award (
		id INTEGER PRIMARY KEY,
		year INTEGER NOT NULL,
		kind TEXT NOT NULL CHECK (kind IN ('player', 'newcomer', 'team', 'manager', 'club', 'tier', 'event')),
		detail TEXT NOT NULL DEFAULT '',
		player_id TEXT REFERENCES player(id) ON DELETE CASCADE,
		staff_id TEXT,
		organisation_id TEXT REFERENCES organisation(id) ON DELETE SET NULL,
		value REAL NOT NULL DEFAULT 0,
		maps INTEGER NOT NULL DEFAULT 0,
		day INTEGER NOT NULL
	);""",
	"CREATE INDEX award_by_year ON award(year, kind);",
	"CREATE INDEX award_by_player ON award(player_id, year);",
]
const _ROW: String = """SELECT a.*, p.nickname, p.is_human, o.name AS org_name, c.name AS competition_name, s.first_name || ' ' || s.last_name AS staff_name FROM award a
	LEFT JOIN player p ON p.id = a.player_id LEFT JOIN organisation o ON o.id = a.organisation_id LEFT JOIN competition c ON c.id = a.detail AND a.kind = 'event'
	LEFT JOIN staff s ON s.id = a.staff_id"""

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


## The Hall of Fame ([Legends]), the latest first: player_id, nickname, nation_id, year, score, text.
const LEGENDS: PackedStringArray = [
	"""CREATE TABLE legend (
		player_id TEXT PRIMARY KEY REFERENCES player(id) ON DELETE CASCADE,
		year INTEGER NOT NULL,
		score REAL NOT NULL,
		text TEXT NOT NULL,
		day INTEGER NOT NULL
	) WITHOUT ROWID;""",
]
## What each thing in a career is worth next to a title in the top tier (3 points): places, prizes, the Nations Cup, and every map.
const _CAREER: String = """SELECT player_id, SUM(points) AS score, SUM(title) AS titles, SUM(best) AS best_player, SUM(mvp) AS mvps, SUM(played) AS maps FROM (
	SELECT h.player_id, CASE h.position WHEN 1 THEN 3.0 WHEN 2 THEN 1.0 ELSE 0.0 END / c.tier AS points, h.position = 1 AS title, 0 AS best, 0 AS mvp, 0 AS played
		FROM player_honour h JOIN competition c ON c.id = h.competition_id
	UNION ALL SELECT player_id, CASE kind WHEN 'player' THEN 8.0 WHEN 'team' THEN 3.0 WHEN 'event' THEN 2.0 WHEN 'newcomer' THEN 2.0 ELSE 1.0 END, 0, kind = 'player', kind = 'event', 0
		FROM award WHERE player_id IS NOT NULL
	UNION ALL SELECT k.player_id, 5.0, 1, 0, 0, 0 FROM nations_cup n JOIN nation_squad k ON k.year = n.year AND k.event = 'finals' AND k.nation_id = n.winner_id AND k.starter = 1 AND k.status = 'in'
	UNION ALL SELECT player_id, COUNT(*) / 100.0, 0, 0, 0, COUNT(*) FROM club_map_line GROUP BY player_id) GROUP BY player_id"""


func legends() -> Array[Dictionary]:
	return db.rows("SELECT l.*, p.nickname, p.first_name, p.last_name, p.nation_id FROM legend l JOIN player p ON p.id = l.player_id ORDER BY l.day DESC, l.score DESC;")


func add_legend(player_id: String, year: int, score: float, text: String, day: int) -> bool:
	return db.execute("INSERT INTO legend VALUES (?, ?, ?, ?, ?);", [player_id, year, score, text, day])


## The best careers there have been, going on or over: player_id, nickname, status, is_human, score, titles, best_player, mvps, maps.
func best_careers(count: int) -> Array[Dictionary]:
	return db.rows("SELECT c.*, p.nickname, p.status, p.is_human FROM (%s) c JOIN player p ON p.id = c.player_id ORDER BY c.score DESC, c.player_id LIMIT ?;" % _CAREER, [count])


## [param who]: player_id or staff_id, organisation_id, value (what decided it) and maps.
func add(year: int, kind: String, detail: String, who: Dictionary, day: int) -> bool:
	var ids: Array = []
	for key: String in ["player_id", "staff_id", "organisation_id"]:
		var id := str(who.get(key, ""))
		ids.append(null if id.is_empty() else id)
	return db.execute("INSERT INTO award (year, kind, detail, player_id, staff_id, organisation_id, value, maps, day) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);",
		[year, kind, detail] + ids + [float(who.get("value", 0.0)), int(who.get("maps", 0)), day])


## The prizes of one year: rows with nickname, is_human, org_name, competition_name and staff_name.
func of_year(year: int) -> Array[Dictionary]:
	return db.rows(_ROW + " WHERE a.year = ? ORDER BY a.id;", [year])


func of_player(player_id: String) -> Array[Dictionary]:
	return db.rows(_ROW + " WHERE a.player_id = ? ORDER BY a.day DESC, a.id;", [player_id])


func of_staff(staff_id: String) -> Array[Dictionary]:
	return db.rows(_ROW + " WHERE a.staff_id = ? ORDER BY a.day DESC, a.id;", [staff_id])


func years() -> Array[int]:
	var found: Array[int] = []
	for row: Dictionary in db.rows("SELECT DISTINCT year FROM award ORDER BY year DESC;"):
		found.append(int(row["year"]))
	return found


## The first year a player won [param kind], or -1.
func first_year(player_id: String, kind: String) -> int:
	return int(db.scalar("SELECT COALESCE(MIN(year), -1) FROM award WHERE player_id = ? AND kind = ?;", [player_id, kind], -1))


# --- All-time lists --------------------------------------------------------------------------------

## Players with the most titles: player_id, nickname, amount.
func most_titles(count: int) -> Array[Dictionary]:
	return db.rows("""SELECT h.player_id, p.nickname, COUNT(*) AS amount FROM player_honour h JOIN player p ON p.id = h.player_id
		WHERE h.position = 1 GROUP BY h.player_id ORDER BY amount DESC, p.nickname LIMIT ?;""", [count])


## Clubs with the most titles: organisation_id, name, amount.
func most_club_titles(count: int) -> Array[Dictionary]:
	return db.rows("""SELECT r.organisation_id, o.name, COUNT(*) AS amount FROM league_record r JOIN organisation o ON o.id = r.organisation_id
		WHERE r.position = 1 GROUP BY r.organisation_id ORDER BY amount DESC, o.name LIMIT ?;""", [count])


## The best careers by rating over at least [param maps] maps for clubs: player_id, nickname, maps, rating.
func best_ratings(maps: int, count: int) -> Array[Dictionary]:
	return db.rows("""SELECT s.player_id, p.nickname, COUNT(*) AS maps, AVG(s.rating) AS rating FROM club_map_line s JOIN player p ON p.id = s.player_id
		GROUP BY s.player_id HAVING COUNT(*) >= ? ORDER BY rating DESC, p.nickname LIMIT ?;""", [maps, count])


## The most kills for clubs: player_id, nickname, amount, maps.
func most_kills(count: int) -> Array[Dictionary]:
	return db.rows("""SELECT s.player_id, p.nickname, SUM(s.kills) AS amount, COUNT(*) AS maps FROM club_map_line s JOIN player p ON p.id = s.player_id
		GROUP BY s.player_id ORDER BY amount DESC, p.nickname LIMIT ?;""", [count])


## The best single maps: player_id, nickname, kills, deaths, rating, day, org_name.
func best_maps(count: int) -> Array[Dictionary]:
	return db.rows("""SELECT s.player_id, p.nickname, s.kills, s.deaths, s.rating, s.day, o.name AS org_name FROM club_map_line s JOIN player p ON p.id = s.player_id
		LEFT JOIN organisation o ON o.id = s.organisation_id ORDER BY s.kills DESC, s.rating DESC LIMIT ?;""", [count])


## The highest fees clubs paid between two days: note, amount, day, name (the buyer), organisation_id.
func highest_fees(count: int, from_day: int = 0, to_day: int = 1 << 30) -> Array[Dictionary]:
	return db.rows("""SELECT l.note, -l.amount AS amount, l.day, o.name, l.organisation_id FROM finance_ledger l JOIN organisation o ON o.id = l.organisation_id
		WHERE l.kind = 'fee_paid' AND l.day BETWEEN ? AND ? ORDER BY l.amount LIMIT ?;""", [from_day, to_day, count])


# --- One year --------------------------------------------------------------------------------------

## Who won each competition of a year, the biggest first: competition_id, competition_name, tier, organisation_id, name, completed_day.
func champions(year: int) -> Array[Dictionary]:
	return db.rows("""SELECT r.competition_id, c.name AS competition_name, c.tier, r.organisation_id, o.name, r.completed_day FROM league_record r
		JOIN competition c ON c.id = r.competition_id JOIN organisation o ON o.id = r.organisation_id WHERE r.season_year = ? AND r.position = 1
		ORDER BY c.tier, r.completed_day, c.name;""", [year])


## The names of the competitions a player won in a year.
func titles_of(player_id: String, year: int) -> Array[String]:
	return _names("SELECT c.name FROM player_honour h JOIN competition c ON c.id = h.competition_id WHERE h.position = 1 AND h.player_id = ? AND h.season_year = ? ORDER BY c.tier, c.name;", player_id, year)


## Everything an organisation has won.
func club_titles(org_id: String) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM league_record WHERE organisation_id = ? AND position = 1;", [org_id], 0))


func club_titles_of(org_id: String, year: int) -> Array[String]:
	return _names("SELECT c.name FROM league_record r JOIN competition c ON c.id = r.competition_id WHERE r.position = 1 AND r.organisation_id = ? AND r.season_year = ? ORDER BY c.tier, c.name;", org_id, year)


func _names(sql: String, id: String, year: int) -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in db.rows(sql, [id, year]):
		found.append(str(row["name"]))
	return found


## Series a club won and lost between two days: {won, lost}.
func club_record(org_id: String, from_day: int, to_day: int) -> Dictionary:
	return db.row("""SELECT COALESCE(SUM((home_maps > away_maps) = (home_id = ?1)), 0) AS won, COALESCE(SUM((home_maps > away_maps) <> (home_id = ?1)), 0) AS lost
		FROM league_fixture WHERE home_maps IS NOT NULL AND (home_id = ?1 OR away_id = ?1) AND scheduled_day BETWEEN ?2 AND ?3;""", [org_id, from_day, to_day])


## The headlines about a human in the year from [param from_day], newest first.
func year_stories(human_id: String, from_day: int, count: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM world_news WHERE human_id = ? AND importance = 3 AND day BETWEEN ? AND ? ORDER BY day DESC, id DESC LIMIT ?;",
		[human_id, from_day, from_day + GameDate.DAYS_PER_YEAR - 1, count])


# --- One career ------------------------------------------------------------------------------------

## A player's years for clubs, newest first: year (days since the start / the length of a year), organisation_id, org_name, maps, won, kills, deaths, rating.
func seasons_of(player_id: String) -> Array[Dictionary]:
	return db.rows("""SELECT s.day / %d AS year_index, s.organisation_id, o.name AS org_name, COUNT(*) AS maps, SUM(s.won) AS won, SUM(s.kills) AS kills, SUM(s.deaths) AS deaths,
		AVG(s.rating) AS rating FROM club_map_line s LEFT JOIN organisation o ON o.id = s.organisation_id WHERE s.player_id = ?
		GROUP BY year_index, s.organisation_id ORDER BY year_index DESC, MAX(s.day) DESC;""" % GameDate.DAYS_PER_YEAR, [player_id])


## What a human earned each year, by kind of income: {year_index: amount}.
func earnings_of(player_id: String) -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	for row: Dictionary in db.rows("SELECT day / %d AS year_index, SUM(amount) AS total FROM finance_ledger WHERE player_id = ? AND kind IN ('salary', 'bonus', 'prize') GROUP BY year_index;" % GameDate.DAYS_PER_YEAR, [player_id]):
		found[int(row["year_index"])] = int(row["total"])
	return found


## The headlines of a human's life, oldest first: day, headline, organisation_id.
func milestones(human_id: String, kinds: Array[String]) -> Array[Dictionary]:
	return db.rows("SELECT day, headline, organisation_id FROM world_news WHERE human_id = ? AND importance = 3 AND kind IN (%s) ORDER BY day, minute, id;" % ", ".join(
		kinds.map(func(_kind: String) -> String: return "?")), [human_id] + kinds)
