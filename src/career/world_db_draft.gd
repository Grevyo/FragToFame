class_name WorldDbDraft
extends RefCounted
## A world database being edited: a private copy under `user://database_drafts/`, never the shipped file,
## a library file or a career. Every change is one transaction that leaves the draft consistent; what is
## still missing before a career can start from it is said by [method problems]. [method publish]
## puts it into the library ([WorldDatabases]). Methods return "" or why not.

const DRAFT_DIR: String = "user://database_drafts"
const ABILITY_LIMITS: Vector2i = Vector2i(1, 100)
const REPUTATION_LIMITS: Vector2i = Vector2i(0, 100)
const NEW_SPAN: Vector2i = Vector2i(45, 60)
const NEW_POTENTIAL: Vector2i = Vector2i(60, 80)
const NEW_CONTRACT_YEARS: int = 2
## A career starts on day 0; a club added here has been around for a while.
const NEW_FOUNDED_DAY: int = -3 * GameDate.DAYS_PER_YEAR
const ROUND_DAYS: Vector2i = Vector2i(2, 28)
const MAX_PLACES: int = 32
const HALF_ROUNDS: Vector2i = Vector2i(3, 15)
const OVERTIME_ROUNDS: Vector2i = Vector2i(1, 6)
const NO_PLAYER: String = "This player is not in the database."
const NO_ORGANISATION: String = "This organisation is not in the database."
const NO_COMPETITION: String = "This competition is not in the database."

var world := WorldDatabase.new()
var path: String = ""


# --- Drafts ----------------------------------------------------------------------------------

## Drafts on this computer: [{path, name, error, + WorldDatabase.summary()}].
static func list(folder: String = DRAFT_DIR) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return found
	for file: String in dir.get_files():
		if file.get_extension() != WorldDbSchema.FILE_EXTENSION:
			continue
		var draft := WorldDbDraft.new()
		var entry := {"path": folder.path_join(file), "name": file, "error": draft.open(folder.path_join(file))}
		if str(entry["error"]).is_empty():
			entry.merge(draft.world.summary(), true)
		draft.close()
		found.append(entry)
	return found


## Starts a draft: a copy of [param source] with an ID of its own, or an empty world when it is null.
## The errors go to [param errors]; null when it could not be made.
static func start(source: WorldDatabase, name: String, author: String, errors: Array[String], folder: String = DRAFT_DIR) -> WorldDbDraft:
	var id := Ids.generate("wdb")
	var draft := WorldDbDraft.new()
	draft.path = "%s/%s.%s" % [folder, id, WorldDbSchema.FILE_EXTENSION]
	var error := ""
	if source == null:
		error = draft.world.create(draft.path, id, name, author, "")
	else:
		error = source.export_to(draft.path)
		if error.is_empty():
			error = draft.open(draft.path)
		if error.is_empty() and not (draft.world.set_meta_value("database_id", id) and draft.world.set_meta_value("status", "draft")
				and draft.world.set_meta_value("version", 0) and draft.world.set_meta_value("released", "")):
			error = draft.world.db.last_error
	if error.is_empty():
		error = draft.describe(name, author, "" if source == null else source.meta_value("description"))
	if not error.is_empty():
		draft.close()
		if FileAccess.file_exists(draft.path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(draft.path))
		errors.append(error)
		return null
	return draft


func open(draft_path: String) -> String:
	path = draft_path
	return world.open_to_edit(draft_path)


func close() -> void:
	world.close()


func describe(name: String, author: String, description: String) -> String:
	if name.strip_edges().is_empty():
		return "The database needs a name."
	return _saved(world.transaction(func() -> bool:
		return world.set_meta_value("name", name.strip_edges()) and world.set_meta_value("author", author.strip_edges()) \
			and world.set_meta_value("description", description.strip_edges())))


## The maps the world is played on ([CareerMaps]); the official ones when it names none.
func map_pool() -> Array[String]:
	var pool: Array[String] = []
	pool.assign(CareerMaps.parse(world.meta_value(CareerMaps.META_KEY)).keys())
	return pool if not pool.is_empty() else CareerMaps.OFFICIAL.duplicate()


