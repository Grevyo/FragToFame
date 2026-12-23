class_name CareerMatchmakingPage
extends CareerHomePage
## Amateur matches: where the player stands, the next match, and the last ones. The match card is the one on Home.

const SHOWN: int = 10


func get_page_title() -> String:
	return "Matchmaking"


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	var me := career().human_player_id
	_fixture_card = UIFactory.card(self, "Your next match", true)
	_refresh_fixture_card()
	var elo := CareerDevelopment.current_elo(repo, me)
	var change := int(repo.amateur_rating(me).get("last_change", 0))
	var played: Array[CareerFixture] = []
	var wins := 0
	for fixture: CareerFixture in repo.fixtures(me, 1000):
		if fixture.result != null and fixture.setup.competition == CareerFixtures.COMPETITION:
			played.append(fixture)
			wins += 1 if fixture.result.winner_side() == "home" else 0
	var standing := UIFactory.card(self, "Where you stand")
	UIFactory.key_value_grid(standing, [
		PackedStringArray(["ELO", "%d (%+d last match)" % [elo, change] if change != 0 else str(elo)]),
		PackedStringArray(["Won and lost", "%d – %d" % [wins, played.size() - wins]])] as Array[PackedStringArray])
	standing.add_child(UIFactory.label("The higher your ELO, the better the people you play with and against, and the more clubs notice you.",
		&"MutedLabel", true))
	var card := UIFactory.card(self, "Last matches")
	if played.is_empty():
		card.add_child(UIFactory.label("No matches yet.", &"MutedLabel"))
		return
	var rows: Array[PackedStringArray] = []
	for fixture: CareerFixture in played.slice(0, SHOWN):
		var result := fixture.result
		rows.append(PackedStringArray([GameDate.format(fixture.scheduled_day), fixture.setup.away_team_name, map_name(fixture.setup.map_id),
			"%s %d–%d" % ["Won" if result.winner_side() == "home" else "Lost", result.home_score, result.away_score]]))
	UIFactory.table(card, PackedStringArray(["Date", "Against", "Map", "Result"]), rows)
