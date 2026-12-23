class_name CareerCloset
extends RefCounted
## One inventory per professional in the career save. Only the host chooses a drop.
const PRICE := 150
const LIFE := "life"
const FPS := "fps"
const COAT := "coat/"
const PACKS := ["Outfits", "Headgear", "Coats"]
const CLOTHES := ["upper_body", "lower_body", "footwear", "hands", "outerwear", "costume", "socks"]


static func read(repo: CareerRepository, player: String) -> Dictionary:
	var saved: Variant = JSON.parse_string(repo.meta_value("closet/" + player, "{}"))
	return saved if saved is Dictionary else {}


static func starter(body: String, id: String) -> bool:
	var cat := CharacterCatalog.shared()
	return cat.default_item(body, str(cat.item(id).get("slot", ""))) == id


static func owns(state: Dictionary, side: String, body: String, id: String) -> bool:
	return id.is_empty() or (state.get(side + "_owned", []) as Array).has(id) or (not id.begins_with(COAT) and starter(body, id))


static func appearance(state: Dictionary, side: String) -> CharacterAppearance:
	var cat := CharacterCatalog.shared()
	var look := CharacterWardrobe.default_appearance(cat, CharacterWardrobe.first_available_body(cat))
	if state.has(side):
		look = CharacterAppearance.from_dict(state[side])
	elif side == FPS:
		CharacterWardrobe.apply_team_colours(cat, look, Color("16748b"), Color("ff8a47"))
	elif not look.item_in("upper_body").is_empty():
		CharacterWardrobe.apply_team_colours(cat, look, Color("974738"), Color("f4ce8c"))
	CharacterWardrobe.sanitize(cat, look)
	return look


static func cost(id: String) -> int:
	match str(CharacterCatalog.shared().item(id).get("slot", "")):
		"hair", "facial_hair", "eyebrows", "face", "head": return 35
		"costume", "outerwear": return 120
		"upper_body", "lower_body", "footwear": return 75
	return 50


static func title(id: String) -> String:
	if id.begins_with(COAT):
		var coat := CoatLibrary.coat(id.trim_prefix(COAT))
		return str(coat.get("name", "Coat"))
	return CharacterCatalog.shared().display_name(id)


static func pool(state: Dictionary, body: String, pack: String) -> Array[String]:
	var result: Array[String] = []
	var cat := CharacterCatalog.shared()
	if not PACKS.has(pack) or not cat.has_body(body) or not cat.is_available(body):
		return result
	if pack == "Coats":
		for coat: Dictionary in CoatLibrary.all():
			var key := COAT + str(coat["id"])
			if coat["source"] == CoatLibrary.SOURCE_OFFICIAL and not owns(state, FPS, body, key):
				result.append(key)
	else:
		for slot: String in cat.body_slots(body):
			if CLOTHES.has(slot) != (pack == "Outfits"):
				continue
			for id: String in cat.items_for(slot, body):
				if cat.is_available(id) and cat.fit_problem(id, body).is_empty() and not owns(state, FPS, body, id):
					result.append(id)
	result.sort()
	return result


## Validate the entire submitted outfit, including optional items and body-specific defaults.
static func act(repo: CareerRepository, player: String, args: Array) -> String:
	var op := HumanActions.text(args, 0)
	var body := HumanActions.text(args, 1)
	var key := HumanActions.text(args, 2)
	var cat := CharacterCatalog.shared()
	if not cat.has_body(body) or not cat.is_available(body):
		return "Choose an installed character."
	var state := read(repo, player)
	var fee := 0
	var note := ""
	match op:
		"buy", "open":
			var side := LIFE if op == "buy" else FPS
			if side == LIFE:
				if not cat.has_item(key) or not cat.is_available(key) or not cat.fit_problem(key, body).is_empty():
					return "That item does not fit."
				if owns(state, side, body, key):
					return "Already owned."
				fee = cost(key)
			else:
				var choices := pool(state, body, key)
				if args.size() != 5 or not args[4] is Array or choices != args[4]:
					return "The host has a different item pool. Check installed packs and reopen the wardrobe."
				if choices.is_empty():
					return "No new items in this crate."
				if HumanActions.whole(args, 3) != int(state.get("serial", 0)):
					return "Your inventory changed. Reopen the wardrobe."
				fee = PRICE
				key = choices.pick_random()
				state["last"] = key
				state["last_body"] = body
				state["serial"] = int(state.get("serial", 0)) + 1
			var owned: Array = state.get(side + "_owned", [])
			owned.append(key)
			state[side + "_owned"] = owned
			note = ("Shop: " if side == LIFE else "FPS crate: ") + title(key)
		"wear":
			if not key in [LIFE, FPS] or args.size() != 4 or not args[3] is Dictionary:
				return "Choose a character."
			var look := CharacterAppearance.from_dict(args[3])
			if look.body != body or not CharacterWardrobe.sanitize(cat, look).is_empty():
				return "Check the fit of this outfit."
			for id: String in look.items.values():
				if not owns(state, key, body, id):
					return "Unlock %s before saving." % title(id)
			state[key] = look.to_dict()
		"coat":
			if not key.is_empty() and (not CoatLibrary.fits(StringName(HumanActions.text(args, 3)), key) or not owns(state, FPS, body, COAT + key)):
				return "Unlock this Coat first."
			var equipped: Dictionary = state.get("coats", {})
			var weapon := HumanActions.text(args, 3)
			if not WeaponModels.has_model(StringName(weapon)):
				return "Unknown weapon."
			equipped[weapon] = key
			state["coats"] = equipped
		_:
			return "Unknown wardrobe action."
	if repo.player_balance(player) < fee and fee > 0:
		return "Not enough career money. Earn it from wins, bonuses or salary."
	state["format_version"] = 1
	var saved := repo.transaction(func() -> bool:
		if fee > 0 and (repo.player_balance(player) < fee or not repo.add_player_money(player, -fee, repo.current_day(), "expense", note)):
			return false
		return repo.set_meta_value("closet/" + player, JSON.stringify(state)))
	return "" if saved else "Could not save this change. No money was spent."