## Adds or takes out one map.
func set_map(map_id: String, played: bool) -> String:
	var pool := map_pool()
	if played and not pool.has(map_id):
		if not CareerMaps.can_play(map_id):
			return "That map cannot be played here."
		pool.append(map_id)
	elif not played:
		pool.erase(map_id)
	if pool.size() < CareerMaps.LEAST or pool.size() > CareerMaps.MOST:
		return "A world needs %d to %d maps." % [CareerMaps.LEAST, CareerMaps.MOST]
	# Names of maps that are not here come from what is stored.
	var known := CareerMaps.parse(world.meta_value(CareerMaps.META_KEY))
	var list: Array[Dictionary] = []
	for id: String in pool:
		list.append({"id": id, "name": CareerMaps.name_of(id) if CareerMaps.can_play(id) else known.get(id, id)})
	return _saved(world.transaction(func() -> bool: return world.set_meta_value(CareerMaps.META_KEY, JSON.stringify(list))))


## What keeps a career from starting in this world.
func problems() -> Array[String]:
	var found := world.validate()
	if world.competition_count() == 0:
		found.append("there is no competition to play in")
	return found


## Puts the draft into the library, over an earlier version of itself. The draft stays.
func publish(library: WorldDatabases) -> String:
	var found := problems()
	if not found.is_empty():
		return found[0]
	return export_to("%s/%s.%s" % [library.user_dir, world.database_id(), WorldDbSchema.FILE_EXTENSION])


## Writes a copy to share. Changed content gets a new version number, so people can tell copies apart.
func export_to(target: String) -> String:
	var content := world.fingerprint()
	if world.meta_value("released") != content:
		var error := _saved(world.transaction(func() -> bool:
			return world.set_meta_value("version", world.version() + 1) and world.set_meta_value("released", content)))
		if not error.is_empty():
			return error
	return world.export_to(target)


# --- Organisations ---------------------------------------------------------------------------

func organisation(id: String) -> Dictionary:
	return world.db.row("SELECT * FROM organisation WHERE id = ?;", [id])


## [param values]: name, short_name, region_id, tier, colour, reputation (Vector2i). Returns {id, error}.
func add_organisation(values: Dictionary) -> Dictionary:
	var error := _organisation_problem("", values)
	if not error.is_empty():
		return {"id": "", "error": error}
	var org := CareerRecords.OrganisationRecord.new()
	org.id = Ids.generate("org")
	org.name = str(values["name"]).strip_edges()
	org.short_name = str(values["short_name"]).strip_edges()
	org.region_id = str(values["region_id"])
	org.tier = int(values["tier"])
	org.colour = str(values["colour"])
	org.founded_day = NEW_FOUNDED_DAY
	error = _saved(world.insert_organisation(org, values["reputation"] as Vector2i))
	return {"id": org.id if error.is_empty() else "", "error": error}


func change_organisation(id: String, values: Dictionary) -> String:
	if organisation(id).is_empty():
		return NO_ORGANISATION
	var error := _organisation_problem(id, values)
	if not error.is_empty():
		return error
	var reputation := values["reputation"] as Vector2i
	return _saved(world.db.execute("""UPDATE organisation SET name = ?, short_name = ?, region_id = ?, tier = ?, colour = ?,
		reputation_min = ?, reputation_max = ? WHERE id = ?;""", [str(values["name"]).strip_edges(), str(values["short_name"]).strip_edges(),
			str(values["region_id"]), int(values["tier"]), str(values["colour"]), reputation.x, reputation.y, id]))


## Its players and staff become free agents; people's memory of playing there goes with it.
func remove_organisation(id: String) -> String:
	if organisation(id).is_empty():
		return NO_ORGANISATION
	return _saved(world.transaction(func() -> bool:
		return world.db.execute("DELETE FROM staff_contract WHERE organisation_id = ?;", [id]) \
			and world.db.execute("DELETE FROM past_club WHERE organisation_id = ?;", [id]) \
			and world.db.execute("DELETE FROM organisation WHERE id = ?;", [id])))


