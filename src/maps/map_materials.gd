class_name MapMaterials
extends RefCounted
## Original tileable colour and normal maps, generated once per material and shared by the
## editor and the FPS runtime. World-space mapping aligns neighbouring pieces. Pieces store a
## palette ID; "" uses the piece type's default.

const TEXTURE_SIZE: int = 256
const SWATCH_SIZE: int = 32

## "repeat" is metres per tile. Each pattern describes a surface and its relief.
const PALETTE: Dictionary[String, Dictionary] = {
	"neon_rose": {"label": "Electric pink", "color": Color("ff1058"), "pattern": "plain", "repeat": 1.0,
		"emission": Color("ff1058"), "emission_energy": 3.5},
	"neon_aqua": {"label": "Laser blue", "color": Color("08dafa"), "pattern": "plain", "repeat": 1.0,
		"emission": Color("08dafa"), "emission_energy": 3.1},
	"neon_amber": {"label": "Paper lantern", "color": Color("ff6315"), "pattern": "plain", "repeat": 1.0,
		"emission": Color("ff6315"), "emission_energy": 3.0},
	"neon_iris": {"label": "Ultraviolet", "color": Color("8834ff"), "pattern": "plain", "repeat": 1.0,
		"emission": Color("8834ff"), "emission_energy": 3.8},
	"neon_lemon": {"label": "Golden neon", "color": Color("ffbc22"), "pattern": "plain", "repeat": 1.0,
		"emission": Color("ffbc22"), "emission_energy": 2.8},
	"neon_jade": {"label": "Mint neon", "color": Color("12ff9b"), "pattern": "plain", "repeat": 1.0,
		"emission": Color("12ff9b"), "emission_energy": 2.9},
	"neon_pearl": {"label": "Pearl light box", "color": Color("b4c1d8"), "pattern": "plain", "repeat": 1.0,
		"emission": Color("ffecce"), "emission_energy": 0.58},
	"night_road": {"label": "Rain slick asphalt", "color": Color("414459"), "pattern": "plaster", "repeat": 4.0, "roughness": 0.15, "metallic": 0.25},
	"night_tile": {"label": "Wet ceramic", "color": Color("485074"), "pattern": "tile", "repeat": 2.4, "roughness": 0.18, "metallic": 0.32},
	"night_ink": {"label": "Black lacquer", "color": Color("292744"), "pattern": "plain", "repeat": 2.0, "roughness": 0.26},
	"night_tower": {"label": "High rise windows", "color": Color("1f2544"), "pattern": "plain", "repeat": 24.0,
		"emission": Color.WHITE, "emission_energy": 1.25},
	"alpine_snow": {"label": "Wind-packed snow", "color": Color("d6e7fb"), "pattern": "plaster", "repeat": 4.2, "roughness": 0.9},
	"alpine_ice": {"label": "Glacier ice", "color": Color("74daff"), "pattern": "ripples", "repeat": 3.8, "roughness": 0.17, "emission": Color("43bcf7"), "emission_energy": 0.36},
	"alpine_fir": {"label": "Silver fir", "color": Color("164450"), "pattern": "plain", "repeat": 2.2},
	"alpine_red": {"label": "Rescue vermilion", "color": Color("ed3825"), "pattern": "plain", "repeat": 1.8},
	"alpine_cedar": {"label": "Honey cedar", "color": Color("b96b3b"), "pattern": "lap", "repeat": 1.8},
	"alpine_blue": {"label": "Glacier blue steel", "color": Color("137091"), "pattern": "standing", "repeat": 2.4},
	"quay_red": {"label": "Salt-stained dock brick", "color": Color("9c5039"), "pattern": "brick", "repeat": 1.65},
	"quay_glaze": {"label": "Harbour green faience", "color": Color("29615d"), "pattern": "subway", "repeat": 1.14, "roughness": 0.34},
	"quay_copper": {"label": "Verdigris roof seams", "color": Color("46746d"), "pattern": "standing", "repeat": 2.6, "metallic": 0.4},
	"estate_cream": {"label": "Cream pebbledash", "color": Color("d7bf96"), "pattern": "dash", "repeat": 1.2},
	"estate_claret": {"label": "Claret closeboards", "color": Color("834039"), "pattern": "lap", "repeat": 1.8},
	"estate_pine": {"label": "Pine green siding", "color": Color("46665b"), "pattern": "lap", "repeat": 2.2},
	"keep_flint": {"label": "Knapped blue flint", "color": Color("686874"), "pattern": "flint", "repeat": 2.0},
	"keep_oak": {"label": "Oiled oak boards", "color": Color("785032"), "pattern": "lap", "repeat": 1.9},
	"keep_banner": {"label": "Garnet brocade", "color": Color("912838"), "pattern": "kilim", "repeat": 1.15},
	"kiln_azure": {"label": "Cobalt star tile", "color": Color("216681"), "pattern": "star", "repeat": 1.0, "roughness": 0.34},
	"kiln_ochre": {"label": "Honey salt glaze", "color": Color("c07733"), "pattern": "subway", "repeat": 1.35, "roughness": 0.34},
	"kiln_umber": {"label": "Kiln soot render", "color": Color("b66a43"), "pattern": "dash", "repeat": 2.3},
	"deck_alloy": {"label": "Brushed fan housing", "color": Color("768598"), "pattern": "rivets", "repeat": 1.5, "metallic": 0.4},
	"deck_vents": {"label": "Graphite vent blades", "color": Color("364454"), "pattern": "louver", "repeat": 1.3, "metallic": 0.4},
	"deck_seam": {"label": "Arctic roof panels", "color": Color("75989f"), "pattern": "standing", "repeat": 2.7, "metallic": 0.4},
	"dyer_ruby": {"label": "Madder dyed cloth", "color": Color("a53447"), "pattern": "kilim", "repeat": 1.4},
	"dyer_night": {"label": "Midnight mosaic", "color": Color("244360"), "pattern": "star", "repeat": 1.2, "roughness": 0.34},
	"dyer_lime": {"label": "Sunbaked lime", "color": Color("c09061"), "pattern": "dash", "repeat": 2.0},
	"rail_safety": {"label": "Safety orange panels", "color": Color("b45227"), "pattern": "rivets", "repeat": 1.6, "metallic": 0.4},
	"rail_iron": {"label": "Oil black steel", "color": Color("434849"), "pattern": "rivets", "repeat": 1.8, "metallic": 0.4},
	"rail_louvers": {"label": "Engine green vents", "color": Color("486761"), "pattern": "louver", "repeat": 1.8, "metallic": 0.4},
	"flaked_teal": {"label": "Peeling teal paint", "color": Color("477e79"), "pattern": "peeling", "repeat": 3.5},
	"flaked_saffron": {"label": "Peeling saffron paint", "color": Color("c88542"), "pattern": "peeling", "repeat": 4.3},
	"ribbed_zinc": {"label": "Corrugated zinc", "color": Color("8898a1"), "pattern": "corrugated", "repeat": 1.8, "metallic": 0.42},
	"ribbed_red": {"label": "Oxide red siding", "color": Color("944d41"), "pattern": "corrugated", "repeat": 2.4},
	"terrazzo": {"label": "Ivory terrazzo", "color": Color("b8ae9d"), "pattern": "terrazzo", "repeat": 1.7},
	"terrazzo_black": {"label": "Basalt terrazzo", "color": Color("484b50"), "pattern": "terrazzo", "repeat": 2.2},
	"split_earth": {"label": "Cracked riverbed", "color": Color("b3895a"), "pattern": "cracks", "repeat": 3.1},
	"fractured_slate": {"label": "Fractured slate", "color": Color("595868"), "pattern": "cracks", "repeat": 2.5},
	"painted_boards": {"label": "Faded blue boards", "color": Color("496678"), "pattern": "planks", "repeat": 1.65},
	"kiln_brick": {"label": "Smoked kiln brick", "color": Color("784535"), "pattern": "brick", "repeat": 1.25},
	"wash_seafoam": {"label": "Seafoam lime render", "color": Color("89aca0"), "pattern": "wash", "repeat": 4.6},
	"wash_rose": {"label": "Rose lime render", "color": Color("ca9076"), "pattern": "wash", "repeat": 4.9},
	"blue_zinc": {"label": "Blue steel siding", "color": Color("506e85"), "pattern": "corrugated", "repeat": 2.2, "metallic": 0.38},
	"green_boards": {"label": "Sage stable boards", "color": Color("5b705b"), "pattern": "planks", "repeat": 1.45},
	"charred_boards": {"label": "Scorched oak", "color": Color("56493f"), "pattern": "planks", "repeat": 1.85},
	"ashlar": {"label": "Honey ashlar", "color": Color("b29772"), "pattern": "ashlar", "repeat": 3.2},
	"ashlar_cold": {"label": "Grey ashlar", "color": Color("80858a"), "pattern": "ashlar", "repeat": 3.6},
	"rail_brick": {"label": "Dark engineering brick", "color": Color("653f38"), "pattern": "brick", "repeat": 0.88},
	"adobe": {"label": "Adobe", "color": Color("c8a878"), "pattern": "plaster", "repeat": 2.0},
	"plaster_white": {"label": "White plaster", "color": Color("e4dccb"), "pattern": "plaster", "repeat": 3.0},
	"plaster_ochre": {"label": "Ochre plaster", "color": Color("d19a4a"), "pattern": "plaster", "repeat": 3.0},
	"sandstone": {"label": "Sandstone blocks", "color": Color("b79a70"), "pattern": "brick", "repeat": 2.0},
	"mud_brick": {"label": "Mud brick", "color": Color("9a6a48"), "pattern": "brick", "repeat": 1.0},
	"stone_paving": {"label": "Stone paving", "color": Color("9c8f7c"), "pattern": "tile", "repeat": 2.0},
	"tile_terracotta": {"label": "Terracotta tile", "color": Color("b5683f"), "pattern": "tile", "repeat": 1.0},
	"sand": {"label": "Sand", "color": Color("d3b27a"), "pattern": "dunes", "repeat": 4.0},
	"packed_earth": {"label": "Packed earth", "color": Color("a9845a"), "pattern": "noise", "repeat": 3.0},
	"concrete": {"label": "Concrete", "color": Color("8f8d86"), "pattern": "panel", "repeat": 3.0},
	"planks": {"label": "Wood planks", "color": Color("8a6a46"), "pattern": "planks", "repeat": 1.2},
	"wood_dark": {"label": "Dark wood", "color": Color("4f3a28"), "pattern": "planks", "repeat": 1.2},
	"metal_rust": {"label": "Rusted metal", "color": Color("7c4a32"), "pattern": "noise", "repeat": 1.0},
	"metal_painted": {"label": "Painted metal", "color": Color("6f7a52"), "pattern": "panel", "repeat": 1.5},
	"metal_dark": {"label": "Dark metal", "color": Color("33363a"), "pattern": "plain", "repeat": 1.0},
	"rubber": {"label": "Rubber", "color": Color("1d1d1f"), "pattern": "plain", "repeat": 1.0},
	"canvas": {"label": "Canvas", "color": Color("8d8a66"), "pattern": "woven", "repeat": 1.5},
	"burlap": {"label": "Burlap", "color": Color("a8946a"), "pattern": "woven", "repeat": 0.8},
	"cloth_red": {"label": "Red cloth", "color": Color("b84a3a"), "pattern": "woven", "repeat": 1.5},
	"cloth_blue": {"label": "Blue cloth", "color": Color("3f6f8f"), "pattern": "woven", "repeat": 1.5},
	"cloth_striped": {"label": "Striped cloth", "color": Color("d8c38a"), "pattern": "stripes", "repeat": 1.0},
	"glass": {"label": "Window glass", "color": Color("2c3a44"), "pattern": "plain", "repeat": 1.0, "roughness": 0.12},
	"water": {"label": "Water", "color": Color("2f5f6a"), "pattern": "plain", "repeat": 1.0, "roughness": 0.35},
	"cobblestone": {"label": "Worn cobblestone", "color": Color("8d8070"), "pattern": "cobbles", "repeat": 1.6},
	"granite_setts": {"label": "Granite setts (road)", "color": Color("6e6b66"), "pattern": "setts", "repeat": 1.2},
	"dirt": {"label": "Trodden dirt", "color": Color("6f5a43"), "pattern": "dirt", "repeat": 3.0},
	"gravel": {"label": "Loose gravel", "color": Color("8b867b"), "pattern": "gravel", "repeat": 0.7},
	"grass_worn": {"label": "Worn grass", "color": Color("5b6a3a"), "pattern": "grass", "repeat": 1.6},
	"flagstones": {"label": "Flagstone pavement", "color": Color("8e8a80"), "pattern": "flags", "repeat": 2.4},
	"limewash": {"label": "Aged limewash", "color": Color("d9c9ac"), "pattern": "plaster", "repeat": 2.0},
	"limestone": {"label": "Cut limestone", "color": Color("bdb69f"), "pattern": "stone", "repeat": 1.8},
	"fired_clay": {"label": "Fired clay", "color": Color("a85035"), "pattern": "clay", "repeat": 0.7},
	"weathered_wood": {"label": "Weathered timber", "color": Color("836549"), "pattern": "planks", "repeat": 1.4},
	"steel_grating": {"label": "Steel grating", "color": Color("5d6268"), "pattern": "grating", "repeat": 0.6, "metallic": 0.4},
	"hazard_paint": {"label": "Hazard stripes", "color": Color("d4a62a"), "pattern": "hazard", "repeat": 1.0},
	"granite_blocks": {"label": "Granite blocks", "color": Color("8f8a7e"), "pattern": "brick", "repeat": 2.4},
	"mossy_stone": {"label": "Mossy fieldstone", "color": Color("7d8270"), "pattern": "stone", "repeat": 2.0},
	"foliage": {"label": "Foliage", "color": Color("4f6b3a"), "pattern": "noise", "repeat": 1.2},
	"slate": {"label": "Slate", "color": Color("4e5560"), "pattern": "tile", "repeat": 0.8},
	"lamp_glass": {"label": "Lit lamp glass", "color": Color("ffe2a8"), "pattern": "plain", "repeat": 1.0,
		"roughness": 0.2, "emission": Color("ffcf8a"), "emission_energy": 2.4},
	"embers": {"label": "Glowing embers", "color": Color("5a2414"), "pattern": "noise", "repeat": 0.5,
		"emission": Color("ff7a2a"), "emission_energy": 3.0},
	"brass": {"label": "Hammered brass", "color": Color("a58348"), "pattern": "metal", "repeat": 0.8,
		"roughness": 0.52, "metallic": 0.76},
	"red_brick": {"label": "Red brick", "color": Color("8e4433"), "pattern": "brick", "repeat": 0.9},
	"render": {"label": "Painted render", "color": Color("e3dfd4"), "pattern": "plaster", "repeat": 2.5},
	"roof_tile": {"label": "Clay roof tiles", "color": Color("6b3a2c"), "pattern": "tile", "repeat": 0.5},
	"tarmac": {"label": "Tarmac", "color": Color("45464a"), "pattern": "noise", "repeat": 0.6},
	"hedge": {"label": "Privet hedge", "color": Color("3c5a2b"), "pattern": "noise", "repeat": 0.8},
	"jungle_grass": {"label": "Lush jungle grass", "color": Color("6fb03e"), "pattern": "lush", "repeat": 2.6},
	"jungle_leaves": {"label": "Jungle leaves", "color": Color("62b548"), "pattern": "leaves", "repeat": 1.7},
	"jungle_leaves_deep": {"label": "Shaded jungle leaves", "color": Color("3a9464"), "pattern": "leaves", "repeat": 2.1},
	"jungle_cliff": {"label": "Mossy limestone cliff", "color": Color("cfc8a2"), "pattern": "strata", "repeat": 4.4},
	"temple_blocks": {"label": "Overgrown temple blocks", "color": Color("d2caa4"), "pattern": "overgrown", "repeat": 3.0},
	"temple_paving": {"label": "Overgrown temple paving", "color": Color("bdb795"), "pattern": "overgrown", "repeat": 4.2},
	"temple_glyphs": {"label": "Carved temple frieze", "color": Color("d8cda0"), "pattern": "glyphs", "repeat": 1.6},
	"temple_red": {"label": "Red stucco frieze", "color": Color("d2543a"), "pattern": "glyphs", "repeat": 1.6},
	"temple_turquoise": {"label": "Turquoise mosaic frieze", "color": Color("1f9c93"), "pattern": "glyphs", "repeat": 1.6, "roughness": 0.4},
	"jade_polished": {"label": "Polished jade", "color": Color("2f9e6c"), "pattern": "wash", "repeat": 3.0, "roughness": 0.24},
	"jade_water": {"label": "Jade pool water", "color": Color("22a08c"), "pattern": "ripples", "repeat": 4.0, "roughness": 0.12},
	"falling_water": {"label": "Falling water", "color": Color("a9e4dc"), "pattern": "falls", "repeat": 2.4, "roughness": 0.2},
	"kapok_bark": {"label": "Kapok bark", "color": Color("8d8466"), "pattern": "bark", "repeat": 2.2},
	"petal_magenta": {"label": "Magenta orchids", "color": Color("d23d8c"), "pattern": "leaves", "repeat": 0.6},
	"petal_gold": {"label": "Golden blossom", "color": Color("f0b52c"), "pattern": "leaves", "repeat": 0.6},
	"glow_jade": {"label": "Glowing jade", "color": Color("4fe0b0"), "pattern": "plain", "repeat": 1.0,
		"roughness": 0.2, "emission": Color("37e6a8"), "emission_energy": 1.8},
}

