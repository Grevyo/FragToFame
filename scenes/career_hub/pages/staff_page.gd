class_name CareerStaffPage
extends CareerPage
## Everyone who works around the players: managers, coaches, analysts, scouts and performance
## coaches, filtered by job. With {staff_id} it is one person's page: who they are, what they are
## known for and everywhere they have worked. Only what the world believes is shown.

const LIST_LIMIT: int = 80

## The member shown, or {} on the list.
var member: Dictionary = {}
## How many people the list shows.
var listed: int = 0


func get_page_title() -> String:
	return "Staff" if member.is_empty() else "%s %s" % [member["first_name"], member["last_name"]]


func build_page() -> void:
	if add_no_career_notice():
		return
	var repo := career().repo
	member = repo.world.staff_member(str(args.get("staff_id", "")))
	if member.is_empty():
		_list(repo)
	else:
		_member(repo)


func _list(repo: CareerRepository) -> void:
	var tabs: Array[Array] = [["all", "Everyone"], ["free", "Between jobs"]]
	for job: StringName in StaffCatalog.JOBS:
		tabs.append([String(job), "%s%s" % [StaffCatalog.job_name(job), "es" if StaffCatalog.job_name(job).ends_with("ch") else "s"]])
	var tab := str(args.get("tab", "all"))
	add_tabs(tabs, tab)
	var opinions := repo.world.staff_abilities(true)
	var rows: Array[Array] = []
	for person: Dictionary in repo.world.active_staff():
		var free: bool = person["contract_id"] == null
		if (tab == "free" and not free) or (tab not in ["all", "free"] and str(person["job"]) != tab):
			continue
		rows.append([cell_staff(person), StaffCatalog.job_name(StringName(str(person["job"]))),
			"Between jobs" if free else cell_team(str(person["organisation_id"]), str(person["org_name"])),
			StaffCatalog.known_for(opinions[str(person["id"])]), str(GameDate.age(int(person["birth_day"]), repo.current_day())),
			CareerCatalog.nation_name(str(person["nation_id"])), str(int(person["reputation"]))])
		if rows.size() >= LIST_LIMIT:
			break
	listed = rows.size()
	var card := UIFactory.card(self, "Staff (by reputation)")
	link_table(card, PackedStringArray(["Name", "Job", "Team", "Known for", "Age", "Nation", "Reputation"]), rows)


func _member(repo: CareerRepository) -> void:
	var id := str(member["id"])
	var opinions := repo.world.believed_abilities(id)
	var header := add_row(12)
	var job := StaffCatalog.job_name(StringName(str(member["job"])))
	if member["contract_id"] != null:
		header.add_child(team_link(str(member["organisation_id"]), str(member["org_name"])))
		header.add_child(UIFactory.label("· %s · contract until %s" % [job, GameDate.format(int(member["end_day"]))], &"MutedLabel"))
	else:
		header.add_child(UIFactory.label("Retired" if str(member["status"]) == "retired" else "%s, between jobs" % job, &"MutedLabel"))
	header.add_child(UIFactory.expand_spacer())
	header.add_child(UIFactory.label("Reputation %d" % int(member["reputation"]), &"AccentLabel"))

	_employ(repo, id)
	var row := add_row()
	var card := UIFactory.card(row, "The person")
	card.add_child(UIFactory.label(" · ".join(StaffCatalog.descriptors(member)), &"AccentLabel", true))
	UIFactory.key_value_grid(card, [PackedStringArray(["Age", str(GameDate.age(int(member["birth_day"]), repo.current_day()))]),
		PackedStringArray(["Nation", CareerCatalog.nation_name(str(member["nation_id"]))]),
		PackedStringArray(["Known for", StaffCatalog.known_for(opinions)])] as Array[PackedStringArray])
	if str(member["job"]) in ["manager", "coach"]:
		card.add_child(UIFactory.label("Idea of the game: %s" % TeamStyle.describe(TeamStyle.idea(ManagerDecisions.leader_from(member, {}))).to_lower(), &"MutedLabel", true))
	if member["player_id"] != null:
		var player := repo.get_player(str(member["player_id"]))
		card.add_child(player_link(player.id, "Playing career as \"%s\"" % player.nickname))
	var skills := UIFactory.card(row, "How they are rated")
	skills.add_child(UIFactory.label("What the world believes, which is not always right.", &"MutedLabel", true))
	var skill_rows: Array[PackedStringArray] = []
	for ability: StringName in StaffCatalog.ABILITIES:
		skill_rows.append(PackedStringArray([StaffCatalog.ability_name(ability), str(opinions.get(ability, 0))]))
	UIFactory.table(skills, PackedStringArray(["Strength", "Rating"]), skill_rows)

	var history := UIFactory.card(self, "Career")
	var rows: Array[Array] = []
	for contract: Dictionary in repo.world.staff_contracts(id):
		rows.append([GameDate.format(int(contract["start_day"])), "Now" if str(contract["status"]) == "active" else GameDate.format(int(contract["end_day"])),
			cell_team(str(contract["organisation_id"]), str(contract["org_name"])), StaffCatalog.job_name(StringName(str(contract["job"])))])
	rows.append_array(past_rows(repo, id))
	if rows.is_empty():
		history.add_child(UIFactory.label("Has not worked for an organisation yet.", &"MutedLabel", true))
	else:
		link_table(history, PackedStringArray(["From", "Until", "Organisation", "Job"]), rows)


