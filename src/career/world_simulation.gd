class_name WorldSimulation
extends RefCounted
## The living world: what happens to a career's database on each day that passes. Called by
## [CareerCalendar] (the only date writer) inside the same transaction as the date change, so a
## day either happens completely or not at all.
##
## Every day:   series results move form and reputation; contracts end (renewed or released);
##              organisations short of starters sign free agents; weekly (busiest in the
##              January and July windows, sooner when in poor form) they buy or sign upgrades;
##              season openings make news;
##              on Mondays owners judge their managers ([JobSecurity]), clubs without one look for
##              a manager ([WorldStaff]) and managers decide how to play ([ManagerDecisions]);
##              finished league seasons close with prizes and records, promotion and
##              relegation ([WorldSeasons]); cup rounds are drawn and finals close the cup
##              ([CareerCups]);
##              organisations may invite an unsigned human to a trial ([CareerOffers]); a
##              contracted human's due league series is booked to play ([CareerLeagueMatches]).
##              national teams find coaches, name squads and play for the Nations Cup ([NationsCup]).
## Each month:  AI players develop or decline by what their month was like ([PlayerGrowth]), young
##              substitutes who have outgrown a starter take their place, the world's opinion catches up with the truth,
##              reputations drift back towards what an organisation's level supports, and
##              money moves: income in, wages out, humans paid ([WorldFinance]); a struggling
##              human starter may be benched, a benched one recalled ([CareerHumanContracts]).
## Each year:   veterans retire and a class of original rookies enters the scene.
##
## Humans are never developed or re-rated by the world: their skill is the person, and their
## reputation only moves through matches they play (amateur matches, their league series).

## News importance. Continue (FM-style) stops on headlines.
const MINOR: int = 1
const NOTABLE: int = 2
const HEADLINE: int = 3
## News kinds (stable ids stored in saves).
const NEWS_CONTRACT: String = "contract"
const NEWS_RELEASE: String = "release"
const NEWS_SIGNING: String = "signing"
const NEWS_RETIREMENT: String = "retirement"
const NEWS_ROOKIES: String = "rookies"
## A manager or other staff comes, goes, or starts a second career.
const NEWS_STAFF: String = "staff"
## Sponsors, owners, building work, and clubs that open or close.
const NEWS_CLUB: String = "club"
const NEWS_SEASON: String = "season"
const NEWS_NEW_YEAR: String = "new_year"
const NEWS_OFFER: String = "offer"
const NEWS_TRANSFER: String = "transfer"
const NEWS_LOAN: String = "loan"
## Stories about people: moods, friendships, rivalries, goals, life events ([CareerPeople]).
const NEWS_PEOPLE: String = "people"
## A team's week: bootcamps, injuries and returns ([TeamWeeks]).
const NEWS_TEAM: String = "team"
## A young player improving fast.
const NEWS_BREAKTHROUGH: String = "breakthrough"
## Something a player said to the press.
const NEWS_INTERVIEW: String = "interview"

## Form after a series: old form × KEEP + GAIN × outcome (outcome 1 = clean sweep, −1 = swept).
const FORM_KEEP: float = 0.6
const FORM_GAIN: float = 40.0
## Strength points per form point when simulating series (±100 form = ±3 ability points).
const FORM_STRENGTH: float = 0.03
## Reputation: Elo-style on the 0–100 scale. Expected score from the reputation gap.
const REPUTATION_SCALE: float = 25.0
## Points at stake per series, by competition tier.
const REPUTATION_K: Dictionary[int, float] = {1: 6.0, 2: 4.5, 3: 3.0, 4: 2.0}
## Share of an organisation's change that its AI starters receive.
const PLAYER_SHARE: float = 0.5
## Monthly drift of organisation reputation towards its tier's typical range.
const ORG_DRIFT_MARGIN: int = 5
## Monthly chances: a free agent is forgotten a little; a signed player converges on the team.
const FREE_AGENT_FADE: float = 0.5
const PLAYER_CONVERGE: float = 0.3
## Amateurs turn professional at New Year until the world has this many players for each organisation;
## some always do.
const PLAYERS_PER_CLUB: float = 7.6
const FEWEST_ROOKIES: int = 4
## Tens of minutes after midnight between which messages arrive: 13:00 to 21:00.
const MESSAGES: Vector2i = Vector2i(78, 126)
## When the prizes of the year are given, on its last evening.
const GALA: int = 23 * 60 + 15
## Retirements notable enough to be their own story.
const NOTABLE_REPUTATION: int = 60