static var _weather: ImageTexture
static var _cache: Dictionary[String, StandardMaterial3D] = {}
static var _swatches: Dictionary[String, Texture2D] = {}
## Images painted ahead by [method prepare], until [method material] turns them into textures.
static var _painted: Dictionary[String, Array] = {}


static func has_material(id: String) -> bool:
	return PALETTE.has(id)


static func label(id: String) -> String:
	return str(PALETTE.get(id, {}).get("label", id))


static func ids() -> Array[String]:
	var list: Array[String] = []
	list.assign(PALETTE.keys())
	return list


## Surface relief range for pieces (property "relief"): 0 is flat, 1 the palette's normal
## depth, 3 the deepest.
const RELIEF_MAX: float = 3.0
const BASE_NORMAL_SCALE: float = 0.72


## Gets the surfaces of [param wanted] palette ids ready side by side on the worker threads: read
## from [SurfaceCache], or painted and kept there. Painting one takes a sixth of a second and a map
## uses about forty, so doing it one at a time in [method material] was most of a map's loading time.
static func prepare(wanted: Array[String]) -> void:
	var missing: Array[String] = []
	for id: String in wanted:
		if PALETTE.has(id) and not _cache.has(id) and not _painted.has(id) and not missing.has(id):
			missing.append(id)
	if missing.is_empty():
		return
	SurfaceCache.open()
	var lock := Mutex.new()
	var paint := func(index: int) -> void:
		var id := missing[index]
		var images := SurfaceCache.read(id)
		if images.size() != 3:
			var entry := PALETTE[id]
			images = _textures(id, entry["color"] as Color, str(entry["pattern"]))
			SurfaceCache.write(id, images)
		lock.lock()
		_painted[id] = images
		lock.unlock()
	WorkerThreadPool.wait_for_group_task_completion(
		WorkerThreadPool.add_group_task(paint, missing.size(), -1, true, "Map surfaces"))


