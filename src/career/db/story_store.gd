class_name StoryStore
extends RefCounted
## What the news needs to follow a story ([Storylines]), and one view of every map anybody played for a club.
## Reached as [member CareerRepository.stories].

## Maps for a club, simulated or played by a human: those are recorded in different tables. Matchmaking is not in it.
const VIEWS: PackedStringArray = [
	"""CREATE VIEW club_map_line AS
		SELECT day, league_fixture_id, career_fixture_id, map_number, player_id, organisation_id, rounds, kills, deaths, rating, won
			FROM sim_player_map WHERE organisation_id IS NOT NULL
		UNION ALL
		SELECT c.scheduled_day, m.league_fixture_id, c.id, m.map_number, t.player_id,
			json_extract(c.setup_json, CASE WHEN x.home THEN '$.home_team_id' ELSE '$.away_team_id' END),
			json_extract(t.counts_json, '$.rounds'), json_extract(t.counts_json, '$.kills'), json_extract(t.counts_json, '$.deaths'), r.rating,
			(json_extract(c.result_json, '$.home_score') > json_extract(c.result_json, '$.away_score')) = x.home
		FROM league_series_map m JOIN career_fixture c ON c.id = m.career_fixture_id AND c.submission_id IS NOT NULL
			JOIN career_match_stat t ON t.fixture_id = c.id JOIN career_match_rating r ON r.fixture_id = c.id AND r.player_id = t.player_id
			JOIN (SELECT f.id, s.player_id, EXISTS (SELECT 1 FROM json_each(f.setup_json, '$.home_lineup') l
				WHERE json_extract(l.value, '$.player_id') = s.player_id) AS home FROM career_fixture f JOIN career_match_stat s ON s.fixture_id = f.id) x
				ON x.id = c.id AND x.player_id = t.player_id
		WHERE NOT EXISTS (SELECT 1 FROM sim_player_map z WHERE z.career_fixture_id = c.id);""",
]
## The same without simulated matchmaking and matches for a country, which name no club (v44).
const CLUB_VIEWS: PackedStringArray = [
	"""CREATE VIEW club_map_line AS
		SELECT day, league_fixture_id, career_fixture_id, map_number, player_id, organisation_id, rounds, kills, deaths, rating, won
			FROM sim_player_map WHERE organisation_id IN (SELECT id FROM organisation)
		UNION ALL
		SELECT c.scheduled_day, m.league_fixture_id, c.id, m.map_number, t.player_id,
			json_extract(c.setup_json, CASE WHEN x.home THEN '$.home_team_id' ELSE '$.away_team_id' END),
			json_extract(t.counts_json, '$.rounds'), json_extract(t.counts_json, '$.kills'), json_extract(t.counts_json, '$.deaths'), r.rating,
			(json_extract(c.result_json, '$.home_score') > json_extract(c.result_json, '$.away_score')) = x.home
		FROM league_series_map m JOIN career_fixture c ON c.id = m.career_fixture_id AND c.submission_id IS NOT NULL
			JOIN career_match_stat t ON t.fixture_id = c.id JOIN career_match_rating r ON r.fixture_id = c.id AND r.player_id = t.player_id
			JOIN (SELECT f.id, s.player_id, EXISTS (SELECT 1 FROM json_each(f.setup_json, '$.home_lineup') l
				WHERE json_extract(l.value, '$.player_id') = s.player_id) AS home FROM career_fixture f JOIN career_match_stat s ON s.fixture_id = f.id) x
				ON x.id = c.id AND x.player_id = t.player_id
		WHERE NOT EXISTS (SELECT 1 FROM sim_player_map z WHERE z.career_fixture_id = c.id);""",
]

var db: CareerDatabase


func _init(database: CareerDatabase) -> void:
	db = database


