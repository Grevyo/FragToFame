class_name PlayerActions
extends RefCounted
## Everything a human professional can decide or hand in from the career hub, by name: the player's half of
## [HumanActions]. Works the same in one's own career and in a friend's.


## Carries out [param action] for [param player_id]. Returns "" or why not; "negotiate" and "ask_promise" return {ok, message}
## and "training" the line for the result screen.
static func run(repo: CareerRepository, player_id: String, action: StringName, args: Array) -> Variant:
	var first := HumanActions.text(args, 0)
	match action:
		&"closet":
			return CareerCloset.act(repo, player_id, args)
		&"accept_offer":
			return CareerOffers.accept(repo, player_id, first)
		&"negotiate":
			return CareerOffers.negotiate(repo, player_id, first)
		&"ask_promise":
			return CareerOffers.ask_promise(repo, player_id, first)
		&"ask_buyout":
			return Buyouts.ask(repo, player_id, first)
		&"hire_agent":
			return OwnAgent.hire(repo, player_id, first)
		&"dismiss_agent":
			return OwnAgent.dismiss(repo, player_id)
		&"agent_looks":
			return OwnAgent.set_looking(repo, player_id, HumanActions.yes(args, 0))
		&"decline_offer":
			return CareerOffers.decline(repo, player_id, first)
		&"hire_service":
			return CareerSpending.hire(repo, player_id, first)
		&"cancel_service":
			return CareerSpending.cancel(repo, player_id, first)
		&"bootcamp":
			return CareerSpending.buy_bootcamp(repo, player_id)
		&"schedule":
			return CareerFixtures.schedule(repo, player_id, first, _names(args, 1), _names(args, 2))
		&"befriend":
			return MatchLobby.befriend(repo, player_id, first)
		&"unfriend":
			return MatchLobby.unfriend(repo, player_id, first)
		&"scout":
			return CareerDevelopment.scout(repo, player_id, first)
		&"ask_manager":
			return OwnManager.ask(repo, player_id, first, HumanActions.text(args, 1), args.size() > 2 and args[2] is bool and bool(args[2]))
		&"evening":
			return OwnEvenings.spend(repo, player_id, first, HumanActions.text(args, 1))
		&"answer_teammate":
			return DressingRoom.answer(repo, player_id, HumanActions.whole(args, 0), HumanActions.text(args, 1))
		&"goal":
			return YearGoals.choose(repo, player_id, false, first)
		&"drop_goal":
			return YearGoals.drop(repo, player_id, first)
		&"post":
			return OwnVoice.post(repo, player_id, first)
		&"answer_country":
			return NationsCup.answer_call(repo, player_id, HumanActions.yes(args, 0))
		&"sign_sponsor":
			return OwnFame.sign_deal(repo, player_id, first)
		&"refuse_sponsor":
			return OwnFame.refuse_deal(repo, player_id, first)
		&"interview":
			return PressRoom.answer(repo, player_id, HumanActions.whole(args, 0), HumanActions.text(args, 1))
		&"training":
			return CareerTraining.record(repo, player_id, _training(args))
		&"result":
			# Handed in from a friend's game: the day goes on for everybody together.
			return CareerFixtures.record_result(repo, player_id, _result(args), false, false)
	return HumanActions.refused(action, HumanActions.NOT_YOURS)


## The list of ids at [param index]; it may come from another computer.
static func _names(args: Array, index: int) -> Array[String]:
	var found: Array[String] = []
	if index < args.size() and args[index] is Array:
		for id: Variant in args[index] as Array:
			found.append(str(id))
	return found


static func _training(args: Array) -> TrainingResult:
	if args.is_empty() or not args[0] is Dictionary:
		return null
	var given := TrainingResult.from_dict(args[0] as Dictionary)
	if given == null or not (TrainingDrills.is_drill(given.drill_id) or given.drill_id == TrainingDrills.SCRIM):
		return null
	# The score follows from what was measured.
	return TrainingResult.make(given.drill_id, given.metrics, given.completed)


## A match result and the events it is counted from.
static func _result(args: Array) -> MatchResult:
	if args.size() < 2 or not args[0] is Dictionary or not args[1] is Array:
		return null
	var result := MatchResult.from_dict(args[0] as Dictionary)
	if result == null:
		return null
	for event: Variant in args[1] as Array:
		if not event is Dictionary:
			return null
		result.events.append(event as Dictionary)
	return result