## Shared material for a palette id, or null when the id is unknown. [param relief] scales the
## surface's bumps: deeper normals, and grooves (mortar, joints, plank gaps) shaded by an occlusion
## map so they stay dark in direct light. Each relief step shares the palette's textures.
static func material(id: String, relief: float = 1.0) -> StandardMaterial3D:
	var step := snappedf(clampf(relief, 0.0, RELIEF_MAX), 0.1)
	var key := id if is_equal_approx(step, 1.0) else "%s@%.1f" % [id, step]
	if _cache.has(key):
		return _cache[key]
	if not PALETTE.has(id):
		return null
	if key != id:
		var base := material(id)
		var variant := base.duplicate() as StandardMaterial3D
		_apply_relief(variant, step, str(PALETTE[id]["pattern"]))
		_cache[key] = variant
		return variant
	prepare([id] as Array[String])
	var entry := PALETTE[id]
	var made := StandardMaterial3D.new()
	made.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var textures := _painted[id]
	_painted.erase(id)
	made.albedo_texture = ImageTexture.create_from_image(textures[0] as Image)
	if str(entry["pattern"]) != "plain":
		made.normal_texture = ImageTexture.create_from_image(textures[1] as Image)
		made.ao_texture = ImageTexture.create_from_image(textures[2] as Image)
		made.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_apply_relief(made, 1.0, str(entry["pattern"]))
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	made.uv1_triplanar = true
	made.uv1_world_triplanar = true
	var scale := 1.0 / float(entry["repeat"])
	made.uv1_scale = Vector3(scale, scale, scale)
	if str(entry["pattern"]) not in ["plain", "hazard", "stripes", "woven"] and not entry.has("emission"):
		# Decouple the broad weathering from the short structural repeat.
		made.detail_enabled = true
		made.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
		made.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		made.uv2_triplanar = true
		made.uv2_world_triplanar = true
		made.uv2_scale = Vector3.ONE / (10.73 + float(hash(id) % 29) * 0.13)
		made.detail_albedo = _weather_texture()
	made.roughness = float(entry.get("roughness", 0.86))
	made.metallic = float(entry.get("metallic", 0.0))
	if entry.has("emission"):
		made.emission_enabled = true
		made.emission = entry["emission"] as Color
		made.emission_energy_multiplier = float(entry.get("emission_energy", 1.0))
	if id == "night_tower":
		var windows := Image.create(512, 512, false, Image.FORMAT_RGB8)
		windows.fill(Color("070923"))
		for row: int in 8:
			for col: int in 14:
				var n := posmod(col * 137 + row * 71 + row * col * 41, 31)
				var light := Color("171e3c")
				if n < 11:
					light = Color("ffb571") if n < 4 else Color("5a91ca")
				elif n == 15:
					light = Color("cb589a")
				windows.fill_rect(Rect2i(4 + col*36, row*64 + 12, 28, 32), light)
		windows.generate_mipmaps()
		made.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		made.emission_texture = ImageTexture.create_from_image(windows)
	_cache[id] = made
	return made


