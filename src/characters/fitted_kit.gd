class_name FittedKit
extends RefCounted
## Original fitted garments. Cut a shell in bind space, retaining the Universal body's
## exact vertex weights and skin. Cache geometry per body, colours per wearer.
const BODIES := ["body_qu_male", "body_qu_female"]
const DEFAULTS := {"upper_body": "tee", "lower_body": "denim", "footwear": "canvas"}
# Name, slot, shop, price, fabric, trim, pattern, ease (m).
const STYLES := {
	"tee": ["Studio tee", "upper_body", "", 0, "253d58", "8cd7ea", "tee", 0.014],
	"denim": ["Midnight denim", "lower_body", "", 0, "263244", "33475c", "plain", 0.012],
	"canvas": ["Canvas lows", "footwear", "", 0, "e1e6eb", "303b51", "low", 0.015],
	"track": ["Relay track jacket", "upper_body", "Streetwear", 180, "116b75", "9cfbd5", "zip", 0.026],
	"sunset": ["Sunset raglan", "upper_body", "Streetwear", 65, "e35e40", "401d30", "raglan", 0.019],
	"jog": ["Side stripe joggers", "lower_body", "Streetwear", 95, "19243c", "63e5ec", "stripe", 0.021],
	"run": ["Volt runners", "footwear", "Footwear", 145, "2a3850", "c3ff57", "run", 0.022],
	"high": ["Orbit high tops", "footwear", "Footwear", 320, "c23954", "f5ede2", "high", 0.026],
	"silk": ["Atelier gold piping", "upper_body", "Luxury fashion", 3200, "16121e", "efbd5c", "zip", 0.018],
	"tailor": ["Atelier trousers", "lower_body", "Luxury fashion", 1250, "211e2a", "d29b54", "stripe", 0.016],
	"carbon": ["Carbon match jersey", "upper_body", "Team store", 90, "14213a", "ff743a", "jersey", 0.017],
	"ice": ["Glacier away jersey", "upper_body", "Team store", 110, "ebf3fc", "2489da", "away", 0.016],
	"stream": ["Signal studio top", "upper_body", "Gaming store", 120, "603b94", "e793fc", "away", 0.02],
}
static var _cache: Dictionary[String, ArrayMesh] = {}


static func register(cat: CharacterCatalog) -> void:
	for body: String in BODIES:
		if not cat.has_body(body):
			return
		var entry := cat.body(body)
		for slot: String in DEFAULTS:
			entry["slots"].append(slot)
			entry["required"].append(slot)
			entry["defaults"][slot] = "chr_fit_" + str(DEFAULTS[slot])
	for style: String in STYLES:
		var row: Array = STYLES[style]
		var id := "chr_fit_" + style
		cat.items[id] = {"id": id, "name": row[0], "slot": row[1], "store": row[2], "price": row[3],
			"pack": "quaternius_universal_base", "fits": BODIES, "pattern": style,
			"model": cat.body(BODIES[0])["model"], "unlock": {"kind": "starter"},
			"colours": [{"id": "fabric", "material": "Fabric", "label": "Fabric", "default": "#" + str(row[4]), "team": "primary"},
				{"id": "trim", "material": "Trim", "label": "Trim", "default": "#" + str(row[5]), "team": "secondary"}]}


static func make(body: String, style: String, bases: Array[MeshInstance3D]) -> MeshInstance3D:
	for base: MeshInstance3D in bases:
		for surface: int in base.mesh.get_surface_count():
			var mat := base.mesh.surface_get_material(surface)
			if mat == null or not mat.resource_name.begins_with("MI_Superhero"):
				continue
			var key := body + "/" + style
			if not _cache.has(key):
				_cache[key] = _cut(base.mesh.surface_get_arrays(surface), STYLES[style], body == BODIES[1])
			var part := MeshInstance3D.new()
			part.name = "Fit_" + style
			part.mesh = _cache[key]
			part.skin = base.skin
			part.transform = base.transform
			return part
	return null


const PATTERNS := ["tee", "zip", "raglan", "jersey", "away", "plain", "stripe", "low", "run", "high"]


static func dye(part: MeshInstance3D, look: CharacterAppearance, id: String) -> void:
	var row: Array = STYLES[id.trim_prefix("chr_fit_")]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/characters/fitted_fabric.gdshader")
	mat.set_shader_parameter("style", PATTERNS.find(row[6]))
	var long_sleeve := 0.38 if look.body == BODIES[1] else 0.42
	mat.set_shader_parameter("sleeve", long_sleeve if row[6] == "zip" else 0.205)
	mat.set_shader_parameter("fabric", look.colour(id, "fabric", Color(str(row[4]))))
	mat.set_shader_parameter("trim", look.colour(id, "trim", Color(str(row[5]))))
	part.material_override = mat


static func _cut(arrays: Array, row: Array, female: bool) -> ArrayMesh:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := PackedInt32Array()
	var unit := 1.766 if female else 1.81
	var top: bool = row[1] == "upper_body"
	var bottom: bool = row[1] == "lower_body"
	var lo := 0.526 if top else (0.054 if bottom else -0.1)
	var hi := 0.853 if top else (0.563 if bottom else 0.115)
	for i: int in range(0, indices.size(), 3):
		var a := points[indices[i]].y / unit
		var b := points[indices[i+1]].y / unit
		var c := points[indices[i+2]].y / unit
		if maxf(a, maxf(b, c)) < lo or minf(a, minf(b, c)) > hi:
			continue
		faces.append(indices[i])
		faces.append(indices[i+1])
		faces.append(indices[i+2])
	var uv := PackedVector2Array()
	var depth := PackedVector2Array()
	for i: int in points.size():
		var p := points[i] / unit
		uv.append(Vector2(p.x, p.y))
		depth.append(Vector2(p.z, 0))
		var n := normals[i]
		var thickness := float(row[7])
		if top:
			thickness += 0.016 * (1.0 - smoothstep(0.56, 0.68, p.y))
			n.y *= smoothstep(0.60, 0.71, p.y)
		points[i] += n * thickness
	arrays[Mesh.ARRAY_INDEX] = faces
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = depth
	for channel: int in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
		arrays[channel] = null
	var result := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() == points.size() * 8 else 0
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return result