func _organisation_problem(id: String, values: Dictionary) -> String:
	var name := str(values.get("name", "")).strip_edges()
	var short := str(values.get("short_name", "")).strip_edges()
	if name.is_empty() or short.is_empty():
		return "An organisation needs a name and a short name."
	if world.db.scalar("SELECT id FROM organisation WHERE name = ? COLLATE NOCASE AND id <> ?;", [name, id]) != null:
		return "Another organisation has this name."
	if not CareerCatalog.REGIONS.has(str(values.get("region_id", ""))):
		return "Choose a region."
	if int(values.get("tier", 0)) < 1 or int(values.get("tier", 0)) > 4:
		return "Choose a tier from 1 to 4."
	if not Color.html_is_valid(str(values.get("colour", ""))):
		return "Choose a colour."
	return _span_problem(values.get("reputation"), REPUTATION_LIMITS, "The reputation")


# --- Players ---------------------------------------------------------------------------------

func player(id: String) -> Dictionary:
	return world.db.row("SELECT * FROM player WHERE id = ?;", [id])


## [param values]: first_name, last_name, nickname, nation_id, birth_day, preferred_role, reputation
## (Vector2i). Every ability starts with the same middling range. Returns {id, error}.
func add_player(values: Dictionary) -> Dictionary:
	var error := _player_problem(values)
	if not error.is_empty():
		return {"id": "", "error": error}
	var record := CareerRecords.PlayerRecord.new()
	record.id = Ids.generate("ply")
	record.first_name = str(values["first_name"]).strip_edges()
	record.last_name = str(values["last_name"]).strip_edges()
	record.nickname = str(values["nickname"]).strip_edges()
	record.nation_id = str(values["nation_id"])
	record.birth_day = int(values["birth_day"])
	record.preferred_role = StringName(str(values["preferred_role"]))
	var spans: Dictionary[StringName, Vector2i] = {CareerCatalog.POTENTIAL: NEW_POTENTIAL}
	for ability: StringName in CareerCatalog.ABILITIES:
		spans[ability] = NEW_SPAN
	error = _saved(world.insert_player(record, spans, values["reputation"] as Vector2i))
	return {"id": record.id if error.is_empty() else "", "error": error}


func change_player(id: String, values: Dictionary) -> String:
	if player(id).is_empty():
		return NO_PLAYER
	var error := _player_problem(values)
	if not error.is_empty():
		return error
	var reputation := values["reputation"] as Vector2i
	return _saved(world.db.execute("""UPDATE player SET first_name = ?, last_name = ?, nickname = ?, nation_id = ?, birth_day = ?,
		preferred_role = ?, reputation_min = ?, reputation_max = ? WHERE id = ?;""", [str(values["first_name"]).strip_edges(),
			str(values["last_name"]).strip_edges(), str(values["nickname"]).strip_edges(), str(values["nation_id"]), int(values["birth_day"]),
			str(values["preferred_role"]), reputation.x, reputation.y, id]))


## Staff who once were this player stay, as people of their own.
func remove_player(id: String) -> String:
	if player(id).is_empty():
		return NO_PLAYER
	return _saved(world.transaction(func() -> bool:
		return world.db.execute("UPDATE staff SET player_id = NULL WHERE player_id = ?;", [id]) \
			and world.db.execute("DELETE FROM past_club WHERE person_id = ?;", [id]) and world.db.execute("DELETE FROM player WHERE id = ?;", [id])))


## The range every new career rolls [param ability] (or [constant CareerCatalog.POTENTIAL]) from.
func set_range(id: String, ability: StringName, span: Vector2i) -> String:
	return set_ranges(id, {ability: span})


## Several ranges together: all of them, or none when one is refused.
func set_ranges(id: String, changed: Dictionary[StringName, Vector2i]) -> String:
	if player(id).is_empty():
		return NO_PLAYER
	var spans := world.ranges(id)
	for ability: StringName in changed:
		if ability != CareerCatalog.POTENTIAL and not CareerCatalog.ABILITIES.has(ability):
			return "There is no such ability."
		var name := "Potential" if ability == CareerCatalog.POTENTIAL else CareerCatalog.ability_name(ability)
		var error := _span_problem(changed[ability], ABILITY_LIMITS, name)
		if not error.is_empty():
			return error
		spans[ability] = changed[ability]
	var least := 0
	for ability: StringName in CareerCatalog.ABILITIES:
		least += (spans.get(ability, Vector2i.ZERO) as Vector2i).x
	if least > (spans.get(CareerCatalog.POTENTIAL, Vector2i(100, 100)) as Vector2i).y * CareerCatalog.ABILITIES.size():
		return "Even at their lowest, the abilities would be beyond the player's potential."
	return _saved(world.transaction(func() -> bool:
		for ability: StringName in changed:
			if not world.db.execute("INSERT OR REPLACE INTO player_range (player_id, ability, min_value, max_value) VALUES (?, ?, ?, ?);",
					[id, String(ability), changed[ability].x, changed[ability].y]):
				return false
		return true))


