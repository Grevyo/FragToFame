class_name HumanActions
extends RefCounted
## Everything a human can decide in the career hub, by name (a professional's half is [PlayerActions]). The hub asks for these through
## [method CareerSession.act], so the same decision works in one's own career and in a friend's, where the
## career host carries it out ([CareerSyncHost]). The club is always the one [param staff_id] manages,
## and talks and offers have to be theirs: nobody decides for someone else.

const NO_CLUB: String = "You are not in charge of a club."
const NOT_YOURS: String = "This is not yours to decide."
## Actions answered with {ok, signed, message} instead of a text.
const TALKS: Array[StringName] = [&"answer_bid", &"ask_more", &"offer_terms", &"negotiate", &"ask_promise", &"ask_buyout"]


## What a professional and a manager do alike.
const FOLLOWING: Array[StringName] = [&"follow", &"unfollow", &"follow_note"]


static func _follow(repo: CareerRepository, human_id: String, action: StringName, args: Array) -> String:
	match action:
		&"follow":
			return Following.follow(repo, human_id, text(args, 0), text(args, 1))
		&"unfollow":
			return Following.unfollow(repo, human_id, text(args, 0))
	return Following.note(repo, human_id, text(args, 0), text(args, 1))


## Carries out [param action]. Returns "" or why not; for [constant TALKS] {ok, signed, message}.
static func run(repo: CareerRepository, staff_id: String, action: StringName, args: Array) -> Variant:
	if FOLLOWING.has(action) and (not repo.human_profile(staff_id).is_empty() or repo.manager.humans().has(staff_id)):
		return _follow(repo, staff_id, action, args)
	if not repo.human_profile(staff_id).is_empty():
		return PlayerActions.run(repo, staff_id, action, args)
	if not repo.manager.humans().has(staff_id):
		return refused(action, NOT_YOURS)
	match action:
		&"resign":
			return HumanManager.resign(repo, staff_id)
		&"apply":
			return HumanManager.apply(repo, staff_id, text(args, 0))
		&"start_club":
			return OwnClub.start(repo, staff_id, {"name": text(args, 0), "region_id": text(args, 1), "colour": text(args, 2)})
		&"withdraw":
			return "" if repo.manager.withdraw(staff_id, text(args, 0)) else "The application could not be withdrawn."
		&"answer_offer":
			if str(repo.manager.offer(text(args, 0)).get("staff_id", "")) != staff_id:
				return NOT_YOURS
			return HumanManager.answer(repo, text(args, 0), yes(args, 1))
		&"interview":
			return PressRoom.answer(repo, staff_id, whole(args, 0), text(args, 1))
		&"goal":
			return YearGoals.choose(repo, staff_id, true, text(args, 0))
		&"drop_goal":
			return YearGoals.drop(repo, staff_id, text(args, 0))
		&"answer_nation":
			return NationTeams.answer_job(repo, staff_id, yes(args, 0))
		&"leave_nation":
			return NationTeams.resign(repo, staff_id)
		&"nation_swap":
			return NationsCup.swap(repo, staff_id, text(args, 0), text(args, 1))
		&"nation_start":
			return NationsCup.start_instead(repo, staff_id, text(args, 0), text(args, 1))
		&"duty":
			if not HumanManager.DUTIES.has(text(args, 0)):
				return NOT_YOURS
			return "" if repo.manager.set_duty(staff_id, text(args, 0), yes(args, 1)) else "That could not be saved."
	var club := repo.manager.club_of(staff_id)
	if club.is_empty():
		return refused(action, NO_CLUB)
	return _for_club(repo, club, action, args)


static func refused(action: StringName, why: String) -> Variant:
	if TALKS.has(action):
		return {"ok": false, "signed": false, "message": why}
	return why