## The world's morning on [param day], in order, as timed phases ({minute, label, work}) the
## calendar runs one at a time ([CalendarDay]); work is func(repo, day, rng) -> bool. Phases that
## do not apply that day (the new year, the monthly review) are left out.
static func day_phases(day: int) -> Array[Dictionary]:
	var phases: Array[Dictionary] = [_phase(6 * 60, "Club finances", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return WorldFinance.ensure(repo, today) and WorldFoundation.ensure(repo, today, rng) and Sponsors.ensure(repo, today, rng) and Agents.ensure(repo, today, rng) \
			and ClubBoard.plan(repo, today, rng) and ClubBoard.finish_works(repo, today) and ClubBoard.review(repo, today) \
			and ClubLife.yearly(repo, today, rng))]
	if GameDate.day_of_year(day) == 0:
		phases.append(_phase(6 * 60 + 30, "New year: new seasons", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
			return _new_year(repo, today, rng)))
	if MapRotation.is_change_day(day):
		phases.append(_phase(6 * 60 + 45, "Maps in play", MapRotation.change))
	phases.append(_phase(7 * 60, "Competitions", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return CareerCompetitions.daily(repo, today) and _season_openings(repo, today)))
	phases.append(_phase(7 * 60 + 30, "National teams", NationsCup.daily))
	phases.append(_phase(8 * 60, "Looking back", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return YearReview.daily(repo, today, rng) and WeekBest.daily(repo, today, rng)))
	if GameDate.month_and_day(day).y == 1 and day > 0:
		phases.append(_phase(8 * 60, "Monthly review", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
			return WorldDevelopment.monthly(repo, today, rng) and ManagerDecisions.review_lineups(repo, today) and _reputation_drift(repo, today, rng) \
				and WorldFinance.monthly(repo, today) and Sponsors.monthly(repo, today, rng) and ClubBoard.help(repo, today, rng) \
				and CareerSeriesEngine.monthly(repo, today) and CareerPeople.monthly(repo, today, rng) \
				and WorldStaff.monthly(repo, today, rng) and WorldAmateurs.monthly(repo, today, rng) \
				and Academies.monthly(repo, today, rng) and ClubKnowledge.monthly(repo) and ManagerDeals.monthly(repo, today) and Agents.monthly(repo, today, rng) \
				and Storylines.monthly(repo, today)))
	phases.append(_phase(9 * 60, "Contracts", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return Loans.settle(repo, today, rng) and SquadPromises.settle(repo, today, rng) and WorldMarket.process_contracts(repo, today, rng)))
	phases.append(_phase(10 * 60, "Scouting", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return Agents.weekly(repo, today, rng) and ClubKnowledge.weekly(repo, today, rng)))
	phases.append(_phase(10 * 60 + 30, "Transfer market", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return WorldMarket.transfers(repo, today, rng) and WorldMarket.sign_prospects(repo, today, rng) \
			and Loans.arrange(repo, today, rng)))
	phases.append(_phase(11 * 60 + 30, "Squads", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return WorldMarket.fill_rosters(repo, today, rng)))
	phases.append(_phase(11 * 60 + 40, "Managers", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return PlayerTalks.weekly(repo, today, rng) and JobSecurity.weekly(repo, today, rng) and (GameDate.weekday(today) != 0 or WorldStaff.find_managers(repo, today, rng) and HumanManager.weekly(repo, today)) \
			and ManagerDecisions.set_styles(repo, today)))
	phases.append(_phase(11 * 60 + 45, "Team schedules", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
		return TeamWeeks.ensure(repo, today, rng)))
	phases.append(_phase(12 * 60 + 30, "Match bookings", func(repo: CareerRepository, today: int, _rng: RandomNumberGenerator) -> bool:
		return CareerLeagueMatches.schedule_due(repo, today) and NationsCup.book(repo, today) and PressRoom.before_matches(repo, today)))
	return phases