## [param strength] 0 takes the trait away.
func set_trait(id: String, trait_id: StringName, strength: int) -> String:
	if player(id).is_empty():
		return NO_PLAYER
	if strength <= 0:
		return _saved(world.db.execute("DELETE FROM player_trait WHERE player_id = ? AND trait_id = ?;", [id, String(trait_id)]))
	for existing: StringName in world.traits(id):
		if existing != trait_id and TraitLibrary.conflicts(existing, trait_id):
			return "This does not go together with another trait of the player."
	return _saved(world.add_trait(id, trait_id, strength))


func _player_problem(values: Dictionary) -> String:
	for part: String in ["first_name", "last_name", "nickname"]:
		if str(values.get(part, "")).strip_edges().is_empty():
			return "A player needs a first name, a last name and a nickname."
	if not CareerCatalog.NATIONS.has(str(values.get("nation_id", ""))):
		return "Choose a nation."
	if not CareerCatalog.ROLES.has(StringName(str(values.get("preferred_role", "")))):
		return "Choose a role."
	if not values.get("birth_day") is int:
		return "Choose a date of birth."
	return _span_problem(values.get("reputation"), REPUTATION_LIMITS, "The reputation")


# --- Rosters ---------------------------------------------------------------------------------

## The starting team: roster rows with nickname and preferred_role, starters first.
func roster(org_id: String) -> Array[Dictionary]:
	return world.db.rows("""SELECT r.*, p.nickname, p.preferred_role FROM roster r JOIN player p ON p.id = r.player_id
		WHERE r.organisation_id = ? ORDER BY r.is_substitute, p.nickname, p.id;""", [org_id])


## Players without a team, by nickname.
func free_players() -> Array[Dictionary]:
	return world.db.rows("""SELECT p.* FROM player p LEFT JOIN roster r ON r.player_id = p.id WHERE r.player_id IS NULL
		ORDER BY p.nickname COLLATE NOCASE, p.id;""")


## Puts a player under contract, taking them from wherever they were.
func sign_player(player_id: String, org_id: String, role: StringName, substitute: bool, salary: int, start_day: int = 0,
		end_day: int = NEW_CONTRACT_YEARS * GameDate.DAYS_PER_YEAR) -> String:
	if player(player_id).is_empty():
		return NO_PLAYER
	if organisation(org_id).is_empty():
		return NO_ORGANISATION
	if not CareerCatalog.ROLES.has(role):
		return "Choose a role."
	if salary < 0 or end_day <= start_day:
		return "A contract needs a salary and has to end after it starts."
	var others := roster(org_id).filter(func(row: Dictionary) -> bool: return str(row["player_id"]) != player_id)
	if others.size() >= WorldMarket.MAX_SQUAD:
		return "The squad is full (%d)." % WorldMarket.MAX_SQUAD
	if not substitute and others.filter(func(row: Dictionary) -> bool: return int(row["is_substitute"]) == 0).size() >= WorldDatabase.MIN_STARTERS:
		return "The five is complete. Make them a substitute, or someone else first."
	var contract := CareerRecords.ContractRecord.new()
	contract.player_id = player_id
	contract.organisation_id = org_id
	contract.role = role
	contract.is_substitute = substitute
	contract.monthly_salary = salary
	contract.start_day = start_day
	contract.end_day = end_day
	return _saved(world.transaction(func() -> bool:
		return world.db.execute("DELETE FROM roster WHERE player_id = ?;", [player_id]) and world.add_to_roster(contract)))


func release_player(player_id: String) -> String:
	return _saved(world.db.execute("DELETE FROM roster WHERE player_id = ?;", [player_id]))


# --- Competitions ----------------------------------------------------------------------------