static func _for_club(repo: CareerRepository, club: String, action: StringName, args: Array) -> Variant:
	var first := text(args, 0)
	match action:
		&"swap":
			return HumanManager.swap(repo, club, first, text(args, 1))
		&"promote":
			return HumanManager.promote(repo, club, first)
		&"role":
			return HumanManager.set_role(repo, club, first, StringName(text(args, 1)))
		&"style":
			var wanted := style(args, 0)
			return HumanManager.set_style(repo, club, wanted) if not wanted.is_empty() else "Choose how the team plays."
		&"map_plan":
			return HumanManager.set_map_plan(repo, club, first, style(args, 1))
		&"orders":
			return HumanManager.set_orders(repo, club, first, text(args, 1), yes(args, 2))
		&"session":
			return HumanManager.set_session(repo, club, whole(args, 0), whole(args, 1), StringName(text(args, 2)), text(args, 3))
		&"plan":
			return DevelopmentPlans.plan(repo, club, first, text(args, 1), text(args, 2))
		&"hire":
			return HumanManager.hire(repo, club, first, StringName(text(args, 1)))
		&"dismiss":
			return HumanManager.dismiss(repo, club, first)
		&"bid":
			return ManagerDeals.bid(repo, club, first, whole(args, 1))
		&"open_renewal":
			return ManagerDeals.open_renewal(repo, club, first)
		&"lend":
			return ManagerDeals.lend(repo, club, first)
		&"talk":
			return PlayerTalks.answer(repo, repo.manager.manager_of(club), whole(args, 0), text(args, 1))
		&"release":
			return ManagerDeals.release(repo, club, first)
		&"promote_youth":
			return Academies.promote(repo, club, first)
		&"ask_owner":
			return Boardroom.ask(repo, club, first, text(args, 1))
		&"shift_budget":
			return Boardroom.shift(repo, club, whole(args, 0))
		&"own_budgets":
			return Boardroom.set_own(repo, club, whole(args, 0), whole(args, 1))
		&"build":
			return Boardroom.build_own(repo, club, first)
		&"scout_brief":
			return ScoutBrief.save(repo, club, first, text(args, 1), whole(args, 2), yes(args, 3))
		&"no_brief":
			return "" if repo.board.clear_brief(club) else "That could not be saved."
		&"watch":
			var ok := repo.deals.watch(club, first, repo.current_day()) if yes(args, 1) else repo.deals.unwatch(club, first)
			return "" if ok else "That could not be saved."
	var deal := repo.deals.deal(first)
	if not deal.is_empty() and str(deal["other_id"]) == club and FriendDeals.between_friends(repo, deal):
		match action:
			&"answer_bid":
				return FriendDeals.answer(repo, first, yes(args, 1))
			&"ask_more":
				return FriendDeals.ask(repo, first, whole(args, 1))
	if str(deal.get("organisation_id", "")) != club:
		return refused(action, NOT_YOURS)
	match action:
		&"meet_price":
			return ManagerDeals.meet_price(repo, first)
		&"raise_bid":
			return FriendDeals.raise_bid(repo, first, whole(args, 1))
		&"break_off":
			return ManagerDeals.break_off(repo, first)
		&"answer_bid":
			return ManagerDeals.answer_bid(repo, first, yes(args, 1))
		&"ask_more":
			return ManagerDeals.ask_more(repo, first, whole(args, 1))
		&"offer_terms":
			return ManagerDeals.offer_terms(repo, first, whole(args, 1), whole(args, 2), text(args, 3), whole(args, 4) if args.size() > 4 else 0)
	return refused(action, NOT_YOURS)


# --- What arrives may come from another game: nothing is taken for granted -------------------

static func text(args: Array, index: int) -> String:
	return str(args[index]) if index < args.size() and (args[index] is String or args[index] is StringName) else ""


static func whole(args: Array, index: int) -> int:
	return int(args[index]) if index < args.size() and (args[index] is int or args[index] is float) else 0


static func yes(args: Array, index: int) -> bool:
	return index < args.size() and args[index] is bool and bool(args[index])


## How to play: every part between 0 and 100; {} when none was given.
static func style(args: Array, index: int) -> Dictionary:
	var found: Dictionary = {}
	if index >= args.size() or not args[index] is Dictionary:
		return found
	var given := args[index] as Dictionary
	for part: StringName in TeamStyle.PARTS:
		var value: Variant = given.get(part, given.get(String(part)))
		if value is float or value is int:
			found[part] = clampf(float(value), 0.0, 100.0)
	return found if found.size() == TeamStyle.PARTS.size() else {}
