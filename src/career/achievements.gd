class_name Achievements
extends RefCounted
## What a human has achieved in one career, player or manager. Each one is a fact of the world reaching a number; once reached it is
## kept with its day, whatever happens later. They bring nothing but the pride: no money, no reputation. What is about playing counts
## only maps the human played themself.

const FIELDS: PackedStringArray = ["id", "group", "title", "text", "fact", "target"]
const PLAYER: Array[Array] = [
	["first_map", "On the server", "Hello, world", "Play a match yourself", "played", 1],
	["maps_50", "On the server", "Regular", "Play 50 matches yourself", "played", 50],
	["maps_250", "On the server", "Veteran", "Play 250 matches yourself", "played", 250],
	["kills_1000", "On the server", "One thousand", "1,000 kills in matches you played", "kills", 1000],
	["kills_5000", "On the server", "Five thousand", "5,000 kills in matches you played", "kills", 5000],
	["map_30", "On the server", "Thirty", "30 kills on one map", "best_kills", 30],
	["rating_2", "On the server", "Out of this world", "A rating of 2.00 on one map", "best_rating", 2],
	["openings_100", "On the server", "First through the door", "Win 100 opening duels", "openings", 100],
	["clutch_3", "On the server", "Three against one", "Win a round alone against three", "clutch_3", 1],
	["clutch_5", "On the server", "Alone against all of them", "Win a round alone against five", "clutch_5", 1],
	["knife", "On the server", "Up close", "A knife kill in a match", "knife", 1],
	["defuses_25", "On the server", "Steady hands", "Defuse 25 bombs", "defuses", 25],
	["flashes_50", "On the server", "Look at the light", "50 flash assists", "flash_assists", 50],
	["elo_1500", "Matchmaking", "Known in the queue", "An ELO of 1,500", "elo", 1500],
	["elo_2000", "Matchmaking", "Top of the queue", "An ELO of 2,000", "elo", 2000],
	["elo_2500", "Matchmaking", "Nobody left to play", "An ELO of 2,500", "elo", 2500],
	["signed", "Career", "Professional", "Sign a contract with a club", "clubs", 1],
	["started", "Career", "In the five", "Play 10 maps for a club", "club_maps", 10],
	["club_maps_200", "Career", "Part of the furniture", "200 maps for clubs", "club_maps", 200],
	["top_tier", "Career", "The big stage", "Sign for a tier 1 club", "top_tier", 1],
	["title", "Career", "Winner", "Win a league or a cup", "titles", 1],
	["titles_5", "Career", "Used to it", "Win five of them", "titles", 5],
	["big_title", "Career", "Champion", "Win a tier 1 event", "big_titles", 1],
	["mvp", "Career", "Most valuable player", "Be the most valuable player of an event", "mvps", 1],
	["best", "Career", "Player of the year", "Be the best player in the world for a year", "best_player", 1],
	["world_first", "Career", "Best in the world", "Be in the team at the top of the world ranking", "ranked_first", 1],
	["capped", "Career", "For your country", "Play a match for your national team", "caps", 1],
	["nations_cup", "Career", "Champion of the world", "Win the Nations Cup with your country", "nations_cups", 1],
	["legend", "Career", "Hall of Fame", "Be taken into the Hall of Fame after your playing days", "legend", 1],
	["friend", "People", "Best friends", "Become best friends with a teammate or rival", "best_friends", 1],
	["fans_10k", "People", "A name", "10,000 fans", "fans", 10000],
	["fans_100k", "People", "A star", "100,000 fans", "fans", 100000],
	["earned_100k", "People", "It pays", "Earn $100,000", "earned", 100000],
	["earned_1m", "People", "Millionaire", "Earn $1,000,000", "earned", 1000000],
]
const MANAGER: Array[Array] = [
	["job", "The job", "In charge", "Take charge of a club", "jobs", 1],
	["own_club", "The job", "My name on the door", "Start a club of your own", "owns", 1],
	["years_3", "The job", "Built to last", "Three years at one club", "longest", 1095],
	["win", "Matches", "Off the mark", "Win a match", "wins", 1],
	["wins_50", "Matches", "Fifty wins", "Win 50 matches", "wins", 50],
	["wins_250", "Matches", "Two hundred and fifty", "Win 250 matches", "wins", 250],
	["title", "Trophies", "Winner", "Win a league or a cup", "titles", 1],
	["titles_5", "Trophies", "A full cabinet", "Win five of them", "titles", 5],
	["big_title", "Trophies", "Champion", "Win a tier 1 event", "big_titles", 1],
	["best", "Trophies", "Manager of the year", "Be the best manager in the world for a year", "best_manager", 1],
	["nation_coach", "Trophies", "National coach", "Coach a national team", "coaches_nation", 1],
	["nations_cup", "Trophies", "Champion of the world", "Win the Nations Cup as a coach", "nations_cups", 1],
	["top_30", "The club", "On the map", "Take a club into the world's top 30", "rank_30", 1],
	["top_10", "The club", "Among the best", "Take a club into the world's top 10", "rank_10", 1],
	["world_first", "The club", "Best in the world", "Take a club to the top of the world ranking", "rank_1", 1],
	["top_tier", "The club", "The big stage", "Be in charge of a tier 1 club", "top_tier", 1],
	["money", "The club", "In the black", "Have $1,000,000 in the club's account", "money", 1000000],
]