## Every club's decided series of the last [param days] days, newest first: {org_id: Array of won (bool)}.
func results(from_day: int, to_day: int) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for row: Dictionary in db.rows("""SELECT home_id, away_id, home_maps > away_maps AS home_won FROM league_fixture
			WHERE home_maps IS NOT NULL AND scheduled_day BETWEEN ? AND ? ORDER BY scheduled_day DESC, id DESC;""", [from_day, to_day]):
		var home_won := int(row["home_won"]) == 1
		(found.get_or_add(str(row["home_id"]), []) as Array).append(home_won)
		(found.get_or_add(str(row["away_id"]), []) as Array).append(not home_won)
	return found


## Series still to be played up to [param to_day]: home_id, away_id, home_name, away_name, scheduled_day, tier, competition_name.
func ahead(from_day: int, to_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT f.home_id, f.away_id, h.name AS home_name, a.name AS away_name, f.scheduled_day, c.tier, c.name AS competition_name
		FROM league_fixture f JOIN competition c ON c.id = f.competition_id JOIN organisation h ON h.id = f.home_id
		JOIN organisation a ON a.id = f.away_id WHERE f.home_maps IS NULL AND f.scheduled_day BETWEEN ? AND ?
		ORDER BY f.scheduled_day, f.kick_off, f.id;""", [from_day, to_day])


## AI starters with what they are after: id, nickname, birth_day, goal, goal_target, reputation, organisation_id, org_name, tier.
func starters() -> Array[Dictionary]:
	return db.rows("""SELECT p.id, p.nickname, p.birth_day, x.goal, x.goal_target, x.loyalty, x.temperament, COALESCE(r.value, 0) AS reputation,
			c.organisation_id, o.name AS org_name, o.tier
		FROM contract c JOIN player p ON p.id = c.player_id JOIN person x ON x.player_id = p.id JOIN organisation o ON o.id = c.organisation_id
		LEFT JOIN player_reputation r ON r.player_id = p.id WHERE c.status = 'active' AND c.is_substitute = 0 AND p.is_human = 0 ORDER BY p.id;""")


## The best AI professionals of a stretch of days by average rating, with at least [param maps] maps for clubs down to
## [param tier]: player_id, nickname, birth_day, rating, maps, organisation_id, org_name, tier.
func best_players(from_day: int, to_day: int, maps: int, tier: int, count: int) -> Array[Dictionary]:
	return db.rows("""SELECT s.player_id, p.nickname, p.is_human, p.birth_day, AVG(s.rating) AS rating, COUNT(*) AS maps, o.id AS organisation_id, o.name AS org_name, o.tier
		FROM club_map_line s JOIN player p ON p.id = s.player_id
		JOIN contract c ON c.player_id = p.id AND c.status = 'active' JOIN organisation o ON o.id = c.organisation_id AND o.tier <= ?
		WHERE s.day BETWEEN ? AND ? AND s.league_fixture_id IS NOT NULL GROUP BY s.player_id HAVING COUNT(*) >= ? ORDER BY rating DESC, p.id LIMIT ?;""",
		[tier, from_day, to_day, maps, count])


## What every professional did for clubs between two days, with [param maps] maps or more: player_id, nickname, is_human, birth_day, role, maps, rating,
## tier (the average level of the events) and the club they play for now (organisation_id and org_name, null without one).
func year_lines(from_day: int, to_day: int, maps: int) -> Array[Dictionary]:
	return db.rows("""SELECT y.*, p.nickname, p.is_human, p.birth_day, p.preferred_role AS role, o.id AS organisation_id, o.name AS org_name
		FROM (SELECT s.player_id, COUNT(*) AS maps, AVG(s.rating) AS rating, AVG(c.tier) AS tier FROM club_map_line s
			JOIN league_fixture f ON f.id = s.league_fixture_id JOIN competition c ON c.id = f.competition_id
			WHERE s.day BETWEEN ? AND ? GROUP BY s.player_id HAVING COUNT(*) >= ?) y
		JOIN player p ON p.id = y.player_id AND p.status = 'active' LEFT JOIN contract k ON k.player_id = p.id AND k.status = 'active'
		LEFT JOIN organisation o ON o.id = k.organisation_id;""", [from_day, to_day, maps])


## The most maps one player who was [param age] or younger that day has played for a club in the year from [param from_day].
func young_maps(org_id: String, from_day: int, age: int) -> int:
	return int(db.scalar("""SELECT COUNT(*) AS maps FROM club_map_line s JOIN player p ON p.id = s.player_id
		WHERE s.organisation_id = ? AND s.day >= ? AND s.day < ? AND s.day - p.birth_day < ? GROUP BY s.player_id ORDER BY maps DESC LIMIT 1;""",
		[org_id, from_day, from_day + GameDate.DAYS_PER_YEAR, (age + 1) * GameDate.DAYS_PER_YEAR], 0))


## What each player's titles of a season are worth together: {player_id: sum}, a tier 1 title being 1.
func titles_in(year: int) -> Dictionary[String, float]:
	var found: Dictionary[String, float] = {}
	for row: Dictionary in db.rows("""SELECT h.player_id, SUM(1.0 / c.tier) AS worth FROM player_honour h JOIN competition c ON c.id = h.competition_id
			WHERE h.season_year = ? AND h.position = 1 GROUP BY h.player_id;""", [year]):
		found[str(row["player_id"])] = float(row["worth"])
	return found


## Everybody's event, the best first: player_id, nickname, is_human, organisation_id, maps, rating.
func event_lines(competition_id: String, year: int, maps: int) -> Array[Dictionary]:
	return db.rows("""SELECT s.player_id, p.nickname, p.is_human, s.organisation_id, COUNT(*) AS maps, AVG(s.rating) AS rating FROM club_map_line s
		JOIN player p ON p.id = s.player_id
		WHERE s.league_fixture_id IN (SELECT id FROM league_fixture WHERE competition_id = ? AND season_year = ?) GROUP BY s.player_id, s.organisation_id HAVING COUNT(*) >= ? ORDER BY rating DESC, p.id;""",
		[competition_id, year, maps])


## Players who have told their club they want to go and heard that they may: player_id, nickname, day, organisation_id, org_name, tier.
func on_the_way_out(since_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT t.player_id, p.nickname, MIN(t.day) AS day, o.id AS organisation_id, o.name AS org_name, o.tier FROM player_talk t
		JOIN player p ON p.id = t.player_id JOIN contract c ON c.player_id = p.id AND c.status = 'active' AND c.organisation_id = t.organisation_id
		JOIN person x ON x.player_id = p.id AND x.wants_move = 1 JOIN organisation o ON o.id = c.organisation_id
		WHERE t.answer = 'let_go' AND t.day >= ? GROUP BY t.player_id ORDER BY o.tier, day;""", [since_day])


