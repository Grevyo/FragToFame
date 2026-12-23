class_name DamageInfo
extends RefCounted
## One damage event. Plain data so it can later feed the match event stream and statistics.

const CAUSE_WEAPON: StringName = &"weapon"
const CAUSE_WORLD: StringName = &"world"
## Thrown utility (frag blast, fire); [member weapon_id] names the grenade.
const CAUSE_UTILITY: StringName = &"utility"

var amount: int = 0
## Damage actually removed from health (≤ amount); filled in by [Health].
var applied: int = 0
## Armour points removed by this hit; filled in by [Health].
var armour_damage: int = 0
## Fraction of [member amount] that passes through armour (1.0 = ignores armour).
var armour_penetration: float = 1.0
var cause: StringName = CAUSE_WEAPON
var zone: StringName = &""
var weapon_id: StringName = &""
## Stable ID of the attacker (player or bot ID), empty for world damage.
var source_id: String = ""
var distance: float = 0.0
var position: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.ZERO


static func world(amount_value: int) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = amount_value
	info.cause = CAUSE_WORLD
	return info


## The event as sent to another computer in a match played together.
func to_array() -> Array:
	return [amount, applied, armour_damage, armour_penetration, String(cause), String(zone), String(weapon_id),
		source_id, distance, position, direction]


## The event from [method to_array], or null when it is not one.
static func from_array(data: Array) -> DamageInfo:
	var types: Array[int] = [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING, TYPE_STRING,
		TYPE_STRING, TYPE_FLOAT, TYPE_VECTOR3, TYPE_VECTOR3]
	if data.size() != types.size():
		return null
	for i: int in types.size():
		if typeof(data[i]) != types[i] or (data[i] is float and not is_finite(data[i] as float)):
			return null
	var info := DamageInfo.new()
	info.amount = int(data[0])
	info.applied = int(data[1])
	info.armour_damage = int(data[2])
	info.armour_penetration = float(data[3])
	info.cause = StringName(str(data[4]))
	info.zone = StringName(str(data[5]))
	info.weapon_id = StringName(str(data[6]))
	info.source_id = str(data[7])
	info.distance = float(data[8])
	info.position = data[9] as Vector3
	info.direction = data[10] as Vector3
	return info


func is_headshot() -> bool:
	return zone == DamageModel.ZONE_HEAD
