class_name TownMap
extends RefCounted
## The town around the human: where one can travel to, the rooms of each place, the doors between them and what there is to do in them.
## Plain data. Every room has a stable id; how it looks is not said here ([WorldPlace], docs/WORLD_PLACES.md).

const HOME: String = "home"
const CLUB: String = "club"
const STREET: String = "street"
const GAMING: String = "gaming"
const ARENA: String = "arena"
## Where the team is before a match.
const TEAM_ROOM: String = "arena_team"
const EXIT: StringName = &"exit"
const PLAYER: String = "player"

## Place → name, what it is for, where it is on the map (0-1), opening hours in minutes, for whom ("" anybody, "player"), and its rooms.
## One arrives in, and leaves from, the first room that has the exit.
const PLACES: Dictionary[String, Dictionary] = {
	"home": {"name": "Home", "about": "Your computer, your wardrobe and your bed.", "at": Vector2(0.14, 0.7), "open": Vector2i(0, 1440), "for": "", "rooms": ["home", "home_living"]},
	"club": {"name": "Club house", "about": "Your team practises here.", "at": Vector2(0.47, 0.24), "open": Vector2i(0, 1440), "for": "", "rooms": ["club", "club_lounge", "club_office"]},
	"gaming": {"name": "Gaming centre", "about": "Find matches, train, and meet people from matchmaking.", "at": Vector2(0.62, 0.56), "open": Vector2i(540, 1440), "for": "", "rooms": ["gaming", "gaming_booths"]},
	"gym": {"name": "Gym", "about": "Work out with a teammate.", "at": Vector2(0.27, 0.36), "open": Vector2i(360, 1380), "for": "", "rooms": ["gym", "gym_changing"]},
	"mall": {"name": "Shopping centre", "about": "Clothes, and coats and crates for your weapons.", "at": Vector2(0.4, 0.82), "open": Vector2i(540, 1320), "for": "player", "rooms": ["mall", "mall_clothes", "mall_gear"]},
	"arena": {"name": "Arena", "about": "Matches are played here. Competitions, rankings and the hall of fame.", "at": Vector2(0.83, 0.3), "open": Vector2i(540, 1380), "for": "", "rooms": ["arena", "arena_hall", "arena_team", "arena_stage"]},
	"street": {"name": "High street", "about": "A walk past the shops, and the news stand.", "at": Vector2(0.78, 0.8), "open": Vector2i(0, 1440), "for": "", "rooms": ["street"]},
}

## Room → its name, the rooms its doors lead to ([constant EXIT] = out to the map), what is in it ([constant THINGS]), and how many
## people have room in it. "plain" gives the size (metres) of the simple room it is until somebody designs it.
const ROOMS: Dictionary[String, Dictionary] = {
	"home": {"name": "Your room", "doors": ["home_living"], "things": ["computer", "bed", "wardrobe", "shelf", "calendar"], "people": 0},
	"home_living": {"name": "Living room", "doors": ["exit", "home"], "things": ["tv", "friends"], "people": 0, "plain": Vector2(7.0, 6.0)},
	"club": {"name": "Practice room", "doors": ["exit", "club_lounge", "club_office"], "things": ["practice", "tactics", "plan", "cups"], "people": 10},
	"club_lounge": {"name": "Lounge", "doors": ["club"], "things": ["mates", "feed"], "people": 5, "plain": Vector2(8.0, 7.0)},
	"club_office": {"name": "Office", "doors": ["club"], "things": ["office", "contracts", "staff"], "people": 1, "plain": Vector2(7.0, 6.0)},
	"gaming": {"name": "Gaming centre", "doors": ["exit", "gaming_booths"], "things": ["matchmaking", "amateurs", "match"], "people": 6, "plain": Vector2(12.0, 9.0)},
	"gaming_booths": {"name": "Training booths", "doors": ["gaming"], "things": ["training", "statistics"], "people": 2, "plain": Vector2(8.0, 7.0)},
	"gym": {"name": "Gym", "doors": ["exit", "gym_changing"], "things": ["workout", "fitness"], "people": 6, "plain": Vector2(11.0, 9.0)},
	"gym_changing": {"name": "Changing room", "doors": ["gym"], "things": ["wardrobe"], "people": 0, "plain": Vector2(6.0, 6.0)},
	"mall": {"name": "Shopping centre", "doors": ["exit", "mall_clothes", "mall_gear"], "things": ["kiosk", "sponsors"], "people": 6, "plain": Vector2(14.0, 10.0)},
	"mall_clothes": {"name": "Clothes shop", "doors": ["mall"], "things": ["clothes", "wardrobe"], "people": 1, "plain": Vector2(8.0, 7.0)},
	"mall_gear": {"name": "Gear shop", "doors": ["mall"], "things": ["armoury", "crates", "locker"], "people": 1, "plain": Vector2(8.0, 8.0)},
	"arena": {"name": "Arena", "doors": ["exit", "arena_hall", "arena_team"], "things": ["competitions", "rankings", "nations"], "people": 6, "plain": Vector2(14.0, 10.0)},
	"arena_hall": {"name": "Hall of fame", "doors": ["arena"], "things": ["fame", "shelf"], "people": 2, "plain": Vector2(9.0, 8.0)},
	"arena_team": {"name": "Team room", "doors": ["arena", "arena_stage"], "things": ["lineup"], "people": 10, "plain": Vector2(12.0, 8.0)},
	"arena_stage": {"name": "Stage", "doors": ["arena_team"], "things": ["match"], "people": 0, "plain": Vector2(14.0, 9.0)},
	"street": {"name": "High street", "doors": ["exit", "home_living", "mall_clothes", "gaming", "club", "arena"], "things": ["kiosk"], "people": 4},
}

