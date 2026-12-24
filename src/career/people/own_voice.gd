class_name OwnVoice
extends RefCounted
## What a human professional says to everybody who follows them, once a day. How it goes down depends on what they have just done, who
## reads it and how often they speak: boasting pays after a great match and is mocked after a bad one, and teammates read it too.

const PROUD: String = "proud"
const TEAM: String = "team"
const THANKS: String = "thanks"
const HONEST: String = "honest"
const TONES: Dictionary[String, String] = {PROUD: "Show some pride", TEAM: "Praise the team", THANKS: "Thank the fans", HONEST: "Be honest about it"}
const WORDS: Dictionary[String, Array] = {
	PROUD: ["Some people play this game. I win it.", "Everybody said I couldn't. Look again.", "Who's next?"],
	TEAM: ["Best five I have ever played with. Nothing more to say.", "They make me look good. Every single match.", "Credit to the whole team, on and off the server."],
	THANKS: ["You are loud even through a headset. Thank you.", "Every message gets read. Thank you for being there.", "None of this without you."],
	HONEST: ["Not good enough from me. Back to work.", "I have seen the rounds again. I know what to fix.", "We will be better. I will be better."],
}
## The days a match is still talked about, and what every post of the last week leaves of the next one's effect.
const FRESH_DAYS: int = 3
const TIRED_OF: float = 0.7


## How the crowd takes it: about -1.5 to 1.5. [param last]: {maps, rating, won (share)} of the days before. Pure.
static func taken(tone: String, last: Dictionary) -> float:
	var played := int(last["maps"]) > 0
	# What they did, from -1 (awful) to 1 (brilliant); 0 when there was no match.
	var did := clampf((float(last["rating"]) - 1.0) * 2.5 + (float(last["won"]) - 0.5) * 0.8, -1.0, 1.0) if played else 0.0
	match tone:
		PROUD:
			return did * 1.5 if played else -0.3
		TEAM:
			return 0.4 + absf(did) * 0.3 if played else 0.1
		THANKS:
			return 0.4 + maxf(did, 0.0) * 0.4
		HONEST:
			return -did * 0.9 if played else 0.0
	return 0.0


## Fans won or lost. Pure.
static func fans(count: int, how: float, lately: int) -> int:
	return roundi((30.0 + count * 0.012) * how * pow(TIRED_OF, lately))


## What a teammate makes of it, in points between the two of them. [param person]: their character. Pure.
static func mate_feels(tone: String, person: Dictionary, last: Dictionary) -> float:
	match tone:
		PROUD:
			# Big egos want the stage for themselves; nobody likes boasting after a defeat.
			return -maxf(int(person.get("ego", 10)) - 9, 0.0) * 0.2 - (1.0 if int(last["maps"]) > 0 and float(last["won"]) < 0.5 else 0.0)
		TEAM:
			return int(person.get("sociability", 10)) * 0.12
		HONEST:
			return int(person.get("professionalism", 10)) * 0.08
	return 0.0


## The matches everybody still talks about: {maps, rating, won}.
static func lately(repo: CareerRepository, player_id: String) -> Dictionary:
	var since := repo.current_day() - FRESH_DAYS + 1
	var maps := OwnStatistics.matches(repo, player_id, OwnStatistics.ALL, OwnStatistics.MONTH).filter(func(line: Dictionary) -> bool: return int(line["day"]) >= since)
	return {"maps": maps.size(), "rating": OwnStatistics.rating(maps), "won": float(OwnStatistics.wins(maps)) / maxi(maps.size(), 1)}


## Says it. Returns "" or why not.
static func post(repo: CareerRepository, player_id: String, tone: String, rng: RandomNumberGenerator = null) -> String:
	if not TONES.has(tone):
		return "There is nothing like that to say."
	var day := repo.current_day()
	if repo.get_player(player_id).status != "active":
		return "Your playing days are over."
	if not repo.social.post_of(player_id, day).is_empty():
		return "You have said something today."
	var dice := rng
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	var last := lately(repo, player_id)
	var how := taken(tone, last) + dice.randf_range(-0.15, 0.15)
	var before := OwnFame.count(repo, player_id)
	var change := fans(before, how, repo.social.posts_since(player_id, day - 6))
	change = maxi(change, -before)
	var text: String = (WORDS[tone] as Array)[dice.randi_range(0, (WORDS[tone] as Array).size() - 1)]
	var ok := repo.transaction(func() -> bool:
		if not repo.social.add_post(player_id, day, repo.clock(), tone, text, change) or not repo.social.set_fans(player_id, day, before + change, "what you posted"):
			return false
		var contract := repo.active_contract(player_id)
		if contract == null:
			return true
		for member: Dictionary in repo.roster(contract.organisation_id):
			var mate := member["player"] as CareerRecords.PlayerRecord
			if mate.is_human:
				continue
			var step := WorldSimulation.stochastic_round(mate_feels(tone, repo.person(mate.id), last), dice)
			if step != 0 and not repo.set_relationship(player_id, mate.id, repo.relationship(player_id, mate.id) + step, day):
				return false
		return true)
	return "" if ok else "That could not be saved."


## How a post went down, in words.
static func reaction(change: int) -> String:
	if change == 0:
		return "Hardly anybody noticed."
	return "%s new fans." % OwnFame.grouped(change) if change > 0 else "%s people stopped following you." % OwnFame.grouped(-change)
