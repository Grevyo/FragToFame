class_name CareerCloset
extends RefCounted
## One inventory per professional in the career save. Only the host chooses a drop.
const PRICE := 150
const LIFE := "life"
const FPS := "fps"
const COAT := "coat/"
const STORES := ["Barber", "Streetwear", "Footwear", "Accessories", "Gaming store", "Luxury fashion", "Team store"]
const OPERATORS := ["body_qm_modular_male", "body_ih_creative"]


static func bodies(side: String) -> Array[String]:
	var result: Array[String] = []
	for body: String in (FittedKit.BODIES if side == LIFE else OPERATORS):
		if CharacterCatalog.shared().is_available(body):
			result.append(body)
	return result


static func shop(id: String) -> String:
	var entry := CharacterCatalog.shared().item(id)
	if entry.has("store"):
		return entry["store"]
	match str(entry.get("slot", "")):
		"hair", "eyebrows", "facial_hair": return "Barber"
		"facewear", "headwear": return "Accessories"
		"accessory": return "Gaming store"
	return ""


static func available(body: String, id: String) -> bool:
	var cat := CharacterCatalog.shared()
	if not cat.has_item(id) or not cat.is_available(id) or not cat.fit_problem(id, body).is_empty():
		return false
	if not FittedKit.BODIES.has(body) or starter(body, id):
		return true
	return not shop(id).is_empty() and DropCatalog.group(id) != "Chaos"


static func read(repo: CareerRepository, player: String) -> Dictionary:
	var saved: Variant = JSON.parse_string(repo.meta_value("closet/" + player, "{}"))
	if not saved is Dictionary:
		return {}
	var state: Dictionary = saved
	# Keep incompatible originals for recovery. Carry previous purchases across
	# to the compatible locker once, without creating a new source of paid items.
	if int(state.get("format_version", 1)) < 2 and not state.is_empty():
		for side: String in [LIFE, FPS]:
			var other := FPS if side == LIFE else LIFE
			var carried: Array = state.get(side + "_owned", [])
			for id: String in state.get(other + "_owned", []):
				if not carried.has(id) and bodies(side).any(func(b: String) -> bool: return available(b, id)) and not bodies(other).any(func(b: String) -> bool: return available(b, id)):
					carried.append(id)
			state[side + "_owned"] = carried
			if state.has(side) and not bodies(side).has(state[side].get("body", "")):
				state["legacy_" + side] = state[side]
				state.erase(side)
	return state


static func starter(body: String, id: String) -> bool:
	var cat := CharacterCatalog.shared()
	return cat.default_item(body, str(cat.item(id).get("slot", ""))) == id


static func owns(state: Dictionary, side: String, body: String, id: String) -> bool:
	return id.is_empty() or (state.get(side + "_owned", []) as Array).has(id) or (not id.begins_with(COAT) and starter(body, id))


static func appearance(state: Dictionary, side: String) -> CharacterAppearance:
	var cat := CharacterCatalog.shared()
	var look := CharacterWardrobe.default_appearance(cat, bodies(side)[0])
	if state.has(side) and bodies(side).has(state[side].get("body", "")):
		look = CharacterAppearance.from_dict(state[side])
	elif side == FPS:
		CharacterWardrobe.apply_team_colours(cat, look, Color("16748b"), Color("ff8a47"))
	CharacterWardrobe.sanitize(cat, look)
	return look


static func cost(id: String) -> int:
	var item := CharacterCatalog.shared().item(id)
	if item.has("price"):
		return int(item["price"])
	match shop(id):
		"Barber": return 35
		"Gaming store": return 190
		"Accessories": return 85
	return 0


static func title(id: String) -> String:
	if id.begins_with(DropCatalog.MAGNET):
		return MagnetCatalog.display_name(id.trim_prefix(DropCatalog.MAGNET))
	if id.begins_with(DropCatalog.KNIFE):
		return WeaponModels.display_name(StringName(id.trim_prefix(DropCatalog.KNIFE)))
	if id.begins_with(COAT):
		var coat := CoatLibrary.coat(id.trim_prefix(COAT))
		return str(coat.get("name", "Coat"))
	return CharacterCatalog.shared().display_name(id)