## Hiring and dismissing, for a human manager who decides about staff.
func _employ(repo: CareerRepository, id: String) -> void:
	var club := career().club_id()
	if not career().is_manager() or club.is_empty() or id == career().human_manager_id or not repo.manager.runs(club, HumanManager.STAFF):
		return
	var free: bool = member["contract_id"] == null
	if (free and str(member["status"]) != "active") or (not free and str(member["organisation_id"]) != club) or str(member["current_job"]) == String(StaffCatalog.MANAGER):
		return
	var card := UIFactory.card(self, "Work for you" if free else "Works for you")
	var status := UIFactory.label("", &"WarningLabel", true)
	var act := func(problem: String) -> void:
		if problem.is_empty():
			refresh()
		else:
			status.text = problem
	if free:
		var row := UIFactory.hbox(8)
		card.add_child(row)
		for job: StringName in StaffCatalog.JOBS:
			if job == StaffCatalog.MANAGER or repo.world.staff_at(club).any(func(other: Dictionary) -> bool: return str(other["current_job"]) == String(job)):
				continue
			var hire := UIFactory.button("%s · %s a month" % [StaffCatalog.job_name(job), CareerCatalog.format_money(HumanManager.staff_salary(repo, club, member, job))],
				&"AccentButton" if str(member["job"]) == String(job) else &"")
			hire.pressed.connect(func() -> void: act.call(HumanManager.hire(repo, club, id, job)))
			row.add_child(hire)
		if row.get_child_count() == 0:
			row.add_child(UIFactory.label("Every job at your club is taken.", &"MutedLabel"))
	else:
		var cost := JobSecurity.severance(int(member["monthly_salary"]), int(member["end_day"]) - repo.current_day())
		var sure := ConfirmationDialog.new()
		sure.dialog_text = "Let %s %s go? Paying them off costs %s." % [member["first_name"], member["last_name"], CareerCatalog.format_money(cost)]
		sure.confirmed.connect(func() -> void: act.call(HumanManager.dismiss(repo, club, id)))
		card.add_child(sure)
		card.add_child(UIFactory.label("Earns %s a month." % CareerCatalog.format_money(int(member["monthly_salary"])), &"MutedLabel"))
		var leave := UIFactory.button("Let them go")
		leave.pressed.connect(func() -> void: sure.popup_centered())
		card.add_child(leave)
	card.add_child(status)


## Clubs from before this career began, as [From, Until, Organisation, Job] rows.
static func past_rows(repo: CareerRepository, person_id: String) -> Array[Array]:
	var rows: Array[Array] = []
	for stay: Dictionary in repo.world.past_clubs(person_id):
		var job := StringName(str(stay["job"]))
		rows.append([GameDate.format_year(int(stay["start_day"])), GameDate.format_year(int(stay["end_day"])),
			cell_team(str(stay["organisation_id"]), str(stay["org_name"])),
			StaffCatalog.job_name(job) if StaffCatalog.JOBS.has(job) else CareerCatalog.role_name(job)])
	return rows


static func cell_staff(person: Dictionary) -> Dictionary:
	return cell_link("%s %s" % [person["first_name"], person["last_name"]], &"staff", {"staff_id": str(person["id"])})