## Everybody and everything with [param text] in its name, whatever its case, the best known first: kind, id, name, full_name, detail, weight.
func named_like(text: String, most: int = 60) -> Array[Dictionary]:
	var wanted := text.to_lower()
	return db.rows("""SELECT * FROM (
			SELECT 'player' AS kind, p.id, p.nickname AS name, p.first_name || ' ' || p.last_name AS full_name, COALESCE(o.name, CASE WHEN p.status = 'active' THEN 'Free agent' ELSE 'Retired' END) AS detail,
				COALESCE(r.value, 0) AS weight FROM player p LEFT JOIN player_reputation r ON r.player_id = p.id LEFT JOIN contract c ON c.player_id = p.id AND c.status = 'active'
				LEFT JOIN organisation o ON o.id = c.organisation_id WHERE instr(lower(p.nickname || ' ' || p.first_name || ' ' || p.last_name), ?1) > 0
			UNION ALL SELECT 'club', o.id, o.name, o.short_name, o.tier, COALESCE(r.value, 0) FROM organisation o LEFT JOIN organisation_reputation r ON r.organisation_id = o.id
				WHERE o.active = 1 AND instr(lower(o.name || ' ' || o.short_name), ?1) > 0
			UNION ALL SELECT 'staff', s.id, s.first_name || ' ' || s.last_name, '', s.job, s.reputation FROM staff s WHERE s.status = 'active' AND instr(lower(s.first_name || ' ' || s.last_name), ?1) > 0
			UNION ALL SELECT 'competition', c.id, c.name, c.short_name, c.tier, 60 - c.tier * 10 FROM competition c WHERE c.active = 1 AND instr(lower(c.name), ?1) > 0)
		ORDER BY weight DESC, id LIMIT ?2;""", [wanted, most])


