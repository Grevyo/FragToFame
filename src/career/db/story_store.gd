class_name StoryStore
extends RefCounted
## What the news needs to follow a story ([Storylines]); it owns no tables.
## Reached as [member CareerRepository.stories].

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
	return db.rows("""SELECT s.player_id, p.nickname, p.birth_day, AVG(s.rating) AS rating, COUNT(*) AS maps, o.id AS organisation_id, o.name AS org_name, o.tier
		FROM sim_player_map s JOIN player p ON p.id = s.player_id AND p.is_human = 0
		JOIN contract c ON c.player_id = p.id AND c.status = 'active' JOIN organisation o ON o.id = c.organisation_id AND o.tier <= ?
		WHERE s.day BETWEEN ? AND ? AND s.league_fixture_id IS NOT NULL GROUP BY s.player_id HAVING COUNT(*) >= ? ORDER BY rating DESC, p.id LIMIT ?;""",
		[tier, from_day, to_day, maps, count])


## Players who have told their club they want to go and heard that they may: player_id, nickname, day, organisation_id, org_name, tier.
func on_the_way_out(since_day: int) -> Array[Dictionary]:
	return db.rows("""SELECT t.player_id, p.nickname, MIN(t.day) AS day, o.id AS organisation_id, o.name AS org_name, o.tier FROM player_talk t
		JOIN player p ON p.id = t.player_id JOIN contract c ON c.player_id = p.id AND c.status = 'active' AND c.organisation_id = t.organisation_id
		JOIN person x ON x.player_id = p.id AND x.wants_move = 1 JOIN organisation o ON o.id = c.organisation_id
		WHERE t.answer = 'let_go' AND t.day >= ? GROUP BY t.player_id ORDER BY o.tier, day;""", [since_day])


## How often two clubs have met after [param after_day].
func meetings_after(org_id: String, other_id: String, after_day: int) -> int:
	return int(db.scalar("""SELECT COUNT(*) FROM league_fixture WHERE home_maps IS NOT NULL AND scheduled_day > ?
		AND ((home_id = ? AND away_id = ?) OR (home_id = ? AND away_id = ?));""", [after_day, org_id, other_id, other_id, org_id], 0))


## Titles a player has won as a professional in this career.
func titles(player_id: String) -> int:
	return int(db.scalar("SELECT COUNT(*) FROM memory WHERE player_id = ? AND kind IN ('title', 'top_title');", [player_id], 0))