## What reaches the humans in the afternoon and evening, each at another time from day to day.
static func later_phases(day: int) -> Array[Dictionary]:
	var phases: Array[Dictionary] = [_phase(_some_time(day, "offers", 3), "Offers and invitations", CareerOffers.daily),
		_phase(_some_time(day, "answers", 7), "Clubs answer bids", ManagerDeals.daily),
		_phase(_some_time(day, "manager", 9), "Managers, agents and their players", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
			return OwnManager.daily(repo, today, rng) and OwnAgent.daily(repo, today, rng) \
				and DressingRoom.daily(repo, today, rng) and OwnFame.daily(repo, today, rng) and Achievements.daily(repo, today, rng) and YearGoals.daily(repo, today, rng))]
	if GameDate.day_of_year(day) == GameDate.DAYS_PER_YEAR - 1:
		phases.append(_phase(GALA, "The prizes of the year", func(repo: CareerRepository, today: int, rng: RandomNumberGenerator) -> bool:
			return SeasonAwards.yearly(repo, today, rng) and Legends.yearly(repo, today, rng)))
	return phases


## A minute between [constant MESSAGES] on [param day]. Its last digit is [param last], which keeps the kinds of
## messages and the matches from ever sharing one.
static func _some_time(day: int, about: String, last: int) -> int:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s|%d" % [about, day])
	return dice.randi_range(MESSAGES.x, MESSAGES.y) * 10 + last


static func _phase(minute: int, label: String, work: Callable) -> Dictionary:
	return {"minute": minute, "label": label, "work": work}


## Simulated strength bonus from an organisation's form.
static func form_bonus(repo: CareerRepository, org_id: String) -> float:
	return repo.organisation_form(org_id) * FORM_STRENGTH


## Form after a series with [param outcome] in −1..1.
static func next_form(form: int, outcome: float) -> int:
	return clampi(roundi(form * FORM_KEEP + FORM_GAIN * outcome), -100, 100)


## Expected series score of a side with reputation [param own] against [param other] (0..1).
static func expected_score(own: int, other: int) -> float:
	return 1.0 / (1.0 + pow(10.0, (other - own) / REPUTATION_SCALE))


## Reputation change of the home side: positive for an upset win, small for a favourite's win.
static func reputation_change(home: int, away: int, home_won: bool, tier: int) -> float:
	var k: float = REPUTATION_K.get(tier, REPUTATION_K[4])
	return k * ((1.0 if home_won else 0.0) - expected_score(home, away))


## Applies a finished organisation series to both sides' form and reputation (and their AI
## starters' reputation). [param score]: maps won (home, away). [param played]: a human played
## the series, so human starters' reputation moves too (only real games move theirs).
static func apply_series(repo: CareerRepository, home_id: String, away_id: String, score: Vector2i,
		best_of: int, tier: int, day: int, rng: RandomNumberGenerator, played: bool = false) -> bool:
	@warning_ignore("integer_division")
	var target := float(best_of / 2 + 1)
	var outcome := float(score.x - score.y) / target
	var home_rep := repo.organisation_reputation(home_id)
	var away_rep := repo.organisation_reputation(away_id)
	var change := reputation_change(home_rep, away_rep, score.x > score.y, tier)
	if not PressRoom.after_series(repo, home_id, away_id, score, expected_score(home_rep, away_rep), tier, day):
		return false
	if not Storylines.after_series(repo, home_id if score.x > score.y else away_id, away_id if score.x > score.y else home_id, tier, day):
		return false
	if not WorldFinance.award_series(repo, home_id if score.x > score.y else away_id, tier, day):
		return false
	for side: Array in [[home_id, outcome, change, home_rep], [away_id, -outcome, -change, away_rep]]:
		var org_id := str(side[0])
		var delta := float(side[2])
		if not repo.set_organisation_form(org_id, next_form(repo.organisation_form(org_id), float(side[1])), day):
			return false
		if not repo.set_organisation_reputation(org_id, int(side[3]) + stochastic_round(delta, rng), day):
			return false
		for entry: Dictionary in repo.lineup(org_id):
			if bool(entry["is_human"]) and not played:
				continue
			var player_id := str(entry["player_id"])
			var step := stochastic_round(delta * PLAYER_SHARE, rng)
			if step != 0 and not repo.set_reputation(player_id, repo.reputation(player_id) + step, day):
				return false
	return true


## Rounds up or down with probability equal to the fraction, so small changes add up fairly.
static func stochastic_round(value: float, rng: RandomNumberGenerator) -> int:
	var whole := floorf(value)
	return int(whole) + (1 if rng.randf() < value - whole else 0)