static func _apply_relief(made: StandardMaterial3D, relief: float, pattern: String) -> void:
	var bumpy := pattern != "plain" and relief > 0.0
	made.normal_enabled = bumpy
	made.normal_scale = BASE_NORMAL_SCALE * relief * (0.22 if pattern == "plaster" else 0.6)
	made.ao_enabled = bumpy
	made.ao_light_affect = clampf(0.2 * relief, 0.0, 0.6)


## A small copy of the world texture for the Inspector dropdown.
static func swatch(id: String) -> Texture2D:
	if not has_material(id):
		return null
	if not _swatches.has(id):
		var preview := material(id).albedo_texture.get_image().duplicate() as Image
		preview.resize(SWATCH_SIZE, SWATCH_SIZE, Image.INTERPOLATE_LANCZOS)
		_swatches[id] = ImageTexture.create_from_image(preview)
	return _swatches[id]


## The material a piece is drawn with: its own id, else the type default, else the dev checker.
static func for_piece(type: String, material_id: String, relief: float = 1.0) -> StandardMaterial3D:
	var id := material_id if has_material(material_id) else PieceCatalog.default_material(type)
	var made := material(id, relief)
	return made if made != null else BlockBuilder.checker_material(PieceCatalog.color(type))


## A single mipmapped stain layer shared across the palette. Broad washes and
## broken edges drift through multiple wall panels without changing mesh batches.
static func _weather_texture() -> ImageTexture:
	if _weather == null:
		SurfaceCache.open()
		var kept := SurfaceCache.read("weather")
		if kept.size() == 1:
			_weather = ImageTexture.create_from_image(kept[0])
			return _weather
		var img := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
		var wash := _tile_noise(1771, 0.043)
		var wear := _tile_noise(2789, 0.18)
		for y: int in TEXTURE_SIZE:
			for x: int in TEXTURE_SIZE:
				var i := y * TEXTURE_SIZE + x
				var value := (float(wash[i]) + 0.26 * float(wear[i])) / 255.0
				var shade := smoothstep(0.45, 0.83, value) * 0.38
				if value > 0.78:
					shade += 0.16
				img.set_pixel(x, y, Color(0.78, 0.73, 0.7, shade))
		img.generate_mipmaps()
		SurfaceCache.write("weather", [img] as Array[Image])
		_weather = ImageTexture.create_from_image(img)
	return _weather


