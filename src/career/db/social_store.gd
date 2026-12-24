class_name SocialStore
extends RefCounted
## A human professional's life away from the server: what they did with their evenings ([OwnEvenings]), what teammates came to
## them with ([DressingRoom]), and their fans and personal sponsors ([OwnFame]).
## Reached as [member CareerRepository.social].

const TABLES: PackedStringArray = [
	"""CREATE TABLE own_evening (
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		kind TEXT NOT NULL,
		mate_id TEXT REFERENCES player(id) ON DELETE SET NULL,
		felt INTEGER NOT NULL DEFAULT 0,
		text TEXT NOT NULL,
		PRIMARY KEY (player_id, day)
	) WITHOUT ROWID;""",
	"""CREATE TABLE own_moment (
		id INTEGER PRIMARY KEY,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		expires_day INTEGER NOT NULL,
		kind TEXT NOT NULL,
		mate_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		other_id TEXT REFERENCES player(id) ON DELETE CASCADE,
		organisation_id TEXT NOT NULL REFERENCES organisation(id) ON DELETE CASCADE,
		choice TEXT NOT NULL DEFAULT '',
		text TEXT NOT NULL DEFAULT ''
	);""",
	"CREATE INDEX own_moment_by_player ON own_moment(player_id, day);",
	"""CREATE TABLE own_fans (
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		fans INTEGER NOT NULL CHECK (fans >= 0),
		why TEXT NOT NULL DEFAULT '',
		PRIMARY KEY (player_id, day)
	) WITHOUT ROWID;""",
	"""CREATE TABLE own_deal (
		id TEXT PRIMARY KEY,
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		name TEXT NOT NULL,
		monthly INTEGER NOT NULL CHECK (monthly > 0),
		demand TEXT NOT NULL CHECK (demand IN ('streams', 'form', 'fans')),
		target REAL NOT NULL,
		made_day INTEGER NOT NULL,
		start_day INTEGER NOT NULL DEFAULT -1,
		end_day INTEGER NOT NULL,
		strikes INTEGER NOT NULL DEFAULT 0,
		status TEXT NOT NULL DEFAULT 'offered' CHECK (status IN ('offered', 'active', 'ended', 'refused'))
	) WITHOUT ROWID;""",
	"CREATE INDEX own_deal_by_player ON own_deal(player_id, status);",
]

const ACHIEVEMENTS: PackedStringArray = [
	"""CREATE TABLE achievement (
		human_id TEXT NOT NULL,
		id TEXT NOT NULL,
		day INTEGER NOT NULL,
		PRIMARY KEY (human_id, id)
	) WITHOUT ROWID;""",
]

## What each human wants from a year ([YearGoals]).
const GOALS: PackedStringArray = [
	"""CREATE TABLE year_goal (
		human_id TEXT NOT NULL,
		year INTEGER NOT NULL,
		id TEXT NOT NULL,
		text TEXT NOT NULL,
		target REAL NOT NULL,
		reached_day INTEGER NOT NULL DEFAULT -1,
		PRIMARY KEY (human_id, year, id)
	) WITHOUT ROWID;""",
]

## Whom each human keeps an eye on ([Following]). [code]level[/code]: their rating or place in the ranking when it began.
const FOLLOWS: PackedStringArray = [
	"""CREATE TABLE follow (
		human_id TEXT NOT NULL,
		target_id TEXT NOT NULL,
		kind TEXT NOT NULL CHECK (kind IN ('player', 'club')),
		since_day INTEGER NOT NULL,
		level INTEGER NOT NULL,
		note TEXT NOT NULL DEFAULT '',
		PRIMARY KEY (human_id, target_id)
	) WITHOUT ROWID;""",
]