## Series between two days that people talk about, the biggest and latest first, those of [param club] always: the fixture with competition_name, tier,
## home_name, away_name, home_reputation, away_reputation and who played best in it (best_id, best_name, best_org, best_rating, best_human, best_reputation; null when nobody is known).
func talked_about(from_day: int, to_day: int, club: String, count: int) -> Array[Dictionary]:
	var found := db.rows("""SELECT f.id, f.scheduled_day, f.kick_off, f.home_id, f.away_id, f.home_maps, f.away_maps, c.name AS competition_name, c.tier, h.name AS home_name, a.name AS away_name,
			COALESCE(x.value, 0) AS home_reputation, COALESCE(y.value, 0) AS away_reputation, NULL AS best_id, NULL AS best_name, NULL AS best_org, NULL AS best_rating, 0 AS best_human, 0 AS best_reputation
		FROM league_fixture f JOIN competition c ON c.id = f.competition_id JOIN organisation h ON h.id = f.home_id JOIN organisation a ON a.id = f.away_id
			LEFT JOIN organisation_reputation x ON x.organisation_id = h.id LEFT JOIN organisation_reputation y ON y.organisation_id = a.id
		WHERE f.home_maps IS NOT NULL AND f.scheduled_day BETWEEN ? AND ? ORDER BY (f.home_id = ? OR f.away_id = ?) DESC, c.tier, f.scheduled_day DESC, f.id DESC LIMIT ?;""", [from_day, to_day, club, club, count])
	for series: Dictionary in found:
		series.merge(db.row("""SELECT s.player_id AS best_id, p.nickname AS best_name, s.organisation_id AS best_org, AVG(s.rating) AS best_rating, p.is_human AS best_human, COALESCE(r.value, 0) AS best_reputation
			FROM club_map_line s JOIN player p ON p.id = s.player_id LEFT JOIN player_reputation r ON r.player_id = p.id WHERE s.league_fixture_id = ? GROUP BY s.player_id
			ORDER BY best_rating DESC, p.id LIMIT 1;""", [series["id"]]), true)
	return found


## Players who signed somewhere since a day, the best known first: id (of the story), day, minute, player_id, nickname, is_human, reputation, organisation_id, org_name.
func moves(from_day: int, count: int) -> Array[Dictionary]:
	return db.rows("""SELECT MAX(n.id) AS id, n.day, n.minute, n.player_id, p.nickname, p.is_human, COALESCE(r.value, 0) AS reputation, o.id AS organisation_id, o.name AS org_name FROM world_news n
		JOIN player p ON p.id = n.player_id JOIN contract c ON c.player_id = p.id AND c.status = 'active' AND c.organisation_id = n.organisation_id AND c.start_day >= n.day - 1
		JOIN organisation o ON o.id = c.organisation_id LEFT JOIN player_reputation r ON r.player_id = p.id
		WHERE n.day >= ? AND n.kind IN ('signing', 'transfer', 'loan') GROUP BY n.player_id ORDER BY reputation DESC, n.player_id LIMIT ?;""", [from_day, count])