static func _textures(id: String, base: Color, pattern: String) -> Array[Image]:
	var seed_value := hash(id)
	var coarse := _tile_noise(seed_value, 0.028)
	var fine := _tile_noise(seed_value + 1, 0.17)
	var height := PackedFloat32Array()
	height.resize(TEXTURE_SIZE * TEXTURE_SIZE)
	var albedo := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGB8)
	for y: int in TEXTURE_SIZE:
		for x: int in TEXTURE_SIZE:
			var index := y * TEXTURE_SIZE + x
			var low := float(coarse[index]) / 255.0 - 0.5
			var grain := float(fine[index]) / 255.0 - 0.5
			var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) / float(TEXTURE_SIZE)
			var relief := _surface(uv, low, grain, pattern)
			height[index] = relief.x
			var tint := base
			if pattern == "star" or pattern == "kilim":
				var cloth := pattern == "kilim"
				var p := ((uv * Vector2(4, 3 if cloth else 4)).posmod(1.0) - Vector2.ONE * 0.5).abs()
				var diamond := p.x + p.y
				var radius := diamond if cloth else minf(maxf(p.x, p.y), diamond * 0.7071)
				if radius < 0.105 or absf(radius - 0.31) < 0.035 or radius > 0.54:
					tint = Color("e7c283") if cloth else Color("e7dab3")
				elif radius < 0.185:
					tint = Color("542b38") if cloth else Color("248e89")
			elif pattern == "wash":
				var patch := smoothstep(-0.08, 0.12, low + grain * 0.15)
				tint = base.lerp(Color("dcc59e"), 0.32 * patch)
			elif pattern == "peeling":
				tint = base.lerp(Color("c4aa84"), smoothstep(0.12, 0.145, low + 0.4 * grain))
			elif pattern == "terrazzo":
				var chip := _cells(uv, 24.0)
				if chip.x < 0.29:
					tint = base.lerp(Color("dfcaab") if chip.z > 0.52 else Color("3e3836"), 0.72)
			elif pattern == "brick":
				var course := floorf(uv.y * 4.0)
				var block := floorf(uv.x * 2.0 + fposmod(course * 0.5, 1.0))
				tint = base.darkened(0.14 * _cell_hash(Vector2(fposmod(block, 2.0), course), 2.7))
			elif pattern == "planks":
				tint = base.darkened(0.15 * _cell_hash(Vector2(floorf(uv.x * 4.0), 1.0), 1.7))
			elif pattern == "stripes" and fposmod(uv.x * 4.0, 1.0) < 0.36:
				tint = Color("954437")
			elif pattern == "hazard" and fposmod((uv.x + uv.y) * 2.0, 1.0) < 0.5:
				tint = Color("1d1d1f")
			elif pattern == "grass":
				# Bare, trodden earth shows through in patches.
				tint = base.lerp(Color("6a5640"), smoothstep(0.05, 0.3, low))
			elif pattern == "lush":
				# Sunny and shaded tufts, with small flowers here and there.
				tint = base.lerp(Color("9cc040"), smoothstep(0.0, 0.32, low)).lerp(Color("3f8a3a"), smoothstep(0.04, 0.34, -low) * 0.8)
				var flower := _cells(uv, 18.0)
				if flower.x < 0.13 and flower.z > 0.9:
					tint = Color("f6f0c8") if flower.z > 0.95 else Color("f0a6cc")
			elif pattern == "leaves":
				var leaf := _cells(uv, 11.0)
				tint = base.lightened(0.24 * leaf.z).lerp(base.darkened(0.3), 1.0 - smoothstep(0.02, 0.3, leaf.y - leaf.x))
			elif pattern == "strata" or pattern == "overgrown":
				var damp := smoothstep(-0.02, 0.2, low + grain * 0.3)
				tint = base.lerp(Color("82ad4c"), damp * (0.85 if pattern == "strata" else 0.75))
			elif pattern == "glyphs":
				tint = base.lerp(Color("d9cda0"), 0.55 * smoothstep(0.1, 0.2, low + grain * 0.4)) if relief.x > 0.1 else base.darkened(0.2)
			elif pattern == "ripples":
				tint = base.lerp(Color("8fe6c8"), smoothstep(0.05, 0.12, relief.x) * 0.55).lerp(Color("0f6f70"), smoothstep(0.0, 0.3, -low) * 0.6)
			elif pattern == "falls":
				tint = base.lerp(Color("ffffff"), smoothstep(-0.03, 0.1, relief.x))
			elif pattern == "bark":
				tint = base.lerp(Color("5f8a3c"), 0.6 * smoothstep(0.08, 0.26, low))
			elif pattern == "dirt" or pattern == "gravel":
				# Stones in the dirt and individual pebbles vary in colour.
				tint = base.lerp(Color("8f8a80"), _cells(uv, 14.0 if pattern == "dirt" else 16.0).z * (0.4 if pattern == "dirt" else 0.3) * clampf(relief.x * 4.0, 0.0, 1.0))
			# Bake broken diagonal pen strokes into the darker colour bands. Mipmaps
			# soften the marks at range without a fragment shader or another sampler.
			var shade := snappedf(clampf(relief.y, -0.55, 0.22), 0.075)
			if pattern == "plaster":
				shade = snappedf(low * 0.125 + grain * 0.028, 0.04)
				if low + grain * 0.23 < -0.23:
					shade -= 0.055
			if shade < -0.05 and grain < 0.08 and (x + y + roundi(low * 6.0)) % 16 == 0:
				shade -= 0.13
			if shade < -0.23:
				shade = maxf(-0.83, shade * 1.65)
			var pixel := tint.lightened(shade) if shade >= 0.0 else tint.darkened(-shade)
			albedo.set_pixel(x, y, pixel)
	albedo.generate_mipmaps()
	return [albedo, _normal_map(height), _occlusion_map(height)]


