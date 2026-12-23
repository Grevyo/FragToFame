class_name TeamTalk
extends RefCounted
## What a manager says to the team during a match, and what it does to each player. Nothing here works by
## itself: calm words help someone who is rattled, demands wake up a professional who is playing badly and
## upset a hot head, praise lifts who earned or needs it and makes a lazy player ease off. How much gets
## across depends on the manager's gift for motivating people and on how often they have already spoken.
## Pure rules.

const CALM: String = "calm"
const DEMAND: String = "demand"
const PRAISE: String = "praise"
const KINDS: Array[String] = [CALM, DEMAND, PRAISE]
const NAMES: Dictionary[String, String] = {CALM: "Calm them down", DEMAND: "Demand more", PRAISE: "Praise them"}
## Ability points that the perfect word from the perfect speaker is worth.
const POINTS: float = 4.0
## What is left of the effect with every further talk on the same map.
const REPEAT: float = 0.45


## How a player takes it, -1 (badly) to 1 (exactly what they needed). [param person]: professionalism,
## ambition, temperament (low: hot-headed) and ego, 1-20. [param playing]: -1 dreadful to 1 brilliant.
## [param rattled]: 0 to 1, how much the match is getting to them.
static func reaction(kind: String, person: Dictionary, playing: float, rattled: float) -> float:
	var hot := clampf((10.5 - float(person.get("temperament", 10))) / 9.5, -1.0, 1.0)
	var drive := clampf((float(person.get("professionalism", 10)) + float(person.get("ambition", 10)) - 21.0) / 19.0, -1.0, 1.0)
	var ego := clampf((float(person.get("ego", 10)) - 10.5) / 9.5, -1.0, 1.0)
	var value := 0.0
	match kind:
		CALM:
			# Someone who is flying does not want to be slowed down.
			value = rattled * (1.0 + 0.3 * hot) - maxf(playing, 0.0) * 0.4
		DEMAND:
			value = maxf(-playing, 0.0) * 0.6 + drive * 0.5 - maxf(hot, 0.0) * 0.6 - rattled * 0.7 - maxf(playing, 0.0) * maxf(ego, 0.0) * 0.6
		PRAISE:
			value = playing * 0.5 + maxf(ego, 0.0) * 0.25 + rattled * 0.2 - maxf(-drive, 0.0) * maxf(playing, 0.0) * 0.8
	return clampf(value, -1.0, 1.0)


## Ability points a reaction is worth from a manager with [param motivation], after [param before] talks
## on this map.
static func points(value: float, motivation: float, before: int) -> float:
	# A poor speaker gets less across, and does more harm with the wrong words.
	var gift := clampf(motivation / 100.0, 0.0, 1.0)
	return value * POINTS * (0.35 + 0.65 * gift if value > 0.0 else 1.15 - 0.6 * gift) * pow(REPEAT, before)


static func reaction_word(value: float) -> String:
	if value >= 0.35:
		return "fired up"
	if value >= 0.1:
		return "took it well"
	return "no reaction" if value > -0.1 else ("not impressed" if value > -0.35 else "upset")


## How a player is doing from kills and deaths over [param rounds], -1 to 1.
static func playing(kills: int, deaths: int, rounds: int) -> float:
	return clampf((kills - deaths) / maxf(rounds, 1.0) * 1.8, -1.0, 1.0) if rounds > 0 else 0.0


## How much the match is getting to a player: rounds dying without a kill, rounds the team lost in a row,
## and little composure.
static func rattled(player: MatchEngine.SimPlayer, team: MatchEngine.SimTeam) -> float:
	var shaky := clampf((95.0 - player.skill(&"composure")) / 60.0, 0.1, 1.2)
	return clampf((maxi(player.bad_rounds - 1, 0) * 0.3 + maxi(team.loss_streak - 1, 0) * 0.15) * shaky, 0.0, 1.0)