func competition(id: String) -> Dictionary:
	return world.db.row("""SELECT c.*, COALESCE(v.venue_id, '') AS venue_id FROM competition c
		LEFT JOIN competition_venue v ON v.competition_id = c.id WHERE c.id = ?;""", [id])


## [param values]: name, short_name, kind, format, region_id ("" for the whole world), tier, team_count,
## start_month, start_day, round_days, at_venue, venue_id, prize_pool and, when not the usual, opening_length, series_length,
## final_length, half_rounds and overtime_rounds. Returns {id, error}.
func add_competition(values: Dictionary) -> Dictionary:
	var error := _competition_problem("", values)
	if not error.is_empty():
		return {"id": "", "error": error}
	var record := CareerRecords.CompetitionRecord.from_row(values.merged({"id": Ids.generate("cmp")}, true))
	record.name = record.name.strip_edges()
	record.short_name = record.short_name.strip_edges()
	error = _saved(world.transaction(func() -> bool:
		return world.insert_competition(record) and _set_host(record.id, values)))
	return {"id": record.id if error.is_empty() else "", "error": error}


func change_competition(id: String, values: Dictionary) -> String:
	if competition(id).is_empty():
		return NO_COMPETITION
	var error := _competition_problem(id, values)
	if not error.is_empty():
		return error
	var region := str(values["region_id"])
	var record := CareerRecords.CompetitionRecord.from_row(values.merged({"id": id}, true))
	return _saved(world.transaction(func() -> bool:
		return world.db.execute("""UPDATE competition SET name = ?, short_name = ?, kind = ?, format = ?, region_id = ?, tier = ?,
			team_count = ?, start_month = ?, start_day = ?, round_days = ?, at_venue = ?, prize_pool = ?, opening_length = ?, series_length = ?,
			final_length = ?, half_rounds = ?, overtime_rounds = ? WHERE id = ?;""",
			[str(values["name"]).strip_edges(), str(values["short_name"]).strip_edges(), str(values["kind"]), str(values["format"]),
				null if region.is_empty() else region, int(values["tier"]), int(values["team_count"]), int(values["start_month"]),
				int(values["start_day"]), int(values["round_days"]), 1 if bool(values["at_venue"]) else 0, int(values["prize_pool"]),
				record.opening_length, record.series_length, record.final_length, record.half_rounds, record.overtime_rounds, id]) \
			and _set_host(id, values)))


func remove_competition(id: String) -> String:
	if competition(id).is_empty():
		return NO_COMPETITION
	return _saved(world.db.execute("DELETE FROM competition WHERE id = ?;", [id]))


## Places the best of one competition earn in another: [{to_id, name, places}].
func places_from(id: String) -> Array[Dictionary]:
	return CompetitionStore.new(world.db).places_from(id)


## [param places] 0 takes them away.
func set_places(from_id: String, to_id: String, places: int) -> String:
	var from := competition(from_id)
	var to := competition(to_id)
	if from.is_empty() or to.is_empty():
		return NO_COMPETITION
	if from_id == to_id:
		return "A competition cannot lead into itself."
	if places > 0:
		if str(to["kind"]) != "cup":
			return "Only cups take teams from other competitions."
		var given := int(world.db.scalar("SELECT COALESCE(SUM(places), 0) FROM competition_place WHERE to_id = ? AND from_id <> ?;", [to_id, from_id]))
		if places > mini(int(from["team_count"]), MAX_PLACES) or given + places > int(to["team_count"]):
			return "There are not that many places."
	return _saved(world.transaction(func() -> bool:
		return world.db.execute("DELETE FROM competition_place WHERE from_id = ? AND to_id = ?;", [from_id, to_id]) \
			and (places <= 0 or world.insert_place(from_id, to_id, places))))


## Days from the first round to the last.
static func season_days(kind: String, format: String, teams: int, round_days: int) -> int:
	return (CompetitionStages.total_rounds(kind, format, teams) - 1) * round_days


func _set_host(id: String, values: Dictionary) -> bool:
	var venue := str(values.get("venue_id", ""))
	return world.db.execute("DELETE FROM competition_venue WHERE competition_id = ?;", [id]) \
		and (venue.is_empty() or not bool(values["at_venue"])
			or world.db.execute("INSERT INTO competition_venue (competition_id, venue_id) VALUES (?, ?);", [id, venue]))