const POSTS: PackedStringArray = [
	"""CREATE TABLE own_post (
		player_id TEXT NOT NULL REFERENCES player(id) ON DELETE CASCADE,
		day INTEGER NOT NULL,
		minute INTEGER NOT NULL,
		tone TEXT NOT NULL,
		text TEXT NOT NULL,
		fans INTEGER NOT NULL,
		PRIMARY KEY (player_id, day)
	) WITHOUT ROWID;""",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


# --- Evenings --------------------------------------------------------------------------------------

func add_evening(player_id: String, day: int, kind: String, mate_id: String, felt: int, text: String) -> bool:
	return db.execute("INSERT INTO own_evening VALUES (?, ?, ?, ?, ?, ?);", [player_id, day, kind, null if mate_id.is_empty() else mate_id, felt, text])


func evening(player_id: String, day: int) -> Dictionary:
	return db.row("SELECT * FROM own_evening WHERE player_id = ? AND day = ?;", [player_id, day])


## Evenings since a day, newest first: day, kind, mate_id, felt, text.
func evenings(player_id: String, since_day: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM own_evening WHERE player_id = ? AND day >= ? ORDER BY day DESC;", [player_id, since_day])


## How often a player did [param kind] (or, with [param mate_id], anything with them) since a day.
func times(player_id: String, since_day: int, kind: String, mate_id: String = "") -> int:
	if not mate_id.is_empty():
		return int(db.scalar("SELECT COUNT(*) FROM own_evening WHERE player_id = ? AND day >= ? AND mate_id = ?;", [player_id, since_day, mate_id], 0))
	return int(db.scalar("SELECT COUNT(*) FROM own_evening WHERE player_id = ? AND day >= ? AND kind = ?;", [player_id, since_day, kind], 0))


# --- What they say to everybody ([OwnVoice]) --------------------------------------------------------

func add_post(player_id: String, day: int, minute: int, tone: String, text: String, fans_changed: int) -> bool:
	return db.execute("INSERT INTO own_post VALUES (?, ?, ?, ?, ?, ?);", [player_id, day, minute, tone, text, fans_changed])


func post_of(player_id: String, day: int) -> Dictionary:
	return db.row("SELECT * FROM own_post WHERE player_id = ? AND day = ?;", [player_id, day])


## Since a day, newest first: day, minute, tone, text, fans.
func posts(player_id: String, since_day: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM own_post WHERE player_id = ? AND day >= ? ORDER BY day DESC;", [player_id, since_day])


func posts_since(player_id: String, since_day: int) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM own_post WHERE player_id = ? AND day >= ?;", [player_id, since_day], 0))


# --- What teammates bring ---------------------------------------------------------------------------

func add_moment(player_id: String, day: int, expires_day: int, kind: String, mate_id: String, other_id: String, org_id: String) -> bool:
	return db.execute("INSERT INTO own_moment (player_id, day, expires_day, kind, mate_id, other_id, organisation_id) VALUES (?, ?, ?, ?, ?, ?, ?);",
		[player_id, day, expires_day, kind, mate_id, null if other_id.is_empty() else other_id, org_id])


## The one waiting for an answer, or {}: with mate_name and other_name.
func open_moment(player_id: String) -> Dictionary:
	return db.row("""SELECT m.*, p.nickname AS mate_name, COALESCE(x.nickname, '') AS other_name FROM own_moment m JOIN player p ON p.id = m.mate_id
		LEFT JOIN player x ON x.id = m.other_id WHERE m.player_id = ? AND m.choice = '' ORDER BY m.id DESC LIMIT 1;""", [player_id])


func last_moment_day(player_id: String) -> int:
	return int(db.scalar("SELECT COALESCE(MAX(day), -1000) FROM own_moment WHERE player_id = ?;", [player_id], -1000))


func had_moment(player_id: String, kind: String, mate_id: String, since_day: int) -> bool:
	return db.scalar("SELECT 1 FROM own_moment WHERE player_id = ? AND kind = ? AND mate_id = ? AND day >= ?;", [player_id, kind, mate_id, since_day], 0) == 1


func close_moment(id: int, choice: String, text: String) -> bool:
	return db.execute("UPDATE own_moment SET choice = ?, text = ? WHERE id = ?;", [choice, text, id])


## Moments that ended, newest first: day, kind, choice, text.
func past_moments(player_id: String, limit: int) -> Array[Dictionary]:
	return db.rows("SELECT day, kind, choice, text FROM own_moment WHERE player_id = ? AND choice <> '' AND text <> '' ORDER BY id DESC LIMIT ?;", [player_id, limit])


# --- Fans and personal sponsors -----------------------------------------------------------------------

## The latest count, or {}: day, fans, why.
func fans(player_id: String) -> Dictionary:
	return db.row("SELECT * FROM own_fans WHERE player_id = ? ORDER BY day DESC LIMIT 1;", [player_id])


func set_fans(player_id: String, day: int, count: int, why: String) -> bool:
	return db.execute("""INSERT INTO own_fans VALUES (?, ?, ?, ?) ON CONFLICT(player_id, day) DO UPDATE SET fans = excluded.fans,
		why = CASE WHEN excluded.why = '' THEN why ELSE excluded.why END;""", [player_id, day, maxi(count, 0), why])


## Counts since a day, newest first.
func fan_history(player_id: String, since_day: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM own_fans WHERE player_id = ? AND day >= ? ORDER BY day DESC;", [player_id, since_day])


func add_deal(deal: Dictionary) -> bool:
	return db.execute("INSERT INTO own_deal (id, player_id, name, monthly, demand, target, made_day, end_day) VALUES (?, ?, ?, ?, ?, ?, ?, ?);",
		[deal["id"], deal["player_id"], deal["name"], deal["monthly"], deal["demand"], deal["target"], deal["made_day"], deal["end_day"]])


func deals(player_id: String, status: String) -> Array[Dictionary]:
	return db.rows("SELECT * FROM own_deal WHERE player_id = ? AND status = ? ORDER BY monthly DESC, id;", [player_id, status])


func deal(id: String) -> Dictionary:
	return db.row("SELECT * FROM own_deal WHERE id = ?;", [id])


func set_deal(id: String, status: String, strikes: int, start_day: int, end_day: int) -> bool:
	return db.execute("UPDATE own_deal SET status = ?, strikes = ?, start_day = ?, end_day = ? WHERE id = ?;", [status, strikes, start_day, end_day, id])


## Every map a player has on record since a day, newest first, played or simulated: day, map_id, competition, home_name, away_name,
## home (1 when theirs is the home side), home_score, away_score, simulated, rating, counts_json (played) or the simulated counters, won.
func map_lines(player_id: String, since_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT f.scheduled_day AS day, json_extract(f.setup_json, '$.map_id') AS map_id, json_extract(f.setup_json, '$.competition') AS competition,
			f.setup_json, f.result_json, s.counts_json, r.rating, 0 AS simulated, 0 AS won, 0 AS rounds, 0 AS kills, 0 AS deaths, 0 AS assists, 0 AS damage, 0 AS kast_rounds,
			0 AS opening_kills, 0 AS clutch_wins, '' AS organisation_id, '' AS home_id, '' AS home_name, '' AS away_name, f.kick_off AS at, f.id AS fixture_id, NULL AS series_id
		FROM career_match_stat s JOIN career_fixture f ON f.id = s.fixture_id
		JOIN career_match_rating r ON r.fixture_id = s.fixture_id AND r.player_id = s.player_id WHERE s.player_id = ? AND f.scheduled_day >= ?
		UNION ALL SELECT m.day, m.map_id, COALESCE(c.name, json_extract(f.setup_json, '$.competition'), ''), f.setup_json, f.result_json, '', m.rating, 1, m.won, m.rounds, m.kills, m.deaths,
			m.assists, m.damage, m.kast_rounds, m.opening_kills, m.clutch_wins, COALESCE(m.organisation_id, ''), COALESCE(l.home_id, ''), COALESCE(h.name, ''), COALESCE(a.name, ''), COALESCE(f.kick_off, l.kick_off, 0), COALESCE(f.id, ''), l.id
		FROM sim_player_map m LEFT JOIN career_fixture f ON f.id = m.career_fixture_id LEFT JOIN league_fixture l ON l.id = m.league_fixture_id
			LEFT JOIN competition c ON c.id = l.competition_id LEFT JOIN organisation h ON h.id = l.home_id LEFT JOIN organisation a ON a.id = l.away_id
		WHERE m.player_id = ? AND m.day >= ? AND NOT EXISTS (SELECT 1 FROM career_match_stat z WHERE z.fixture_id = m.career_fixture_id AND z.player_id = m.player_id)
		ORDER BY day DESC, at DESC;""", [player_id, since_day, player_id, since_day])


## Every map a player played, for a club or in matchmaking, since a day: maps, rating (average), best (rating).
func maps_since(player_id: String, since_day: int) -> Dictionary:
	return db.row("""SELECT COUNT(*) AS maps, COALESCE(AVG(rating), 0) AS rating, COALESCE(MAX(rating), 0) AS best FROM (
			SELECT rating FROM sim_player_map WHERE player_id = ? AND day >= ?
			UNION ALL SELECT r.rating FROM career_match_rating r JOIN career_fixture f ON f.id = r.fixture_id
				WHERE r.player_id = ? AND f.scheduled_day >= ? AND NOT EXISTS (SELECT 1 FROM sim_player_map z WHERE z.career_fixture_id = f.id));""",
		[player_id, since_day, player_id, since_day])


# --- Achievements ------------------------------------------------------------------------------

## Achievement id → the day it was reached.
func achieved(human_id: String) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for row: Dictionary in db.rows("SELECT id, day FROM achievement WHERE human_id = ?;", [human_id]):
		found[str(row["id"])] = int(row["day"])
	return found


func achieve(human_id: String, id: String, day: int) -> bool:
	return db.execute("INSERT OR IGNORE INTO achievement VALUES (?, ?, ?);", [human_id, id, day])


# --- Following ---------------------------------------------------------------------------------

## The latest first.
func follows(human_id: String) -> Array[Dictionary]:
	return db.rows("SELECT * FROM follow WHERE human_id = ? ORDER BY since_day DESC, target_id;", [human_id])


func followed(human_id: String, target_id: String) -> Dictionary:
	return db.row("SELECT * FROM follow WHERE human_id = ? AND target_id = ?;", [human_id, target_id])


func follow(human_id: String, kind: String, target_id: String, day: int, level: int) -> bool:
	return db.execute("INSERT OR IGNORE INTO follow (human_id, target_id, kind, since_day, level) VALUES (?, ?, ?, ?, ?);", [human_id, target_id, kind, day, level])


func unfollow(human_id: String, target_id: String) -> bool:
	return db.execute("DELETE FROM follow WHERE human_id = ? AND target_id = ?;", [human_id, target_id])


func note(human_id: String, target_id: String, text: String) -> bool:
	return db.execute("UPDATE follow SET note = ? WHERE human_id = ? AND target_id = ?;", [text, human_id, target_id])


## Stories about whom [param human_id] follows, the latest first; never what only another human may read.
func news_of_followed(human_id: String, limit: int, from_day: int = -1000000) -> Array[Dictionary]:
	return db.rows("""SELECT * FROM world_news n WHERE n.day >= ?2 AND (n.human_id IS NULL OR n.human_id = ?1)
		AND (n.player_id IN (SELECT target_id FROM follow WHERE human_id = ?1) OR n.organisation_id IN (SELECT target_id FROM follow WHERE human_id = ?1 AND kind = 'club'))
		ORDER BY n.day DESC, n.id DESC LIMIT ?3;""", [human_id, from_day, limit])


# --- Goals for a year --------------------------------------------------------------------------

func goals(human_id: String, year: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM year_goal WHERE human_id = ? AND year = ? ORDER BY id;", [human_id, year])


## Goals of a year nobody has reached yet, of every human.
func open_goals(year: int) -> Array[Dictionary]:
	return db.rows("SELECT * FROM year_goal WHERE year = ? AND reached_day < 0 ORDER BY human_id, id;", [year])


func add_goal(human_id: String, year: int, id: String, text: String, target: float) -> bool:
	return db.execute("INSERT INTO year_goal (human_id, year, id, text, target) VALUES (?, ?, ?, ?, ?);", [human_id, year, id, text, target])


func reach_goal(human_id: String, year: int, id: String, day: int) -> bool:
	return db.execute("UPDATE year_goal SET reached_day = ? WHERE human_id = ? AND year = ? AND id = ?;", [day, human_id, year, id])


func drop_goal(human_id: String, year: int, id: String) -> bool:
	return db.execute("DELETE FROM year_goal WHERE human_id = ? AND year = ? AND id = ?;", [human_id, year, id])


## What a player did in the matches they played themself, added up in the database.
func played_facts(player_id: String) -> Dictionary:
	return db.row("""SELECT COUNT(*) AS played, COALESCE(SUM(json_extract(s.counts_json, '$.kills')), 0) AS kills, COALESCE(MAX(json_extract(s.counts_json, '$.kills')), 0) AS best_kills,
			COALESCE(MAX(r.rating), 0) AS best_rating, COALESCE(SUM(json_extract(s.counts_json, '$.opening_kills')), 0) AS openings,
			COALESCE(SUM(json_extract(s.counts_json, '$.clutches."3".wins')), 0) AS clutch_3, COALESCE(SUM(json_extract(s.counts_json, '$.clutches."5".wins')), 0) AS clutch_5,
			COALESCE(SUM(json_extract(s.counts_json, '$.weapons.wpn_knife.kills')), 0) AS knife, COALESCE(SUM(json_extract(s.counts_json, '$.defuses')), 0) AS defuses,
			COALESCE(SUM(json_extract(s.counts_json, '$.flash_assists')), 0) AS flash_assists
		FROM career_match_stat s JOIN career_match_rating r ON r.fixture_id = s.fixture_id AND r.player_id = s.player_id WHERE s.player_id = ?;""", [player_id])


## Maps for clubs, played or simulated.
func club_maps(player_id: String) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM club_map_line WHERE player_id = ?;", [player_id], 0))


## (every title, those of tier 1) a player has won.
func titles_of(player_id: String) -> Vector2i:
	var row := db.row("""SELECT COUNT(*) AS every, COALESCE(SUM(c.tier = 1), 0) AS big FROM player_honour h JOIN competition c ON c.id = h.competition_id
		WHERE h.player_id = ? AND h.position = 1;""", [player_id])
	return Vector2i(int(row["every"]), int(row["big"]))


## How many people a player gets on with at least this well.
func close_to(player_id: String, strength: int) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM relationship WHERE (a_id = ? OR b_id = ?) AND strength >= ?;", [player_id, player_id, strength], 0))


## Tier 1 titles a manager's clubs won while they were in charge.
func big_titles_led(staff_id: String) -> int:
	return int(db.scalar("""SELECT COUNT(*) FROM league_record r JOIN competition k ON k.id = r.competition_id AND k.tier = 1
		JOIN staff_contract c ON c.organisation_id = r.organisation_id AND c.job = 'manager' AND r.completed_day >= c.start_day
			AND (c.status = 'active' OR r.completed_day <= c.end_day) WHERE c.staff_id = ? AND r.position = 1;""", [staff_id], 0))


## Series a manager's clubs won while they were in charge.
func wins_led(staff_id: String) -> int:
	return int(db.scalar("""SELECT COUNT(*) FROM staff_contract c JOIN league_fixture f ON c.organisation_id = CASE WHEN f.home_maps > f.away_maps
		THEN f.home_id ELSE f.away_id END WHERE c.staff_id = ? AND c.job = 'manager' AND f.home_maps IS NOT NULL
		AND f.scheduled_day >= c.start_day AND (c.status = 'active' OR f.scheduled_day < c.end_day);""", [staff_id], 0))


## Days of a manager's longest time at one club, over all its contracts.
func longest_job(staff_id: String, day: int) -> int:
	return int(db.scalar("SELECT COALESCE(MAX(days), 0) FROM (SELECT SUM(CASE WHEN status = 'active' THEN ? ELSE end_day END - start_day) AS days FROM staff_contract WHERE staff_id = ? AND job = 'manager' GROUP BY organisation_id);", [day, staff_id], 0))