static func list(manager: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for row: Array in MANAGER if manager else PLAYER:
		var entry: Dictionary = {}
		for index: int in FIELDS.size():
			entry[FIELDS[index]] = row[index]
		found.append(entry)
	return found


## Every achievement with how far it is: list entries plus {value, day} (day -1 = not yet).
static func progress(repo: CareerRepository, human_id: String, manager: bool) -> Array[Dictionary]:
	var known := repo.social.achieved(human_id)
	var now := facts(repo, human_id, manager)
	var found := list(manager)
	for entry: Dictionary in found:
		entry["value"] = float(now.get(str(entry["fact"]), 0.0))
		entry["day"] = int(known.get(str(entry["id"]), -1))
	return found


## Every afternoon: what has been reached since is kept and told.
static func daily(repo: CareerRepository, day: int, _rng: RandomNumberGenerator) -> bool:
	for human: CareerRecords.PlayerRecord in repo.human_players():
		if human.status == "active" and not _check(repo, human.id, false, day):
			return false
	for staff_id: String in repo.manager.humans():
		if repo.get_player(staff_id) == null and not _check(repo, staff_id, true, day):
			return false
	return true


static func _check(repo: CareerRepository, human_id: String, manager: bool, day: int) -> bool:
	for entry: Dictionary in progress(repo, human_id, manager):
		if int(entry["day"]) >= 0 or float(entry["value"]) < float(entry["target"]):
			continue
		if not repo.social.achieve(human_id, str(entry["id"]), day) or not repo.add_news(day, WorldSimulation.NEWS_PEOPLE, WorldSimulation.NOTABLE,
				"Achievement: %s. %s." % [entry["title"], entry["text"]], "" if manager else human_id, "", human_id):
			return false
	return true


static func facts(repo: CareerRepository, human_id: String, manager: bool) -> Dictionary:
	return _manager_facts(repo, human_id) if manager else _player_facts(repo, human_id)


static func _player_facts(repo: CareerRepository, id: String) -> Dictionary:
	var now := repo.social.played_facts(id)
	var titles := repo.social.titles_of(id)
	var prizes := repo.awards.of_player(id)
	var contract := repo.active_contract(id)
	var earned := 0
	for amount: int in repo.awards.earnings_of(id).values():
		earned += amount
	now.merge({"elo": CareerDevelopment.current_elo(repo, id), "clubs": repo.contract_history(id).size(), "club_maps": repo.social.club_maps(id),
		"top_tier": 1 if contract != null and repo.get_organisation(contract.organisation_id).tier == 1 else 0, "titles": titles.x, "big_titles": titles.y,
		"mvps": prizes.filter(func(award: Dictionary) -> bool: return str(award["kind"]) == SeasonAwards.EVENT).size(),
		"best_player": prizes.filter(func(award: Dictionary) -> bool: return str(award["kind"]) == SeasonAwards.PLAYER).size(),
		"ranked_first": 1 if contract != null and repo.circuit.position_of(contract.organisation_id) == 1 else 0,
		"caps": int(repo.nations.record_of(id).get("caps", 0)), "nations_cups": repo.nations.cups_won(id),
		"legend": 1 if repo.awards.legends().any(func(legend: Dictionary) -> bool: return str(legend["player_id"]) == id) else 0,
		"best_friends": repo.social.close_to(id, 70), "fans": OwnFame.count(repo, id), "earned": earned}, true)
	return now


static func _manager_facts(repo: CareerRepository, id: String) -> Dictionary:
	var club := repo.manager.club_of(id)
	var place := repo.circuit.position_of(club) if not club.is_empty() else 0
	var titles := repo.manager.titles(id)
	return {"coaches_nation": 0 if repo.nations.coached_by(id).is_empty() else 1, "nations_cups": repo.nations.cups_coached(id), "jobs": repo.world.staff_contracts(id).size(), "owns": 0 if repo.manager.owned_by(id).is_empty() else 1, "longest": repo.social.longest_job(id, repo.current_day()),
		"wins": repo.social.wins_led(id), "titles": titles, "big_titles": repo.social.big_titles_led(id),
		"best_manager": repo.awards.of_staff(id).filter(func(award: Dictionary) -> bool: return str(award["kind"]) == SeasonAwards.MANAGER).size(),
		"rank_30": 1 if place > 0 and place <= 30 else 0, "rank_10": 1 if place > 0 and place <= 10 else 0, "rank_1": 1 if place == 1 else 0,
		"top_tier": 1 if not club.is_empty() and repo.get_organisation(club).tier == 1 else 0, "money": repo.organisation_balance(club) if not club.is_empty() else 0}
