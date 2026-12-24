class_name HomeLife
extends RefCounted
## What the human's own room shows of their career: how well they live, their club, their cups and medals, the time of day and what
## waits on the computer. Facts only; [HomeRoom] builds the room from them and never sees the career.

## How somebody lives: without a club or at a small one, as an established professional, at the top.
enum Comfort { SMALL, OWN, LARGE }

const MOST_CUPS: int = 9


static func of(session: CareerSession) -> Dictionary:
	var repo := session.repo
	var me := session.human_id()
	var club := repo.get_organisation(session.club_id()) if not session.club_id().is_empty() else null
	var cups := repo.manager.titles(me) if session.is_manager() else repo.social.titles_of(me).x + repo.nations.cups_won(me)
	var medals := (repo.awards.of_staff(me) if session.is_manager() else repo.awards.of_player(me)).size()
	var facts := {"manager": session.is_manager(), "club": club.name if club != null else "", "short": club.short_name if club != null else "",
		"colour": Color.from_string(club.colour, Color.GRAY) if club != null else Color("57d9df"), "cups": mini(cups, MOST_CUPS), "every_cup": cups, "medals": medals,
		"day": GameDate.format_long(repo.current_day()), "date": GameDate.month_and_day(repo.current_day()), "minute": repo.clock(), "comfort": comfort(club.tier if club != null else 0, cups),
		"name": repo.meta_value("save_name", "Career"), "next": ""}
	var fixture := repo.pending_fixture(session.human_player_id) if not session.is_manager() else null
	if fixture != null:
		facts["next"] = "%s vs %s\n%s" % [fixture.setup.home_team_name, fixture.setup.away_team_name, GameDate.format_at(fixture.scheduled_day, fixture.kick_off)]
	return facts


## A place in a better club, or cups, make a better home. Pure. [param tier] 0 = no club.
static func comfort(tier: int, cups: int) -> Comfort:
	if tier == 1 or cups >= 5:
		return Comfort.LARGE
	return Comfort.OWN if tier in [2, 3] or cups > 0 else Comfort.SMALL


## The everyday look of the human: a player's own clothes, or for a manager somebody who stays the same all career.
static func look(session: CareerSession) -> CharacterAppearance:
	if not session.is_manager():
		return CareerCloset.appearance(CareerCloset.read(session.repo, session.human_player_id), CareerCloset.LIFE)
	var bodies := CareerCloset.bodies(CareerCloset.LIFE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(session.human_manager_id)
	return CharacterWardrobe.default_appearance(CharacterCatalog.shared(), bodies[rng.randi() % bodies.size()])