## Occlusion from relief: the lowest parts of the surface (grooves) are darkest.
static func _occlusion_map(height: PackedFloat32Array) -> Image:
	var low := INF
	var high := -INF
	for value: float in height:
		low = minf(low, value)
		high = maxf(high, value)
	var span := maxf(high - low, 0.0001)
	var image := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGB8)
	for y: int in TEXTURE_SIZE:
		for x: int in TEXTURE_SIZE:
			var lit := 0.35 + 0.65 * pow((height[y * TEXTURE_SIZE + x] - low) / span, 0.6)
			image.set_pixel(x, y, Color(lit, lit, lit))
	image.generate_mipmaps()
	return image


static func _tile_noise(seed_value: int, frequency: float) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency * 128.0 / TEXTURE_SIZE
	noise.fractal_octaves = 3
	var tile := noise.get_seamless_image(TEXTURE_SIZE, TEXTURE_SIZE, false, false, 0.18)
	tile.convert(Image.FORMAT_L8)
	return tile.get_data()


## Returns physical relief and an independent brightness adjustment.
static func _surface(uv: Vector2, low: float, grain: float, pattern: String) -> Vector2:
	match pattern:
		"brick", "tile", "cobbles", "setts", "flags":
			return _masonry(uv, low, grain, pattern)
		"star":
			var p := (uv * 4.0).posmod(1.0) - Vector2.ONE * 0.5
			var edge := maxf(absf(p.x), absf(p.y))
			var star := minf(edge, (absf(p.x) + absf(p.y)) * 0.7071)
			var bevel := 1.0 - smoothstep(0.46, 0.5, edge)
			return Vector2(bevel * 0.1 + 0.025 * cos(star * 36.0), (bevel - 1.0) * 0.32 + low * 0.15)
		"kilim":
			var p := ((uv * Vector2(4, 3)).posmod(1.0) - Vector2.ONE * 0.5).abs()
			return Vector2(grain * 0.05, grain * 0.09 - 0.2 * smoothstep(0.45, 0.49, p.x + p.y))
		"flint":
			var cell := _cells(uv, 7.0)
			var bevel := smoothstep(0.01, 0.16, cell.y - cell.x + grain * 0.12)
			return Vector2(bevel * 0.25, (1.0 - bevel) * 0.22 + low * 0.2 + (cell.z - 0.5) * 0.32)
		"subway":
			var row := floorf(uv.y * 8.0)
			var p := (Vector2(uv.x * 3.0 + row * 0.5, uv.y * 8.0).posmod(1.0) - Vector2.ONE * 0.5).abs()
			var bevel := 1.0 - smoothstep(0.398, 0.49, maxf(p.x, p.y))
			return Vector2(bevel * 0.13, (1.0 - bevel) * 0.2 + low * 0.23 + grain * 0.04)
		"dash":
			var pebble := smoothstep(0.06, 0.15, grain)
			return Vector2(pebble * 0.065 + low * 0.04, low * 0.11 - pebble * 0.14 + grain * 0.12)
		"lap", "louver":
			var metal := pattern == "louver"
			var course := fposmod(uv.y * (12.0 if metal else 7.0), 1.0)
			var edge := smoothstep(0.0, 0.16, course)
			return Vector2(course * 0.15, (edge - 1.0) * 0.43 + course * 0.1 + (0.04 if metal else 0.22) * low)
		"standing":
			var fold := smoothstep(0.405, 0.47, absf(fposmod(uv.x * 5.0, 1.0) - 0.5))
			return Vector2(fold * 0.24, fold * -0.21 + grain * 0.06 + low * 0.18)
		"rivets":
			var p := (uv.posmod(1.0) - Vector2.ONE * 0.5).abs()
			var bolt := 1.0 - smoothstep(0.015, 0.034, (p - Vector2.ONE * 0.435).length())
			var rim := smoothstep(0.476, 0.5, maxf(p.x,p.y))
			return Vector2(bolt * 0.23 - rim * 0.12, bolt * 0.19 - rim * 0.34 + grain * 0.06 + low * 0.12)
		"wash":
			var stroke := sin(TAU * (uv.y * 15.0 + 0.4 * low + 0.12 * grain))
			return Vector2(low * 0.05 + grain * 0.03, low * 0.13 + stroke * 0.024 + grain * 0.045)
		"ashlar":
			var row := floorf(uv.y * 5.0)
			var course := uv.x * 3.0 + _cell_hash(Vector2(row, 0.0), 3.2)
			var dist := Vector2(fposmod(course, 1.0), fposmod(uv.y * 5.0, 1.0))
			dist = dist.min(Vector2.ONE - dist)
			var bevel := smoothstep(0.012, 0.085, minf(dist.x, dist.y) + grain * 0.05)
			var stone := _cell_hash(Vector2(fposmod(floorf(course), 3.0), row), 2.2)
			return Vector2(bevel * 0.2 + low * 0.05, (bevel - 1.0) * 0.32 + (stone - 0.5) * 0.14 + low * 0.16)
		"peeling":
			var chip := smoothstep(0.1, 0.15, low + 0.4 * grain)
			return Vector2(0.09 * (1.0 - chip) + 0.02 * grain, low * 0.18 - 0.8 * chip * (1.0 - chip))
		"corrugated":
			var rib := smoothstep(-0.6, 0.6, sin(TAU * uv.x * 9.0))
			var rust := smoothstep(0.15, 0.29, low + grain * 0.25)
			return Vector2(0.16 * rib, (rib - 0.5) * 0.18 - rust * 0.21 + grain * 0.06)
		"terrazzo":
			return Vector2(grain * 0.025, grain * 0.1 + low * 0.07)
		"cracks":
			var cell := _cells(uv, 6.0)
			var gap := smoothstep(0.015, 0.08, cell.y - cell.x + grain * 0.05)
			return Vector2(gap * 0.18 + low * 0.04, (gap - 1.0) * 0.48 + (cell.z - 0.5) * 0.17 + grain * 0.14)
		"gravel":
			# Packed rounded pebbles: each Voronoi cell is a stone, domed toward its centre.
			var cell := _cells(uv, 16.0)
			var dome := smoothstep(0.0, 0.45, cell.y - cell.x)
			return Vector2(dome * 0.16 + grain * 0.05, (dome - 1.0) * 0.2 + grain * 0.16 + (cell.z - 0.5) * 0.26 + low * 0.12)
		"dirt":
			# Uneven earth with ruts, damp patches and the odd embedded stone.
			var stones := _cells(uv, 14.0)
			var stone := smoothstep(0.1, 0.3, stones.y - stones.x) * (1.0 if stones.z > 0.88 else 0.0)
			var rut := sin(TAU * (uv.x * 2.0 + low * 0.9)) * 0.5
			return Vector2(low * 0.2 + grain * 0.12 + rut * 0.04 + stone * 0.14,
				low * 0.32 + grain * 0.2 - smoothstep(0.1, 0.3, -low) * 0.18 + stone * 0.08)
		"lush":
			var tuft := _cells(uv, 13.0)
			var blade := sin(TAU * (uv.x * 58.0 + grain * 3.0)) * sin(TAU * (uv.y * 37.0 + low * 4.0))
			return Vector2(0.12 * (1.0 - tuft.x) + blade * 0.05 + low * 0.1, blade * 0.1 + (0.45 - tuft.x) * 0.22 + grain * 0.18)
		"leaves":
			var leaf := _cells(uv, 11.0)
			var body := smoothstep(0.02, 0.4, leaf.y - leaf.x)
			return Vector2(body * 0.26 + leaf.z * 0.1, (body - 1.0) * 0.18 + (leaf.z - 0.5) * 0.24)
		"strata":
			# Weathered beds of stone with upright cracks.
			var bed := fposmod(uv.y * 5.0 + low * 0.5, 1.0)
			var ledge := smoothstep(0.0, 0.16, bed) * (1.0 - 0.45 * smoothstep(0.7, 1.0, bed))
			var joints := _cells(uv, 5.0)
			var crack := smoothstep(0.02, 0.07, joints.y - joints.x)
			return Vector2(ledge * 0.2 + crack * 0.06 + grain * 0.1, (ledge - 1.0) * 0.17 + (crack - 1.0) * 0.07 + grain * 0.14)
		"overgrown":
			var stones := _masonry(uv, low, grain, "ashlar")
			var moss := smoothstep(0.02, 0.24, low + grain * 0.3)
			stones.y *= 0.55
			return stones.lerp(Vector2(0.22 + grain * 0.12, grain * 0.2), moss * 0.7)
		"glyphs":
			# Square spirals and dots in raised frames, two by two to a tile.
			var cell := Vector2(fposmod(uv.x * 2.0, 1.0), fposmod(uv.y * 2.0, 1.0)) - Vector2(0.5, 0.5)
			if (int(uv.x * 2.0) + int(uv.y * 2.0)) % 2 == 1:
				cell.x = -cell.x
			var ring := maxf(absf(cell.x), absf(cell.y))
			var turn := fposmod(ring * 8.0 + (0.5 if cell.x > 0.0 and absf(cell.y) < cell.x else 0.0), 1.0)
			var line := smoothstep(0.32, 0.44, absf(turn - 0.5) * 2.0)
			if ring < 0.07:
				line = 1.0
			if ring > 0.46:
				line = 0.0
			return Vector2(line * 0.24 + grain * 0.04, (line - 1.0) * 0.06 + low * 0.14 + grain * 0.1)
		"ripples":
			var wave := sin(TAU * (uv.y * 5.0 + low * 1.8 + 0.3 * sin(TAU * uv.x * 2.0))) * sin(TAU * (uv.x * 4.0 + low * 1.6))
			return Vector2(wave * 0.13, wave * 0.05)
		"falls":
			var streak := sin(TAU * (uv.x * 9.0 + low * 0.7)) * 0.5 + sin(TAU * (uv.x * 23.0 + low * 1.1)) * 0.3
			return Vector2(streak * 0.12 + grain * 0.1, streak * 0.08)
		"bark":
			var ridge := absf(sin(TAU * (uv.x * 5.0 + low * 0.5 + 0.04 * sin(TAU * uv.y * 3.0))))
			return Vector2(ridge * 0.22 + grain * 0.07, (ridge - 0.8) * 0.3 + grain * 0.12)
		"grass":
			var blades := sin(TAU * (uv.x * 46.0 + grain * 2.6)) * sin(TAU * (uv.y * 31.0 + low * 3.0))
			return Vector2(blades * 0.05 + grain * 0.08 + low * 0.1, blades * 0.12 + grain * 0.22 + low * 0.16)
		"planks":
			var groove := smoothstep(0.015, 0.055, absf(fposmod(uv.x * 4.0 + 0.5, 1.0) - 0.5))
			var fibre := sin(TAU * (uv.x * 38.0 + sin(TAU * uv.y * 2.0) * 0.22 + low * 1.2))
			return Vector2(groove * 0.22 + fibre * 0.025 + grain * 0.06,
				(groove - 1.0) * 0.37 + fibre * 0.065 + low * 0.21 + grain * 0.1)
		"woven", "stripes":
			var threads := sin(TAU * uv.x * 24.0) * sin(TAU * uv.y * 24.0)
			return Vector2(threads * 0.025 + low * 0.04, threads * 0.055 + low * 0.18 + grain * 0.1)
		"panel":
			var seam := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
			var bevel := smoothstep(0.012, 0.038, seam)
			var corner := Vector2(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
			var rivet := 1.0 - smoothstep(0.015, 0.023, corner.distance_to(Vector2(0.072, 0.072)))
			return Vector2(bevel * 0.18 + rivet * 0.1 + grain * 0.045,
				(bevel - 1.0) * 0.33 + rivet * 0.1 + low * 0.18 + grain * 0.09)
		"dunes":
			var ripples := sin(TAU * (uv.y * 8.0 + sin(TAU * uv.x * 2.0) * 0.24 + low * 0.65))
			return Vector2(ripples * 0.045 + grain * 0.048, ripples * 0.04 + low * 0.15 + grain * 0.11)
		"plaster", "stone":
			var pits := smoothstep(0.14, 0.42, -grain)
			return Vector2(low * 0.13 + grain * 0.11 - pits * 0.07, low * 0.21 + grain * 0.17 - pits * 0.15)
		"clay":
			var tooling := sin(TAU * (uv.y * 19.0 + low * 0.4))
			return Vector2(tooling * 0.018 + grain * 0.065, low * 0.23 + grain * 0.1 + tooling * 0.03)
		"metal":
			return Vector2(low * 0.12 + grain * 0.08, low * 0.23 + grain * 0.14)
		"grating":
			# A square grid of bars over dark gaps.
			var bars := Vector2(fposmod(uv.x * 8.0, 1.0), fposmod(uv.y * 8.0, 1.0))
			var bar := maxf(1.0 - smoothstep(0.12, 0.2, bars.x), 1.0 - smoothstep(0.12, 0.2, bars.y))
			return Vector2(bar * 0.3 + grain * 0.03, (bar - 1.0) * 0.45 + low * 0.12)
		"hazard":
			return Vector2(low * 0.06 + grain * 0.05, low * 0.16 + grain * 0.1)
		"plain":
			return Vector2.ZERO
	return Vector2(low * 0.12 + grain * 0.09, low * 0.18 + grain * 0.16)


static func _masonry(uv: Vector2, low: float, grain: float, pattern: String) -> Vector2:
	var rows: float = {"tile": 3.0, "setts": 8.0, "flags": 2.0}.get(pattern, 4.0)
	var columns: float = {"brick": 2.0, "setts": 5.0, "flags": 3.0}.get(pattern, rows)
	var row := int(floorf(uv.y * rows))
	var offset := 0.5 if pattern != "tile" and row % 2 != 0 else 0.0
	if pattern == "flags":
		offset = 0.37 if row % 2 != 0 else 0.0
	elif pattern == "setts":
		# Hand-laid courses: each row's joints land somewhere new.
		offset = fposmod(float(row) * 0.618 + 0.13, 1.0)
	var cell := Vector2(fposmod(uv.x * columns + offset, 1.0), fposmod(uv.y * rows, 1.0))
	var edges := cell.min(Vector2.ONE - cell)
	var approach := minf(edges.x, edges.y)
	if pattern == "cobbles":
		var round_corner := (Vector2(0.14, 0.14) - edges).max(Vector2.ZERO).length()
		approach = minf(approach, 0.14 - round_corner)
	var bevel := smoothstep(0.025, 0.1, approach + grain * 0.04)
	if pattern == "setts":
		# Small split-granite blocks: domed, each a little darker or lighter than its neighbours.
		var cell_id := Vector2(floorf(uv.x * columns + offset), floorf(uv.y * rows))
		var shade := fposmod(sin(cell_id.dot(Vector2(12.9898, 78.233))) * 43758.5453, 1.0) - 0.5
		bevel = smoothstep(0.03, 0.22, approach + grain * 0.08)
		return Vector2(bevel * 0.24 + grain * 0.08, (bevel - 1.0) * 0.22 + grain * 0.16 + shade * 0.1 + low * 0.24)
	return Vector2(bevel * 0.25 + grain * 0.06 + low * 0.04,
		(bevel - 1.0) * 0.37 + grain * 0.13 + low * 0.26)


## Tiling Voronoi cells over [param uv] with [param count] cells per side: x = distance to the
## nearest feature point, y = to the second nearest (in cell units), z = a per-cell random value.
static func _cells(uv: Vector2, count: float) -> Vector3:
	var scaled := uv * count
	var home := scaled.floor()
	var first := 9.0
	var second := 9.0
	var value := 0.0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell := home + Vector2(dx, dy)
			var wrapped := Vector2(fposmod(cell.x, count), fposmod(cell.y, count))
			var jitter := Vector2(_cell_hash(wrapped, 1.7), _cell_hash(wrapped, 9.1))
			var distance := scaled.distance_to(cell + Vector2(0.15, 0.15) + jitter * 0.7)
			if distance < first:
				second = first
				first = distance
				value = _cell_hash(wrapped, 4.3)
			elif distance < second:
				second = distance
	return Vector3(first, second, value)


static func _cell_hash(cell: Vector2, salt: float) -> float:
	return fposmod(sin(cell.dot(Vector2(127.1, 311.7)) + salt * 74.7) * 43758.5453, 1.0)


## Sample across the wrapped edges so normal-map gradients also tile.
static func _normal_map(height: PackedFloat32Array) -> Image:
	var image := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGB8)
	for y: int in TEXTURE_SIZE:
		var above := posmod(y - 1, TEXTURE_SIZE) * TEXTURE_SIZE
		var below := posmod(y + 1, TEXTURE_SIZE) * TEXTURE_SIZE
		var row := y * TEXTURE_SIZE
		for x: int in TEXTURE_SIZE:
			var left := row + posmod(x - 1, TEXTURE_SIZE)
			var right := row + posmod(x + 1, TEXTURE_SIZE)
			var normal := Vector3(
				(height[left] - height[right]) * 2.4,
				(height[below + x] - height[above + x]) * 2.4, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5))
	image.generate_mipmaps(true)
	return image
