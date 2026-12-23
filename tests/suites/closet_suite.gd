extends TestSuite
## Paid items, recovery and ownership are tested in a disposable career.
const PROFILE := {"first_name": "Jo", "last_name": "Lane", "nickname": "Orbit",
	"nation_id": "gb", "preferred_role": &"rifler", "difficulty": &"standard", "age": 19}


func suite_name() -> String:
	return "Everyday and FPS wardrobes"


func run() -> void:
	var saves := CareerSaves.new("user://tests/closet".path_join(Ids.generate("test")))
	var session := saves.create_career("Closet", PROFILE)
	check(session.is_ok(), "created career")
	if not session.is_ok():
		return
	var repo := session.repo
	var id := session.human_player_id
	var cat := CharacterCatalog.shared()
	var life := CareerCloset.appearance({}, "life")
	var body := life.body
	var pool := CareerCloset.pool({}, body, "Outfits")
	check(pool.size() > 1, "installed starter has rewards")
	var item := pool[0]
	var fee := CareerCloset.cost(item)
	check(not str(await session.act(&"closet", ["buy", body, item])).is_empty(), "empty wallet cannot buy")
	check(not str(await session.act(&"closet", ["open", body, "Outfits", 0, pool])).is_empty(), "empty wallet cannot open")
	check(CareerCloset.read(repo, id).is_empty(), "no reward on refusal")
	check(repo.add_player_money(id, fee + CareerCloset.PRICE * 2, 1, "bonus"), "fund from career earnings")
	check(str(await session.act(&"closet", ["buy", body, item])).is_empty(), "purchase shop item")
	check(not str(await session.act(&"closet", ["buy", body, item])).is_empty(), "no double purchase")
	check(repo.player_balance(id) == CareerCloset.PRICE * 2, "charged shop price once")
	CharacterWardrobe.equip(cat, life, item)
	check(str(await session.act(&"closet", ["wear", body, "life", life.to_dict()])).is_empty(), "save everyday outfit")
	check(not str(await session.act(&"closet", ["wear", body, "fps", life.to_dict()])).is_empty(), "shop items cannot bypass FPS collection")
	check(not str(await session.act(&"closet", ["open", body, "unknown", 0])).is_empty(), "invalid crate rejected")
	check(not str(await session.act(&"closet", ["open", body, "Outfits", 0, [item]])).is_empty(), "cannot choose the drop by changing the pool")
	check(str(await session.act(&"closet", ["open", body, "Outfits", 0, pool])).is_empty(), "buy crate")
	var state := CareerCloset.read(repo, id)
	var reward := str(state["last"])
	check(pool.has(reward) and not CareerCloset.pool(state, body, "Outfits").has(reward), "drop is from the displayed pool and never repeats")
	check(not str(await session.act(&"closet", ["open", body, "Outfits", 0, CareerCloset.pool(state, body, "Outfits")])).is_empty(), "stale request cannot charge again")
	var fps := CareerCloset.appearance(state, "fps")
	CharacterWardrobe.equip(cat, fps, reward)
	check(str(await session.act(&"closet", ["wear", body, "fps", fps.to_dict()])).is_empty(), "save FPS reward")
	var save_id := session.save_id
	session.close()
	session = saves.open_career(save_id)
	state = CareerCloset.read(session.repo, id)
	check(session.repo.player_balance(id) == CareerCloset.PRICE, "one shared balance persists")
	check(CareerCloset.appearance(state, "life").to_dict() == life.to_dict(), "everyday look survives reload")
	check(CareerCloset.appearance(state, "fps").to_dict() == fps.to_dict(), "FPS look survives reload")
	check(str(await session.act(&"closet", ["open", body, "Outfits", 1, CareerCloset.pool(state, body, "Outfits")])).is_empty(), "second crate spends remaining money")
	check(CareerCloset.read(session.repo, id)["last"] != reward and session.repo.player_balance(id) == 0, "second drop unique")
	var reel := CrateReel.new()
	tree.root.add_child(reel)
	reel.start(pool, reward, false)
	check(reel.entries[reel.stop % reel.entries.size()] == reward, "reel lands on persisted item")
	reel.skip()
	check(not reel.is_processing(), "skip stops reveal")
	reel.free()
	session.close()
	_clean(ProjectSettings.globalize_path(saves.root))


func _clean(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	for child: String in dir.get_directories():
		_clean(folder.path_join(child))
	DirAccess.remove_absolute(folder)