static func pool(state: Dictionary, body: String, pack: String) -> Array[String]:
	var result: Array[String] = []
	var cat := CharacterCatalog.shared()
	if not DropCatalog.PACKS.has(pack) or not bodies(FPS).has(body):
		return result
	# A fifth field supplies an explicit themed selection for future collections.
	var definition: Array = DropCatalog.PACKS[pack]
	if definition.size() > 4:
		for id: String in definition[4]:
			if result.has(id) or owns(state, FPS, body, id):
				continue
			if id.begins_with(DropCatalog.MAGNET):
				if MagnetCatalog.has(id.trim_prefix(DropCatalog.MAGNET)):
					result.append(id)
			elif id.begins_with(DropCatalog.KNIFE):
				if WeaponModels.is_knife(StringName(id.trim_prefix(DropCatalog.KNIFE))) and id != DropCatalog.KNIFE + String(WeaponModels.DEFAULT_KNIFE):
					result.append(id)
			elif id.begins_with(COAT):
				if CoatLibrary.coat(id.trim_prefix(COAT)).get("source") == CoatLibrary.SOURCE_OFFICIAL:
					result.append(id)
			elif available(body, id):
				result.append(id)
	elif pack == "Magnets":
		for magnet: String in MagnetCatalog.ids():
			var key := DropCatalog.MAGNET + magnet
			if not owns(state, FPS, body, key):
				result.append(key)
	elif pack == "Knives":
		for knife: StringName in WeaponModels.KNIVES:
			var key := DropCatalog.KNIFE + String(knife)
			if knife != WeaponModels.DEFAULT_KNIFE and not owns(state, FPS, body, key):
				result.append(key)
	elif pack == "Coats":
		for coat: Dictionary in CoatLibrary.all():
			var key := COAT + str(coat["id"])
			if coat["source"] == CoatLibrary.SOURCE_OFFICIAL and not owns(state, FPS, body, key):
				result.append(key)
	else:
		for slot: String in cat.body_slots(body):
			for id: String in cat.items_for(slot, body):
				if DropCatalog.group(id) == pack and available(body, id) and not owns(state, FPS, body, id):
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
		"knife":
			var knife := StringName(key)
			if not WeaponModels.is_knife(knife) or (knife != WeaponModels.DEFAULT_KNIFE and not owns(state, FPS, body, DropCatalog.KNIFE + key)):
				return "Unlock this knife first."
			state["knife"] = key
		"magnet":
			var model := HumanActions.text(args, 3)
			var index := HumanActions.whole(args, 4)
			if args.size() != 5 or not WeaponModels.has_slots(StringName(model)) or index < 0 or index >= WeaponModels.SLOT_COUNT:
				return "Choose a weapon slot."
			if not key.is_empty() and (not MagnetCatalog.has(key) or not owns(state, FPS, body, DropCatalog.MAGNET + key)):
				return "Unlock this Magnet first."
			var equipped: Dictionary = state.get("magnets", {})
			var slots: Array = equipped.get(model, ["", "", "", "", ""])
			slots[index] = key
			equipped[model] = slots
			state["magnets"] = equipped
		"buy", "open":
			var side := LIFE if op == "buy" else FPS
			if side == LIFE:
				if not bodies(LIFE).has(body) or not available(body, key) or cost(key) <= 0:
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
				fee = int(DropCatalog.PACKS[key][1])
				state["last_pack"] = key
				key = DropCatalog.pick(choices, randf())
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
			if not bodies(key).has(body) or look.body != body or not CharacterWardrobe.sanitize(cat, look).is_empty():
				return "Check the fit of this outfit."
			for id: String in look.items.values():
				if not available(body, id) or not owns(state, key, body, id):
					return "Unlock %s before saving." % title(id)
			state[key] = look.to_dict()
		"coat":
			var custom: bool = CoatLibrary.coat(key).get("source", "") == CoatLibrary.SOURCE_CUSTOM
			if not key.is_empty() and (not CoatLibrary.fits(StringName(HumanActions.text(args, 3)), key) or (not custom and not owns(state, FPS, body, COAT + key))):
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
	state["format_version"] = 2
	var saved := repo.transaction(func() -> bool:
		if fee > 0 and (repo.player_balance(player) < fee or not repo.add_player_money(player, -fee, repo.current_day(), "expense", note)):
			return false
		return repo.set_meta_value("closet/" + player, JSON.stringify(state)))
	return "" if saved else "Could not save this change. No money was spent."
