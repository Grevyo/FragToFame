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
	var body := CareerCloset.appearance({}, "fps").body
	var pool := CareerCloset.pool({}, body, "Outfits")
	check(pool.size() > 1, "installed starter has rewards")
	var item := "chr_fit_track"
	check(body != life.body and FittedKit.BODIES.has(life.body), "distinct civilian and FPS rigs")
	check(CareerCloset.pool({}, life.body, "Outfits").is_empty(), "civilian items never roll")
	for civilian: String in CareerCloset.bodies("life"):
		var outfit := CharacterWardrobe.default_appearance(cat, civilian)
		for part: String in CharacterWardrobe.CLOTHING_SLOTS:
			check(not outfit.item_in(part).is_empty(), civilian + " starts with " + part)
		for store: String in CareerCloset.STORES:
			if store == "Accessories" and not cat.is_available("body_ih_creative"):
				continue
			var stock := cat.items.keys().any(func(k: String) -> bool: return CareerCloset.shop(k) == store and CareerCloset.available(civilian, k) and not CareerCloset.starter(civilian, k))
			check(stock, civilian + " stock for " + store)
	var legacy := {"format_version": 1, "life": CharacterWardrobe.default_appearance(cat, body).to_dict(), "life_owned": ["chr_qm_swat_body"]}
	check(repo.set_meta_value("closet/" + id, JSON.stringify(legacy)), "set up legacy outfit")
	var migrated := CareerCloset.read(repo, id)
	check(migrated.has("legacy_life") and CareerCloset.owns(migrated, "fps", body, "chr_qm_swat_body"), "old gear retained in compatible locker")
	repo.set_meta_value("closet/" + id, "{}")
	var magnets := CareerCloset.pool({}, body, "Magnets")
	var odds := DropCatalog.odds(magnets)
	var sum := 0.0
	for chance: float in odds.values():
		sum += chance
	check(is_equal_approx(sum, 1.0) and is_equal_approx(odds["magnet/mag_gold_trophy"], 0.0001), "eight tiers normalize and Mythical starts at one in ten thousand")
	check(not str(await session.act(&"closet", ["magnet", body, "mag_ace", "wpn_ak47", 0])).is_empty(), "locked Magnet rejected")
	check(not str(await session.act(&"closet", ["knife", body, "knf_butterfly"])).is_empty(), "locked knife rejected")
	check(not str(await session.act(&"closet", ["buy", body, pool[0]])).is_empty(), "operator items cannot be bought")
	var fee := CareerCloset.cost(item)
	check(not str(await session.act(&"closet", ["buy", life.body, item])).is_empty(), "empty wallet cannot buy")
	check(not str(await session.act(&"closet", ["open", body, "Outfits", 0, pool])).is_empty(), "empty wallet cannot open")
	check(CareerCloset.read(repo, id).is_empty(), "no reward on refusal")
	check(repo.add_player_money(id, fee + CareerCloset.PRICE * 2, 1, "bonus"), "fund from career earnings")
	check(str(await session.act(&"closet", ["buy", life.body, item])).is_empty(), "purchase shop item")
	check(not str(await session.act(&"closet", ["buy", life.body, item])).is_empty(), "no double purchase")
	check(repo.player_balance(id) == CareerCloset.PRICE * 2, "charged shop price once")
	CharacterWardrobe.equip(cat, life, item)
	check(str(await session.act(&"closet", ["wear", life.body, "life", life.to_dict()])).is_empty(), "save everyday outfit")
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
	check(session.repo.add_player_money(id, 1575, 1, "bonus"), "fund armoury cases")
	for pack: String in ["Magnets", "Knives"]:
		var drops := CareerCloset.pool(state, body, pack)
		var serial := int(CareerCloset.read(session.repo, id)["serial"])
		check(str(await session.act(&"closet", ["open", body, pack, serial, drops])).is_empty(), "open " + pack)
		state = CareerCloset.read(session.repo, id)
		var prize := str(state["last"]).get_slice("/", 1)
		var command := ["knife", body, prize] if pack == "Knives" else ["magnet", body, prize, "wpn_ak47", 0]
		check(str(await session.act(&"closet", command)).is_empty(), "equip " + pack)
	check(session.repo.player_balance(id) == 0, "collection-specific prices")
	var reel := CrateReel.new()
	tree.root.add_child(reel)
	reel.start(pool, reward, false)
	check(reel.entries[reel.stop % reel.entries.size()] == reward, "reel lands on persisted item")
	reel.skip()
	check(not reel.is_processing(), "skip stops reveal")
	reel.free()
	session.close()
	await wait_frames(3)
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