static func _new_year(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var retired: Array[Dictionary] = []
	var wanted := roundi(repo.organisation_count() * PLAYERS_PER_CLUB)
	if not WorldDevelopment.retirements(repo, day, rng, retired) \
			or not WorldDevelopment.give_up(repo, repo.player_count(false) + FEWEST_ROOKIES - wanted, day, retired):
		return false
	for player: Dictionary in retired:
		var team := "" if str(player["org_name"]).is_empty() else " after playing for %s" % player["org_name"]
		if not repo.add_news(day, NEWS_RETIREMENT, NOTABLE if int(player["reputation"]) >= NOTABLE_REPUTATION else MINOR,
				("%s retires at %d%s." if int(player["age"]) >= 26 or not team.is_empty() else "%s, still without a team at %d, gives up on a professional career%s.") % [
					player["nickname"], int(player["age"]), team], str(player["id"])):
			return false
	var rookies: Array[String] = []
	if not WorldRookies.generate(repo, maxi(wanted - repo.player_count(false), FEWEST_ROOKIES), day, rng, rookies):
		return false
	if not repo.add_news(day, NEWS_ROOKIES, MINOR, "%d amateurs turn professional as free agents." % rookies.size()):
		return false
	if not Memories.new_year(repo, day, rng) or not WorldStaff.new_year(repo, retired, day, rng) or not WorldAmateurs.new_year(repo, day, rng):
		return false
	return repo.add_news(day, NEWS_NEW_YEAR, HEADLINE, "%s begins: %d player%s retired over the break and %d rookies arrived."
		% [GameDate.format_year(day), retired.size(), "" if retired.size() == 1 else "s", rookies.size()])


## News for league seasons that start today; a headline when a human's organisation plays.
static func _season_openings(repo: CareerRepository, day: int) -> bool:
	var starting := repo.seasons_starting(day)
	if starting.is_empty() or day == 0:
		return true
	var human_clubs: Dictionary[String, String] = {}
	for human: CareerRecords.PlayerRecord in repo.human_players():
		human_clubs[human.id] = repo.human_club(human.id)
	for staff_id: String in repo.manager.humans():
		human_clubs[staff_id] = repo.human_club(staff_id)
	for season: Dictionary in starting:
		var headline := "The %s%s starts today" % [season["name"], " season" if str(season["kind"]) == "league" else ""]
		var told := 0
		for human_id: String in human_clubs:
			if human_clubs[human_id].is_empty() or not repo.is_league_entrant(str(season["competition_id"]), int(season["season_year"]), human_clubs[human_id]):
				continue
			told += 1
			if not repo.add_news(day, NEWS_SEASON, HEADLINE, headline + " with your organisation in it.", "", human_clubs[human_id], human_id):
				return false
		if told < human_clubs.size() and not repo.add_news(day, NEWS_SEASON, NOTABLE if int(season["tier"]) <= 2 else MINOR, headline + "."):
			return false
	return true


## Monthly: organisations far from their tier's typical reputation drift back by a point; free
## agents fade from memory; signed players converge on their organisation's standing.
static func _reputation_drift(repo: CareerRepository, day: int, rng: RandomNumberGenerator) -> bool:
	var org_reputation: Dictionary[String, int] = {}
	for entry: Dictionary in repo.organisations():
		var org := entry["organisation"] as CareerRecords.OrganisationRecord
		var value := int(entry["reputation"])
		var profile: Array = WorldGenerator.TIER_PROFILE.get(org.tier, WorldGenerator.TIER_PROFILE[4])
		var low := int(profile[1]) - ORG_DRIFT_MARGIN
		var high := int(profile[2]) + ORG_DRIFT_MARGIN
		var drifted := value + (1 if value < low else (-1 if value > high else 0))
		if drifted != value and not repo.set_organisation_reputation(org.id, drifted, day):
			return false
		org_reputation[org.id] = drifted
	for found: Dictionary in repo.ai_players():
		var id := str(found["id"])
		var value := int(found["reputation"])
		var next := value
		if found["organisation_id"] == null:
			if value > 1 and rng.randf() < FREE_AGENT_FADE:
				next -= 1
		elif rng.randf() < PLAYER_CONVERGE:
			next += signi(org_reputation.get(str(found["organisation_id"]), value) - value)
		if next != value and not repo.set_reputation(id, next, day):
			return false
	return true
