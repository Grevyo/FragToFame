class_name DropCatalog
extends RefCounted
## Add collections here. Each entry selects a source, its store price and display colour.
const PACKS := {
	"Outfits": ["Street Combat", 150, "Streetwear and combat gear", "32dac6"],
	"Headgear": ["Operator", 300, "Heads, masks and accessories", "729bff"],
	"Chaos": ["Absolute Chaos", 200, "Royalty, space suits and absurd costumes", "ff79bf"],
	"Gloves": ["Glove Drop", 750, "First-person gloves", "c08bff"],
	"Magnets": ["Magnet Capsule", 75, "Weapon decals", "ffe17b"],
	"Knives": ["Elite Arsenal", 1500, "Knife models", "ff7047"],
	"Finals": ["Championship", 500, "Tournament Magnets and trophy gear", "ffe1ad",
		["magnet/mag_f2f_badge", "magnet/mag_ace", "magnet/mag_mvp", "magnet/mag_trophy_shield", "magnet/mag_gold_trophy", "chr_qm_hat_crown"]],
	"Coats": ["Weapon Coats", 500, "Official weapon finishes", "6ae4fb"],
}
const TIERS := ["Common", "Standard", "Uncommon", "Refined", "Elite", "Prestige", "Legendary", "Mythical"]
const COLOURS := ["ffffff", "a1acbc", "68ea85", "5fa7ff", "bd87ff", "ff5768", "ffc04a", "ff80ef"]
const WEIGHTS := [4000, 2600, 1700, 1000, 480, 180, 39, 1]
const MAGNET := "magnet/"
const KNIFE := "knife/"
const COAT := "coat/"
const SPECIAL := ["king", "spacesuit", "bunny", "clown", "pacifier", "costume", "crown", "slipper", "straw_hat", "farmer", "beach", "hat_049"]
const KNIFE_TIERS := {"knf_t_dagger": 2, "knf_bayonet": 3, "knf_nomad": 4, "knf_skeleton": 5, "knf_karambit": 6, "knf_butterfly": 7}
const MAGNET_TIERS := [0, 3, 1, 4, 0, 1, 2, 3, 6, 0, 2, 4, 7, 1, 2, 5, 1, 3, 2, 4, 0, 3, 0, 5, 6, 1]


static func group(id: String) -> String:
	if id.begins_with(MAGNET):
		return "Magnets"
	if id.begins_with(KNIFE):
		return "Knives"
	if id.begins_with(COAT):
		return "Coats"
	for tag: String in SPECIAL:
		if id.contains(tag):
			return "Chaos"
	var slot := str(CharacterCatalog.shared().item(id).get("slot", ""))
	if slot == "hands":
		return "Gloves"
	return "Outfits" if slot in ["upper_body", "lower_body", "footwear", "outerwear", "socks"] else "Headgear"


static func tier(id: String) -> int:
	if id.begins_with(MAGNET):
		var index := MagnetCatalog.IDS.find(id.trim_prefix(MAGNET))
		return MAGNET_TIERS[index] if index >= 0 and index < MAGNET_TIERS.size() else 0
	if id.begins_with(KNIFE):
		return KNIFE_TIERS.get(id.trim_prefix(KNIFE), 0)
	if id.begins_with(COAT):
		var rarity := str(CoatLibrary.coat(id.trim_prefix(COAT)).get("rarity", "standard")).capitalize()
		return maxi(0, TIERS.find(rarity))
	if id.ends_with("crown") or id.ends_with("costume_10_001"):
		return 7
	if "spacesuit" in id or "hat_049" in id:
		return 6
	if "king" in id or "gloves_014" in id or "costume" in id:
		return 5
	if "swat" in id or "clown" in id or "gloves" in id:
		return 4
	if "punk" in id or "hat" in id:
		return 3
	if "suit" in id or "glasses" in id or "backpack" in id:
		return 2
	if "worker" in id or "farmer" in id or "beach" in id:
		return 1
	return 0


static func colour(rank: int, phase: float = 0.0) -> Color:
	return Color.from_hsv(fposmod(phase, 1.0), 0.66, 1.0) if rank == 7 else Color(COLOURS[rank])


## Roll a tier among those still stocked, then one item in that tier.
## The screen uses these same normalized probabilities.
static func odds(pool: Array[String]) -> Dictionary[String, float]:
	var counts: Dictionary[int, int] = {}
	var total := 0.0
	for id: String in pool:
		var rank := tier(id)
		if not counts.has(rank):
			total += float(WEIGHTS[rank])
		counts[rank] = int(counts.get(rank, 0)) + 1
	var result: Dictionary[String, float] = {}
	for id: String in pool:
		var rank := tier(id)
		result[id] = float(WEIGHTS[rank]) / total / counts[rank]
	return result


static func pick(pool: Array[String], roll: float) -> String:
	var chances := odds(pool)
	for id: String in pool:
		roll -= chances[id]
		if roll < 0:
			return id
	return pool[-1]