func _competition_problem(id: String, values: Dictionary) -> String:
	var name := str(values.get("name", "")).strip_edges()
	if name.is_empty() or str(values.get("short_name", "")).strip_edges().is_empty():
		return "A competition needs a name and a short name."
	if world.db.scalar("SELECT id FROM competition WHERE name = ? COLLATE NOCASE AND id <> ?;", [name, id]) != null:
		return "Another competition has this name."
	var kind := str(values.get("kind", ""))
	var format := str(values.get("format", ""))
	if not ["league", "cup"].has(kind) or not (CompetitionStages.LEAGUE_FORMATS if kind == "league" else CompetitionStages.CUP_FORMATS).has(format):
		return "Choose how the league or cup is played."
	var region := str(values.get("region_id", ""))
	if not region.is_empty() and not CareerCatalog.REGIONS.has(region) and not CareerCatalog.AREAS.has(region):
		return "Choose a region, or the whole world."
	if int(values.get("tier", 0)) < 1 or int(values.get("tier", 0)) > 4:
		return "Choose a tier from 1 to 4."
	var teams := int(values.get("team_count", 0))
	var least := CareerCompetitions.MIN_LEAGUE_TEAMS if kind == "league" else CareerCompetitions.MIN_CUP_TEAMS
	if [CompetitionStages.GROUPS, CompetitionStages.DOUBLE_GROUPS, CompetitionStages.SWISS].has(format):
		least = CompetitionStages.GROUP_SIZE * 2
	if teams < least or teams > 64:
		return "This needs %d to 64 teams." % least
	if CompetitionStages.takes(format, teams) != teams:
		return "Swiss stages take a number of teams that divides by four." if format == CompetitionStages.SWISS else "Groups of a double elimination take 8, 16, 32 or 64 teams."
	for length: String in ["opening_length", "series_length", "final_length"]:
		if not [1, 3, 5].has(int(values.get(length, 3))):
			return "A series is a best of 1, 3 or 5."
	if not _within(int(values.get("half_rounds", MatchEngine.HALF_ROUNDS)), HALF_ROUNDS) \
			or not _within(int(values.get("overtime_rounds", MatchEngine.OVERTIME_ROUNDS)), OVERTIME_ROUNDS):
		return "A half has %d to %d rounds, and one of overtime %d to %d." % [HALF_ROUNDS.x, HALF_ROUNDS.y, OVERTIME_ROUNDS.x, OVERTIME_ROUNDS.y]
	if int(values.get("start_month", 0)) < 1 or int(values.get("start_month", 0)) > 12 or int(values.get("start_day", 0)) < 1 or int(values.get("start_day", 0)) > 28:
		return "Choose a start date (up to the 28th)."
	var gap := int(values.get("round_days", 0))
	if gap < ROUND_DAYS.x or gap > ROUND_DAYS.y:
		return "Leave %d to %d days between rounds." % [ROUND_DAYS.x, ROUND_DAYS.y]
	if season_days(kind, format, teams, gap) >= GameDate.DAYS_PER_YEAR:
		return "It would take more than a year. Use fewer teams or shorter gaps."
	if int(values.get("prize_pool", 0)) < 0:
		return "The prize pool cannot be negative."
	if bool(values.get("at_venue", false)) and world.db.scalar("SELECT 1 FROM venue LIMIT 1;") != null \
			and world.db.scalar("SELECT 1 FROM venue WHERE id = ?;", [str(values.get("venue_id", ""))]) == null:
		return "Choose the venue it is played at."
	return ""


static func _within(value: int, limits: Vector2i) -> bool:
	return value >= limits.x and value <= limits.y


static func _span_problem(span: Variant, limits: Vector2i, what: String) -> String:
	if not span is Vector2i or (span as Vector2i).x < limits.x or (span as Vector2i).y > limits.y or (span as Vector2i).x > (span as Vector2i).y:
		return "%s goes from %d to %d, lowest first." % [what, limits.x, limits.y]
	return ""


func _saved(ok: bool) -> String:
	return "" if ok else "The change could not be saved: %s" % world.db.last_error
