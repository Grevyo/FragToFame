class_name CareerGuide
extends RefCounted
## How the career works, in short topics for whoever plays it. Every page of the hub has one ([method for_page]). Text only.
## Each topic: {id, title, for ("" both, "player", "manager"), pages, text (paragraphs)}.

const PLAYER: String = "player"
const MANAGER: String = "manager"
const TOPICS: Array[Dictionary] = [
	{"id": "start_player", "title": "Your first days as a player", "for": PLAYER, "pages": [&"home", &"inbox"], "text": [
		"You begin without a club. Play matchmaking: clubs only invite people they have seen, so your first few matches decide when the first invitation comes.",
		"An invitation is a trial, a short match next to four of the club's players. Play well there and a contract offer follows. You answer it on Home.",
		"Your road to the top on Home always shows the next step.",
		"You can play a match yourself or have it simulated. Simulated matches go by what you have shown in drills, scrims and matches; your own go by how you play."]},
	{"id": "start_manager", "title": "Your first days as a manager", "for": MANAGER, "pages": [&"home", &"inbox"], "text": [
		"You need a club. You hear of free jobs that might suit you on Mondays; apply on My Career, or start a club of your own with the money people will back you with.",
		"Then you need five players, on Transfers & Contracts. Free agents cost no fee, only their pay.",
		"Decide how the team plays on Squad & Tactics. On the day of a match, Match Day lets you lead them; if you do not go, your staff do.",
		"Whatever you do not want to decide yourself, leave to your staff: tick or untick it on My Career."]},
	{"id": "room", "title": "Your room and outside", "for": "", "pages": [], "text": [
		"A career begins in your room. The computer on the desk is this menu; the wardrobe, the shelf, the calendar and the bed lead to pages of it. Get up again with Your room, at the bottom left.",
		"The room shows how you are doing: your club's colours, the cups you have won, and a better place to live as you climb.",
		"Doors lead from room to room. The front door opens a map of the town: the club house, a gaming centre, a gym, a shopping centre, an arena and the high street. Getting there takes no time, some places close at night, and the map says who you know is where.",
		"On the day of a match the map says where it is played. Your team meets in the team room of the arena two hours before, and the match starts from the stage. Games from the matchmaking queue start at the gaming centre.",
		"The bed lets time pass, and so does Escape anywhere else. It stops when something needs you.",
		"People say what is on their mind; talk to them again to see more about them. Your squad comes together for practice, and at night nobody is about.",
		"You never have to walk. Settings lets a career open straight in the menu."]},
	{"id": "time", "title": "How time passes", "for": "", "pages": [&"calendar"], "text": [
		"Continue lets time pass until something needs you: a match, an offer, a question, a headline or a new day. It is a clock, not a day counter, so a day has room for several matches.",
		"Holiday lets a longer time pass. It still stops for your own matches, unless you have them simulated.",
		"The Inbox lists everything that waits for an answer. Most things have a last day, and no answer is an answer too."]},
	{"id": "matchmaking", "title": "Matchmaking and friends", "for": PLAYER, "pages": [&"matchmaking"], "text": [
		"Queue alone or bring up to four people: friends you met in earlier matches, teammates who are online, or real friends who play in this career.",
		"Your ELO decides whom you meet. The higher it is, the better the players and the more clubs look.",
		"The queue is empty at night, and there has to be enough time before your next match."]},
	{"id": "noticed", "title": "How clubs see you", "for": PLAYER, "pages": [&"profile", &"my_agent"], "text": [
		"The numbers on your profile are what the world believes, not what you can do. They never change how you aim or move in a match.",
		"Matches, training and trials are evidence. Better clubs want to have seen more, and want better.",
		"An agent tells more clubs about you and talks for you when there is an offer, for a share of your salary."]},
	{"id": "training", "title": "Training", "for": PLAYER, "pages": [&"training", &"team_week"], "text": [
		"You play every drill and scrim yourself, and the world judges you by your scores.",
		"Your measured level comes from drills, scrims and your own matches. A match you have simulated goes by it, so practice pays there too. When you play yourself, only your own hands count.",
		"The Aim Trainer on the main menu has the same drills without a career, with a rating and what to work on.",
		"Once you have a club, Team Week shows its sessions. Your manager notices whether you turn up."]},
	{"id": "manager_talk", "title": "You and your manager", "for": PLAYER, "pages": [&"my_manager", &"my_team"], "text": [
		"Your manager judges you like everybody else: your level, your last matches, whether you train with the team, and how you two get on.",
		"You are never dropped without a warning. It comes with a goal and a day, and Home shows both.",
		"You can ask for a place, a raise, another role, a loan or a move. What you hear depends on who they are and where you stand."]},
	{"id": "people", "title": "Teammates", "for": PLAYER, "pages": [&"teammates"], "text": [
		"There is one evening a day: spend it with a teammate, or stream. People differ, so look at their character first, and mind the night before a match.",
		"Now and then someone wants a word with you. There is no right answer; it depends on who hears it.",
		"Teammates who like you come along to matchmaking more often, and a five that gets on is better together when a match is simulated."]},
	{"id": "fame", "title": "Fans and personal sponsors", "for": PLAYER, "pages": [&"fame"], "text": [
		"People follow players who play well, win prizes, are at a big club or speak their mind. When little is seen of you, some leave.",
		"Sponsors pay by the month and want something for it. Miss it once and they pay half; miss it twice and they are gone."]},
	{"id": "looks", "title": "Money, clothes and weapons", "for": PLAYER, "pages": [&"wardrobe", &"shopping", &"locker", &"armoury", &"crates"], "text": [
		"Money comes from your salary, bonuses, sponsors, streams and amateur wins.",
		"Clothes, Coats and Magnets change how you and your weapons look and nothing else."]},
	{"id": "statistics", "title": "Ratings and statistics", "for": "", "pages": [&"statistics", &"player", &"players", &"compare", &"series"], "text": [
		"The F2F rating sums up a match in one number: 1.00 is an average player. It counts kills, damage, rounds with a contribution (KAST) and staying alive, each per round.",
		"ADR is damage a round. An opening duel is the first kill of a round. A trade is a kill soon after a teammate died to that opponent. A clutch is a round you finish alone.",
		"Three things are kept apart: what was recorded, what the world believes, and how well known somebody is."]},
	{"id": "squad", "title": "Squad and tactics", "for": MANAGER, "pages": [&"squad", &"my_team"], "text": [
		"Choose five, their roles and who leads on the server. Pace is how quickly the team acts, risk how much it gambles, structure how much is rehearsed.",
		"Players do better in a style that suits them, and a team needs time with a new one.",
		"You can have another plan for a single map."]},
	{"id": "match_day", "title": "Match day", "for": MANAGER, "pages": [&"match_day", &"match_view"], "text": [
		"Watch the match round by round and step in: time-outs, a word at half-time, a change of style or of a player.",
		"What you say works differently on different people, and wears off when it is always the same.",
		"Afterwards the match report shows every map, and any round can be watched in 3D."]},
	{"id": "week", "title": "The training week", "for": MANAGER, "pages": [&"team_week"], "text": [
		"The staff plan each week from Monday. You set how hard it is and what it is about.",
		"Hard weeks teach more and tire more. Tired players play worse and get injured more easily.",
		"How good a session is depends on the staff, the facilities and the players' attitude.",
		"On Squad & Tactics every player can have a plan: something to work on, a new role to learn, or an older teammate to learn from."]},
	{"id": "transfers", "title": "Buying, selling and contracts", "for": MANAGER, "pages": [&"transfers"], "text": [
		"First the club: they answer a bid within days, with a yes, a no or a price. Then the player, with pay, years and perhaps a promise.",
		"Promises count. Somebody who was promised a place and does not get it is let down and may want to leave.",
		"A buy-out is a sum in a contract for which any club may take the player, and theirs cannot refuse. The ambitious ask for less if you offer one. It ends with the contract, so renew in time.",
		"Watch how long contracts run: whoever is not renewed can go for nothing.",
		"The very best cost far more than the rest, and any club at your level that pays much better can turn a player's head."]},
	{"id": "unhappy", "title": "Unhappy players and the owner", "for": MANAGER, "pages": [&"manager_career"], "text": [
		"Players who are unhappy come to you. What helps depends on them and on what is between you.",
		"Every Monday the owner compares results with what they expected. Beating better teams earns trust, losing to weaker ones costs it, and too little of it costs the job.",
		"A club of your own has no owner to please, but it can run out of money."]},
	{"id": "boardroom", "title": "The owner and the money", "for": MANAGER, "pages": [&"boardroom"], "text": [
		"Once a month you can ask the owner for one thing: transfer money, room for wages, better facilities, or a goal the team can reach. What they say depends on the money, on who they are and on how far they trust you.",
		"You can move money between transfers and wages whenever you like.",
		"In a club of your own you decide all of it, and nobody stops you from spending too much."]},
	{"id": "staff", "title": "Staff and facilities", "for": MANAGER, "pages": [&"staff"], "text": [
		"Coaches make training better, analysts prepare the team for opponents, scouts tell you more about players at other clubs.",
		"What you see of a player is a judgement. Better judges are closer to the truth.",
		"Tell your scouts whom to look for on Transfers & Contracts: a role, a region, an age. On Mondays they name the best they have found."]},
	{"id": "competitions", "title": "Leagues, cups and the ranking", "for": "", "pages": [&"competitions", &"rankings", &"teams", &"team"], "text": [
		"Leagues run through a season, with promotion and relegation. Cups and majors are open, by invitation or by qualifying, and the Universal Ladder is for every club in the world.",
		"The world ranking goes by results, and by whom they were against. It decides many invitations.",
		"Seven maps are in play and one rests. At New Year and on 1 July the resting map comes back and the one teams banned most goes out."]},
	{"id": "nations", "title": "Playing for your country", "for": "", "pages": [&"nations"], "text": [
		"Every nation with five professionals has a team. The Nations Cup is played each year in the two fortnights without club matches: qualifying in late June, the finals before New Year.",
		"The coach takes the seven who are thought best, look good lately and are known. A professional with a club can be called up: answer on Home. Whoever says no is asked less readily for a year.",
		"National coaches are the best-known managers and coaches of their nation, next to their job at a club. A manager can be asked too, in April.",
		"Matches for your country do not count for a club. They make players better known, and people who win together get closer."]},
	{"id": "world", "title": "The world around you", "for": "", "pages": [&"news", &"feed", &"review", &"hall", &"amateurs", &"achievements", &"following"], "text": [
		"Everybody else has a career too. They train, change clubs, fall out, get better, get old and retire, and newcomers from the amateur scene take their places.",
		"On 31 December the prizes of the year are given. Hall of Fame keeps them, with the records of all time and the team of the week.",
		"Retired players with one of the best careers there have been are taken into the Hall of Fame on the same evening. That can be you.",
		"The Feed is what fans, players and the press say. A professional can say something once a day: how it goes down depends on what they have just done, and teammates read it too.",
		"Year in Review looks back on any year: yours next to the one before, and who won what. Set yourself up to three goals for the year there.",
		"Press Follow on the page of a player or a club to keep an eye on them. Following lists them with your notes and what is written about them.",
		"Search at the top of the window (Ctrl+F) finds any player, club, competition, member of staff, nation or page by name."]},
	{"id": "coop", "title": "Playing with friends", "for": "", "pages": [&"coop"], "text": [
		"Open your career on Friends and give the code to people you want in. They join as professionals with matches of their own, or as managers.",
		"The career is saved on the computer of whoever opened it. Time passes when everybody is ready."]},
]


## The topics for one kind of career, in reading order.
static func topics(manager: bool) -> Array[Dictionary]:
	return TOPICS.filter(func(topic: Dictionary) -> bool: return str(topic["for"]) in ["", MANAGER if manager else PLAYER])


## The topic that belongs to a page of the hub, or "".
static func for_page(page_id: StringName, manager: bool) -> String:
	for topic: Dictionary in topics(manager):
		if (topic["pages"] as Array).has(page_id):
			return str(topic["id"])
	return ""


## Topics with [param text] in their title or paragraphs.
static func search(manager: bool, text: String) -> Array[Dictionary]:
	var wanted := text.strip_edges().to_lower()
	return topics(manager).filter(func(topic: Dictionary) -> bool:
		return wanted.is_empty() or str(topic["title"]).to_lower().contains(wanted) or " ".join(topic["text"] as Array).to_lower().contains(wanted))