## Thing → what using it says, and the page of the career's interface it opens for a player and for a manager
## ("-" = not there for them; "" = wherever the interface opens). "club": only for those who have one. "match" is only there on the
## day of one ([MatchNight]).
const THINGS: Dictionary[String, Dictionary] = {
	"computer": {"label": "Sit down at the computer", "pages": ["", ""]},
	"bed": {"label": "Rest", "pages": ["continue", "continue"]},
	"wardrobe": {"label": "Change clothes", "pages": ["wardrobe", "-"]},
	"shelf": {"label": "Look at your achievements", "pages": ["achievements", "achievements"]},
	"calendar": {"label": "Look at the calendar", "pages": ["calendar", "calendar"]},
	"tv": {"label": "Watch the news", "pages": ["news", "news"]},
	"friends": {"label": "Call your friends", "pages": ["coop", "coop"]},
	"practice": {"label": "Train at your place", "pages": ["training", "-"], "club": true},
	"tactics": {"label": "Look at the team", "pages": ["my_team", "squad"], "club": true},
	"plan": {"label": "Read the week's plan", "pages": ["team_week", "team_week"], "club": true},
	"cups": {"label": "Look at the club's cups", "pages": ["my_team", "my_team"], "club": true},
	"mates": {"label": "Sit down with your teammates", "pages": ["teammates", "squad"], "club": true},
	"feed": {"label": "See what people are saying", "pages": ["feed", "feed"]},
	"office": {"label": "Talk about your place", "manager_label": "See the owner", "pages": ["my_manager", "boardroom"], "club": true},
	"contracts": {"label": "Talk to your agent", "manager_label": "Transfers and contracts", "pages": ["my_agent", "transfers"]},
	"staff": {"label": "See the staff", "pages": ["staff", "staff"], "club": true},
	"matchmaking": {"label": "Find a match", "pages": ["matchmaking", "-"]},
	"amateurs": {"label": "See who plays here", "pages": ["amateurs", "amateurs"]},
	"training": {"label": "Train your aim", "pages": ["training", "-"]},
	"statistics": {"label": "Go through your numbers", "manager_label": "Look for players", "pages": ["statistics", "players"]},
	"workout": {"label": "Work out with a teammate", "pages": ["teammates", "-"], "club": true},
	"fitness": {"label": "Ask how fit the team is", "pages": ["team_week", "team_week"], "club": true},
	"kiosk": {"label": "Read the news", "pages": ["news", "news"]},
	"sponsors": {"label": "See your fans and sponsors", "pages": ["fame", "-"]},
	"clothes": {"label": "Go shopping", "pages": ["shopping", "-"]},
	"armoury": {"label": "See your weapons", "pages": ["armoury", "-"]},
	"crates": {"label": "Look at the crates", "pages": ["crates", "-"]},
	"locker": {"label": "Open your match locker", "pages": ["locker", "-"]},
	"competitions": {"label": "See what is played", "pages": ["competitions", "competitions"]},
	"rankings": {"label": "Read the world ranking", "pages": ["rankings", "rankings"]},
	"nations": {"label": "See the national teams", "pages": ["nations", "nations"]},
	"match": {"label": "Play your match", "manager_label": "Lead your team", "pages": ["home", "match_day"]},
	"lineup": {"label": "See who plays", "pages": ["my_team", "squad"], "club": true},
	"fame": {"label": "Walk through the hall of fame", "pages": ["hall", "hall"]},
}


static func place_of(room: String) -> String:
	for place: String in PLACES:
		if (PLACES[place]["rooms"] as Array).has(room):
			return place
	return ""


## The room one arrives in.
static func entrance(place: String) -> String:
	for room: String in PLACES[place]["rooms"]:
		if (ROOMS[room]["doors"] as Array).has(String(EXIT)):
			return room
	return ""


## Why somebody cannot go to a place at [param minute], or "". Home is always open. Pure.
static func closed(place: String, manager: bool, has_club: bool, minute: int) -> String:
	if not PLACES.has(place):
		return "There is no such place."
	if manager and str(PLACES[place]["for"]) == PLAYER:
		return "Only in a player's career."
	if place == CLUB and not has_club:
		return "You have no club yet."
	var hours := PLACES[place]["open"] as Vector2i
	if minute < hours.x or minute >= hours.y:
		return "Opens at %s." % GameDate.clock(hours.x)
	return ""


## What somebody can use in a room: {id, label, page}. Pure.
static func things(room: String, manager: bool, has_club: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id: String in ROOMS[room]["things"]:
		var thing := THINGS[id]
		var page := str((thing["pages"] as Array)[1 if manager else 0])
		if page != "-" and (has_club or not bool(thing.get("club", false))):
			found.append({"id": StringName(id), "label": str(thing.get("manager_label", thing["label"]) if manager else thing["label"]), "page": StringName(page)})
	return found


## The doors of a room somebody can go through: {id, label}. Pure.
static func doors(room: String, manager: bool, has_club: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id: String in ROOMS[room]["doors"]:
		if id == String(EXIT):
			found.append({"id": EXIT, "label": "Go somewhere"})
			continue
		var place := place_of(id)
		if manager and str(PLACES[place]["for"]) == PLAYER or place == CLUB and not has_club:
			continue
		found.append({"id": StringName(id), "label": "Go into: %s" % ROOMS[id]["name"] if place == place_of(room) else "Go in: %s" % PLACES[place]["name"]})
	return found