## What stands in a club's book of records: [{what, who (player_id or ""), name, how}]. Only what there is.
func club_records(org_id: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var add := func(what: String, row: Dictionary, how: String) -> void:
		if not row.is_empty() and row["name"] != null:
			found.append({"what": what, "who": str(row.get("player_id", "")), "name": str(row["name"]), "how": how % row["value"]})
	add.call("Most maps", db.row("SELECT s.player_id, p.nickname AS name, COUNT(*) AS value FROM club_map_line s JOIN player p ON p.id = s.player_id WHERE s.organisation_id = ? GROUP BY s.player_id ORDER BY value DESC, s.player_id LIMIT 1;", [org_id]), "%d maps")
	add.call("Most kills", db.row("SELECT s.player_id, p.nickname AS name, SUM(s.kills) AS value FROM club_map_line s JOIN player p ON p.id = s.player_id WHERE s.organisation_id = ? GROUP BY s.player_id ORDER BY value DESC, s.player_id LIMIT 1;", [org_id]), "%d kills")
	add.call("Best rating", db.row("SELECT s.player_id, p.nickname AS name, AVG(s.rating) AS value FROM club_map_line s JOIN player p ON p.id = s.player_id WHERE s.organisation_id = ? GROUP BY s.player_id HAVING COUNT(*) >= 50 ORDER BY value DESC, s.player_id LIMIT 1;", [org_id]), "%.2f over 50 maps or more")
	add.call("Most kills in a map", db.row("SELECT s.player_id, p.nickname AS name, s.kills AS value FROM club_map_line s JOIN player p ON p.id = s.player_id WHERE s.organisation_id = ? ORDER BY s.kills DESC, s.day LIMIT 1;", [org_id]), "%d kills")
	add.call("Most titles", db.row("SELECT h.player_id, p.nickname AS name, COUNT(*) AS value FROM player_honour h JOIN player p ON p.id = h.player_id WHERE h.organisation_id = ? AND h.position = 1 GROUP BY h.player_id ORDER BY value DESC, h.player_id LIMIT 1;", [org_id]), "%d with the club")
	for fee: Array in [["Dearest signing", "fee_paid", "Signed "], ["Biggest sale", "fee_received", "Sold "]]:
		var row := db.row("SELECT SUBSTR(note, ?) AS name, ABS(amount) AS value FROM finance_ledger WHERE organisation_id = ? AND kind = ? AND note LIKE ? ORDER BY ABS(amount) DESC, day LIMIT 1;", [str(fee[2]).length() + 1, org_id, fee[1], str(fee[2]) + "%"])
		if not row.is_empty():
			found.append({"what": str(fee[0]), "who": "", "name": str(row["name"]), "how": CareerCatalog.format_money(int(row["value"]))})
	var best := 0
	var ended := 0
	var running := 0
	for series: Dictionary in db.rows("SELECT scheduled_day, (home_maps > away_maps) = (home_id = ?) AS won FROM league_fixture WHERE home_maps IS NOT NULL AND (home_id = ? OR away_id = ?) ORDER BY scheduled_day, kick_off, id;", [org_id, org_id, org_id]):
		running = running + 1 if int(series["won"]) == 1 else 0
		if running > best:
			best = running
			ended = int(series["scheduled_day"])
	if best >= 3:
		found.append({"what": "Longest winning run", "who": "", "name": "%d series" % best, "how": "up to %s" % GameDate.format(ended)})
	return found


## How often two clubs have met after [param after_day].
func meetings_after(org_id: String, other_id: String, after_day: int) -> int:
	return int(db.scalar("""SELECT COUNT(*) FROM league_fixture WHERE home_maps IS NOT NULL AND scheduled_day > ?
		AND ((home_id = ? AND away_id = ?) OR (home_id = ? AND away_id = ?));""", [after_day, org_id, other_id, other_id, org_id], 0))


## Titles a player has won as a professional in this career.
func titles(player_id: String) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM memory WHERE player_id = ? AND kind IN ('title', 'top_title');", [player_id], 0))
