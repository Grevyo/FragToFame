class_name PieceCatalog
extends RefCounted
## Piece types understood by the map builder. Official and community maps use the same catalog.
##
## kind:
##   "block"     solid box              "ramp"   solid wedge rising toward local -Z
##   "stairs"    visual steps rising toward local -Z, walked on via a matching wedge collider
##   "compound"  several solid parts (see PieceShapes); every visible part has an equal collider,
##               except in "soft" pieces (ferns, grass, vines), which players and bullets pass through
##   "marker"    gameplay point (spawns, training targets) — invisible as geometry in matches;
##               the FPS runtime spawns its own entities (e.g. target dummies) from them
##   "zone"      gameplay volume (bombsite, buy zone, callout area) — non-solid
##   "light"     placeable light source — non-solid (no fixture; use a lamp fixture to show one)
##   "anchor"    tactical anchor point with a stable ID (plant, default, utility)
##   "hint"      optional AI hint point (cover, hold, angle)
##
## All pieces use a bottom-centre origin: position is the centre of the piece's footprint at
## floor level. Rotation is yaw around Y in degrees (any angle; the editor snaps it).
##
## "walkable" marks floor-like pieces. MapAnalysis only reports unreachable navigation islands
## that rest on walkable pieces, so roofs, crate tops and wall tops are not "playable floor".
## "material" is the default MapMaterials id ("" = the development checker in "color").

const TYPES: Dictionary[String, Dictionary] = {
	# --- Structure -------------------------------------------------------------------------------
	"floor": {"label": "Floor", "kind": "block", "size": Vector3(4, 0.2, 4), "color": Color("3a4049"), "resizable": true, "group": "Structure", "walkable": true},
	"floor_sand": {"label": "Sand ground", "kind": "block", "size": Vector3(8, 0.2, 8), "color": Color("c9a66b"), "resizable": true, "group": "Structure", "walkable": true, "material": "sand"},
	"floor_paved": {"label": "Paved floor", "kind": "block", "size": Vector3(4, 0.2, 4), "color": Color("9c8f7c"), "resizable": true, "group": "Structure", "walkable": true, "material": "stone_paving"},
	"floor_tile": {"label": "Tiled floor", "kind": "block", "size": Vector3(4, 0.2, 4), "color": Color("b5683f"), "resizable": true, "group": "Structure", "walkable": true, "material": "tile_terracotta"},
	"floor_planks": {"label": "Plank floor", "kind": "block", "size": Vector3(4, 0.2, 4), "color": Color("8a6a46"), "resizable": true, "group": "Structure", "walkable": true, "material": "planks"},
	"platform": {"label": "Platform", "kind": "block", "size": Vector3(4, 1.5, 4), "color": Color("a58a66"), "resizable": true, "group": "Structure", "walkable": true, "material": "sandstone"},
	"ledge": {"label": "Ledge", "kind": "block", "size": Vector3(4, 0.3, 1.4), "color": Color("a58a66"), "resizable": true, "group": "Structure", "walkable": true, "material": "sandstone"},
	"roof": {"label": "Roof slab", "kind": "block", "size": Vector3(4, 0.3, 4), "color": Color("8c7458"), "resizable": true, "group": "Structure", "material": "mud_brick"},
	"building": {"label": "Building mass", "kind": "block", "size": Vector3(8, 5, 8), "color": Color("c8a878"), "resizable": true, "group": "Structure", "material": "adobe"},
	"wall": {"label": "Wall", "kind": "block", "size": Vector3(4, 3, 0.3), "color": Color("5b6370"), "resizable": true, "group": "Structure"},
	"wall_adobe": {"label": "Adobe wall", "kind": "block", "size": Vector3(4, 3, 0.4), "color": Color("c8a878"), "resizable": true, "group": "Structure", "material": "adobe"},
	"wall_plaster": {"label": "Plaster wall", "kind": "block", "size": Vector3(4, 3, 0.3), "color": Color("e4dccb"), "resizable": true, "group": "Structure", "material": "plaster_white"},
	"wall_stone": {"label": "Stone wall", "kind": "block", "size": Vector3(4, 3, 0.5), "color": Color("a58a66"), "resizable": true, "group": "Structure", "material": "sandstone"},
	"wall_half": {"label": "Half wall", "kind": "block", "size": Vector3(4, 1.1, 0.3), "color": Color("c8a878"), "resizable": true, "group": "Structure", "material": "adobe"},
	"wall_parapet": {"label": "Parapet wall", "kind": "compound", "size": Vector3(4, 1.4, 0.4), "color": Color("a58a66"), "resizable": true, "group": "Structure", "material": "sandstone"},
	"block": {"label": "Block", "kind": "block", "size": Vector3(2, 2, 2), "color": Color("6b7480"), "resizable": true, "group": "Structure"},
	"pillar": {"label": "Pillar", "kind": "block", "size": Vector3(0.8, 3, 0.8), "color": Color("5b6370"), "resizable": true, "group": "Structure"},
	"column": {"label": "Round column", "kind": "compound", "size": Vector3(0.8, 3.5, 0.8), "color": Color("a58a66"), "resizable": true, "group": "Structure", "material": "sandstone"},
	"wall_battlement": {"label": "Battlement wall", "kind": "compound", "size": Vector3(6, 4, 0.8), "color": Color("8f8a7e"), "resizable": true, "group": "Structure", "material": "granite_blocks"},
	"tower_round": {"label": "Round tower", "kind": "compound", "size": Vector3(5, 9, 5), "color": Color("8f8a7e"), "resizable": true, "group": "Structure", "material": "granite_blocks"},
	"catwalk": {"label": "Catwalk", "kind": "compound", "size": Vector3(2, 1.2, 6), "color": Color("4b5057"), "resizable": true, "group": "Structure", "walkable": true, "material": "steel_grating"},
	"railing": {"label": "Railing", "kind": "compound", "size": Vector3(4, 1.05, 0.08), "color": Color("33363a"), "resizable": true, "group": "Structure", "material": "metal_dark"},
	"drawn_surface": {"label": "Drawn surface", "kind": "surface", "size": Vector3.ONE, "color": Color("a58a66"), "resizable": true, "group": "", "walkable": true},
	"mesh_brush": {"label": "Mesh brush", "kind": "surface", "size": Vector3.ONE, "color": Color("a58a66"), "resizable": true, "group": ""},
	# --- Openings --------------------------------------------------------------------------------
	"doorway": {"label": "Doorway", "kind": "compound", "size": Vector3(3, 3, 0.4), "color": Color("c8a878"), "resizable": true, "group": "Openings", "material": "adobe"},
	"double_door": {"label": "Double doors (open)", "kind": "compound", "size": Vector3(4, 3, 0.4), "color": Color("c8a878"), "resizable": true, "group": "Openings", "material": "adobe"},
	"arch": {"label": "Arch", "kind": "compound", "size": Vector3(4, 4, 0.6), "color": Color("a58a66"), "resizable": true, "group": "Openings", "material": "sandstone"},
	"wall_window": {"label": "Window wall", "kind": "compound", "size": Vector3(4, 3, 0.4), "color": Color("c8a878"), "resizable": true, "group": "Openings", "material": "adobe"},
	"gate_portcullis": {"label": "Gate with raised portcullis", "kind": "compound", "size": Vector3(6, 6, 1.6), "color": Color("8f8a7e"), "resizable": true, "group": "Openings", "material": "granite_blocks"},
	# --- Slopes ----------------------------------------------------------------------------------
	"ramp": {"label": "Ramp", "kind": "ramp", "size": Vector3(3, 1.5, 5), "color": Color("b8542a"), "resizable": true, "group": "Slopes", "walkable": true},
	"ramp_earth": {"label": "Earth ramp", "kind": "ramp", "size": Vector3(4, 1.5, 6), "color": Color("b08a58"), "resizable": true, "group": "Slopes", "walkable": true, "material": "packed_earth"},
	"stairs": {"label": "Stairs", "kind": "stairs", "size": Vector3(2, 1.5, 3), "color": Color("b8542a"), "resizable": true, "group": "Slopes", "walkable": true},
	"ground_mounds": {"label": "Uneven ground (mounds)", "kind": "surface", "size": Vector3(8, 0.6, 8), "color": Color("7a6248"), "resizable": true, "group": "Slopes", "walkable": true, "material": "dirt"},
	"stairs_stone": {"label": "Stone stairs", "kind": "stairs", "size": Vector3(3, 1.5, 4), "color": Color("a58a66"), "resizable": true, "group": "Slopes", "walkable": true, "material": "sandstone"},
	# --- Props -----------------------------------------------------------------------------------
	"crate": {"label": "Crate", "kind": "block", "size": Vector3(1.2, 1.2, 1.2), "color": Color("8a6a46"), "resizable": true, "group": "Props"},
	"crate_large": {"label": "Large crate", "kind": "block", "size": Vector3(2, 2, 2), "color": Color("8a6a46"), "resizable": true, "group": "Props"},
	"crate_long": {"label": "Long crate", "kind": "block", "size": Vector3(2.4, 1.0, 1.0), "color": Color("8a6a46"), "resizable": true, "group": "Props", "material": "planks"},
	"crate_stack": {"label": "Crate stack", "kind": "compound", "size": Vector3(2.4, 2.4, 1.2), "color": Color("8a6a46"), "resizable": true, "group": "Props", "material": "planks"},
	"barrel": {"label": "Barrel", "kind": "compound", "size": Vector3(0.7, 1.0, 0.7), "color": Color("7c4a32"), "resizable": true, "group": "Props", "material": "metal_rust"},
	"barrel_cluster": {"label": "Barrel cluster", "kind": "compound", "size": Vector3(1.5, 1.0, 1.4), "color": Color("7c4a32"), "resizable": true, "group": "Props", "material": "metal_rust"},
	"well": {"label": "Cistern well", "kind": "compound", "size": Vector3(3, 1.0, 3), "color": Color("a58a66"), "resizable": true, "group": "Props", "material": "sandstone"},
	"kiln": {"label": "Kiln", "kind": "compound", "size": Vector3(2.4, 2.6, 2.4), "color": Color("9a5a3c"), "resizable": true, "group": "Props", "material": "mud_brick"},
	"awning": {"label": "Awning", "kind": "compound", "size": Vector3(3, 2.8, 2), "color": Color("b84a3a"), "resizable": true, "group": "Props", "material": "cloth_red"},
	"pottery_jar": {"label": "Lidded pottery jar", "kind": "compound", "size": Vector3(0.8, 0.94, 0.8),
		"color": Color("a85035"), "resizable": true, "group": "Props", "material": "fired_clay"},
	"coopered_barrel": {"label": "Hooped timber barrel", "kind": "compound", "size": Vector3(0.82, 1.03, 0.82),
		"color": Color("836549"), "resizable": true, "group": "Props", "material": "weathered_wood"},
	"braced_crate": {"label": "Braced shipping crate", "kind": "compound", "size": Vector3(1.45, 1.1, 1.15),
		"color": Color("836549"), "resizable": true, "group": "Props", "material": "weathered_wood"},
	"stone_bench": {"label": "Stone workbench", "kind": "compound", "size": Vector3(1.7, 0.95, 0.74),
		"color": Color("bdb69f"), "resizable": true, "group": "Props", "material": "limestone"},
	"market_shelf": {"label": "Market shelf", "kind": "compound", "size": Vector3(1.45, 1.85, 0.52),
		"color": Color("836549"), "resizable": true, "group": "Props", "material": "weathered_wood"},
	"quay_fence": {"label": "Iron paling fence", "kind": "compound", "size": Vector3(5, 2.3, 0.18),
		"color": Color("404749"), "resizable": true, "group": "Structure", "material": "metal_dark"},
	"freight_gate": {"label": "Closed freight gate", "kind": "compound", "size": Vector3(6, 3.5, 0.36),
		"color": Color("65756d"), "resizable": true, "group": "Openings", "material": "metal_painted"},
	"shutter_panel": {"label": "Louvred shutter", "kind": "compound", "size": Vector3(3, 2, 0.28),
		"color": Color("836549"), "resizable": true, "group": "Openings", "material": "weathered_wood"},
	"window": {"label": "Window (framed, glazed)", "kind": "compound", "size": Vector3(1.2, 1.6, 0.3),
		"color": Color("4f3a28"), "resizable": true, "group": "Openings", "material": "wood_dark"},
	"door": {"label": "Door (closed, framed)", "kind": "compound", "size": Vector3(1.2, 2.4, 0.3),
		"color": Color("4f3a28"), "resizable": true, "group": "Openings", "material": "wood_dark"},
	"coping_stones": {"label": "Coping stones (uneven)", "kind": "compound", "size": Vector3(4, 0.24, 0.84),
		"color": Color("bdb69f"), "resizable": true, "group": "Structure", "material": "limestone"},
	"wall_pier": {"label": "Wall pier", "kind": "compound", "size": Vector3(0.9, 3.6, 0.9),
		"color": Color("9a6a48"), "resizable": true, "group": "Structure", "material": "mud_brick"},
	"enamel_sign": {"label": "Lettered enamel sign", "kind": "block", "size": Vector3(3, 0.65, 0.08),
		"color": Color("33363a"), "resizable": true, "group": "Props", "material": "metal_dark"},
	"quay_clock": {"label": "Brass tide clock", "kind": "compound", "size": Vector3(1.26, 1.26, 0.3),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "brass"},
	"estate_porch": {"label": "Council porch hood", "kind": "compound", "size": Vector3(1.72, 0.38, 0.81),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "estate_pine"},
	"keep_standard": {"label": "Keep pennant", "kind": "compound", "size": Vector3(1.24, 1.78, 0.17),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "keep_banner"},
	"kiln_shelf": {"label": "Glazed pot display", "kind": "compound", "size": Vector3(1.64, 0.78, 0.44),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "keep_oak"},
	"deck_fan": {"label": "Axial extractor", "kind": "compound", "size": Vector3(1.44, 1.44, 0.38),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "deck_alloy"},
	"dyer_rack": {"label": "Dyers hanging rugs", "kind": "compound", "size": Vector3(1.78, 1.68, 0.22),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "dyer_ruby"},
	"rail_relay": {"label": "Track relay cabinet", "kind": "compound", "size": Vector3(1.46, 1.33, 0.37),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "rail_safety"},
	"quay_shutter": {"label": "Customs counter shutter", "kind": "compound", "size": Vector3(2.5, 2.05, 0.34),
		"color": Color("997456"), "resizable": false, "group": "Props", "material": "quay_glaze"},
	"transit_scope": {"label": "Transit telescope", "kind": "compound", "size": Vector3(2.6, 3.6, 5),
		"color": Color("a58348"), "resizable": true, "group": "Props", "material": "brass"},
	"signal_ball": {"label": "Observatory time ball", "kind": "compound", "size": Vector3(3, 7, 3),
		"color": Color("b84a3a"), "resizable": true, "group": "Props", "material": "cloth_red"},
	"stone_trough": {"label": "Stone trough", "kind": "compound", "size": Vector3(1.9, 0.65, 0.86),
		"color": Color("bdb69f"), "resizable": true, "group": "Props", "material": "limestone"},
	"pipe_run": {"label": "Pipe run", "kind": "compound", "size": Vector3(6, 0.7, 0.7), "color": Color("6f7a52"), "resizable": true, "group": "Props", "material": "metal_painted"},
	"storage_tank": {"label": "Storage tank", "kind": "compound", "size": Vector3(4, 6, 4), "color": Color("8f8d86"), "resizable": true, "group": "Props", "material": "metal_painted"},
	"tree": {"label": "Tree", "kind": "compound", "size": Vector3(4, 7, 4), "color": Color("4f6b3a"), "resizable": true, "group": "Props", "material": "foliage"},
	"kapok_tree": {"label": "Kapok tree with root fins", "kind": "compound", "size": Vector3(9, 14, 9), "color": Color("3f8f3c"), "resizable": true, "group": "Props", "material": "jungle_leaves"},
	"fallen_trunk": {"label": "Fallen trunk (bridge)", "kind": "compound", "size": Vector3(2.4, 2.2, 10), "color": Color("7d6a50"), "resizable": true, "group": "Props", "walkable": true, "material": "kapok_bark"},
	"jungle_palm": {"label": "Jungle palm", "kind": "compound", "size": Vector3(4, 6, 4), "color": Color("3f8f3c"), "resizable": true, "group": "Props", "material": "jungle_leaves"},
	"fern": {"label": "Fern", "kind": "compound", "size": Vector3(1.4, 0.8, 1.4), "color": Color("3f8f3c"), "resizable": true, "group": "Props", "material": "jungle_leaves", "soft": true},
	"grass_tuft": {"label": "Tuft of tall grass", "kind": "compound", "size": Vector3(1.0, 0.6, 1.0), "color": Color("6fb03e"), "resizable": true, "group": "Props", "material": "jungle_grass", "soft": true},
	"vine_curtain": {"label": "Hanging vines", "kind": "compound", "size": Vector3(2.4, 3.2, 0.16), "color": Color("236a49"), "resizable": true, "group": "Props", "material": "jungle_leaves_deep", "soft": true},
	"stone_head": {"label": "Colossal stone head", "kind": "compound", "size": Vector3(2.4, 2.8, 2.2), "color": Color("b3ad8c"), "resizable": true, "group": "Props", "material": "temple_blocks"},
	"serpent_head": {"label": "Feathered serpent head", "kind": "compound", "size": Vector3(1.6, 1.5, 2.6), "color": Color("b3ad8c"), "resizable": true, "group": "Props", "material": "temple_blocks"},
	"stela": {"label": "Carved stela", "kind": "compound", "size": Vector3(1.4, 3.0, 0.6), "color": Color("c2b88e"), "resizable": true, "group": "Props", "material": "temple_glyphs"},
	"court_ring": {"label": "Ball court ring", "kind": "compound", "size": Vector3(1.6, 1.6, 0.5), "color": Color("1f9c93"), "resizable": true, "group": "Props", "material": "temple_turquoise"},
	"sun_stone": {"label": "Sun stone", "kind": "compound", "size": Vector3(4, 4, 0.5), "color": Color("c2b88e"), "resizable": true, "group": "Props", "material": "temple_glyphs"},
	"banner": {"label": "Hanging banner", "kind": "compound", "size": Vector3(1.4, 3.2, 0.12), "color": Color("b84a3a"), "resizable": true, "group": "Props", "material": "cloth_red"},
	"pallet": {"label": "Wooden pallet", "kind": "compound", "size": Vector3(1.2, 0.15, 1.0), "color": Color("836549"), "resizable": true, "group": "Props", "material": "weathered_wood"},
	"sack_pile": {"label": "Pile of sacks", "kind": "compound", "size": Vector3(1.6, 0.8, 1.1), "color": Color("a8946a"), "resizable": true, "group": "Props", "material": "burlap"},
	"planter": {"label": "Planter box", "kind": "compound", "size": Vector3(1.6, 1.0, 0.6), "color": Color("836549"), "resizable": true, "group": "Props", "material": "weathered_wood"},
	"park_bench": {"label": "Park bench", "kind": "compound", "size": Vector3(1.8, 0.9, 0.62), "color": Color("836549"), "resizable": true, "group": "Props", "material": "weathered_wood"},
	"notice_board": {"label": "Notice board", "kind": "compound", "size": Vector3(1.4, 2.1, 0.14), "color": Color("836549"), "resizable": true, "group": "Props", "material": "weathered_wood"},
	"bollard": {"label": "Iron bollard", "kind": "compound", "size": Vector3(0.3, 0.95, 0.3), "color": Color("33363a"), "resizable": true, "group": "Props", "material": "metal_dark"},
	"washing_line": {"label": "Washing line", "kind": "compound", "size": Vector3(5, 3.0, 0.2), "color": Color("8d8a66"), "resizable": true, "group": "Props", "material": "canvas"},
	# --- Cover (sightline blockers) --------------------------------------------------------------
	"low_cover": {"label": "Low cover", "kind": "block", "size": Vector3(3, 1.1, 0.4), "color": Color("5b6370"), "resizable": true, "group": "Cover"},
	"sandbag_wall": {"label": "Sandbag wall", "kind": "compound", "size": Vector3(3, 1.1, 0.8), "color": Color("a8946a"), "resizable": true, "group": "Cover", "material": "burlap"},
	"shipping_container": {"label": "Shipping container", "kind": "compound", "size": Vector3(2.44, 2.6, 6.1), "color": Color("7c4a32"), "resizable": true, "group": "Cover", "material": "metal_rust"},
	"market_stall": {"label": "Market stall", "kind": "compound", "size": Vector3(3, 2.6, 1.6), "color": Color("8a6a46"), "resizable": true, "group": "Cover", "material": "planks"},
	"cloth_screen": {"label": "Cloth screen", "kind": "compound", "size": Vector3(3, 2.6, 0.2), "color": Color("3f6f8f"), "resizable": true, "group": "Cover", "material": "cloth_blue"},
	# --- Vehicles --------------------------------------------------------------------------------
	"vehicle_truck": {"label": "Cargo truck", "kind": "compound", "size": Vector3(2.4, 2.6, 6.0), "color": Color("6f7a52"), "resizable": false, "group": "Vehicles", "material": "metal_painted"},
	"vehicle_car": {"label": "Town car", "kind": "compound", "size": Vector3(1.9, 1.5, 4.2), "color": Color("9c8f7c"), "resizable": false, "group": "Vehicles", "material": "metal_painted"},
	"vehicle_cart": {"label": "Hand cart", "kind": "compound", "size": Vector3(1.4, 1.2, 2.4), "color": Color("8a6a46"), "resizable": false, "group": "Vehicles", "material": "planks"},
	# --- Lights ----------------------------------------------------------------------------------
	"light_lamp": {"label": "Lamp light", "kind": "light", "size": Vector3(0.3, 0.3, 0.3), "color": Color("ffd9a0"), "resizable": false, "group": "Lights"},
	"light_spot": {"label": "Spot light (down)", "kind": "light", "size": Vector3(0.3, 0.3, 0.3), "color": Color("fff1d6"), "resizable": false, "group": "Lights"},
	# Lamp fixtures: solid pieces that carry their own light ("light": defaults, "light_at": where the
	# light sits as a fraction of the piece size from its bottom-centre origin). The back of a wall
	# fixture is its -Z face: put that against the wall.
	"lamp_wall": {"label": "Wall lantern", "kind": "compound", "size": Vector3(0.36, 0.8, 0.5), "color": Color("33363a"), "resizable": true, "group": "Lights", "material": "metal_dark",
		"light": {"energy": 1.6, "range": 8.0, "color": "ffcf8a"}, "light_at": Vector3(0, 0.5, 0.14)},
	"lamp_post": {"label": "Street lamp", "kind": "compound", "size": Vector3(0.5, 3.8, 0.5), "color": Color("33363a"), "resizable": true, "group": "Lights", "material": "metal_dark",
		"light": {"energy": 2.2, "range": 11.0, "color": "ffcf8a"}, "light_at": Vector3(0, 0.885, 0)},
	"lamp_hanging": {"label": "Hanging lamp", "kind": "compound", "size": Vector3(0.6, 0.9, 0.6), "color": Color("4b5057"), "resizable": true, "group": "Lights", "material": "metal_painted",
		"light": {"energy": 1.8, "range": 9.0, "color": "ffd9a0"}, "light_at": Vector3(0, 0.06, 0)},
	"lamp_bulkhead": {"label": "Caged bulkhead lamp", "kind": "compound", "size": Vector3(0.34, 0.24, 0.16), "color": Color("6f7a52"), "resizable": true, "group": "Lights", "material": "metal_painted",
		"light": {"energy": 1.5, "range": 8.0, "color": "f4ecd6"}, "light_at": Vector3(0, 0.5, 0.6)},
	"brazier": {"label": "Brazier", "kind": "compound", "size": Vector3(0.8, 1.1, 0.8), "color": Color("33363a"), "resizable": true, "group": "Lights", "material": "metal_dark",
		"light": {"energy": 2.2, "range": 8.0, "color": "ff9a4a"}, "light_at": Vector3(0, 1.1, 0)},
	# --- Gameplay --------------------------------------------------------------------------------
	"spawn_attack": {"label": "Attacker spawn", "kind": "marker", "size": Vector3(0.8, 1.8, 0.8), "color": Color("ff6a2a"), "resizable": false, "group": "Gameplay", "team": "attack"},
	"spawn_defence": {"label": "Defender spawn", "kind": "marker", "size": Vector3(0.8, 1.8, 0.8), "color": Color("2ec4d6"), "resizable": false, "group": "Gameplay", "team": "defence"},
	"bombsite": {"label": "Bombsite", "kind": "zone", "size": Vector3(6, 3, 6), "color": Color(0.95, 0.3, 0.3, 0.25), "resizable": true, "group": "Gameplay"},
	"buy_zone": {"label": "Buy zone", "kind": "zone", "size": Vector3(8, 3, 8), "color": Color(0.25, 0.8, 0.4, 0.2), "resizable": true, "group": "Gameplay"},
	# --- Tactics ---------------------------------------------------------------------------------
	"callout": {"label": "Callout area", "kind": "zone", "size": Vector3(6, 3, 6), "color": Color(0.85, 0.85, 0.95, 0.12), "resizable": true, "group": "Tactics"},
	"tactical_anchor": {"label": "Tactical anchor", "kind": "anchor", "size": Vector3(0.5, 0.5, 0.5), "color": Color("f2c94c"), "resizable": false, "group": "Tactics"},
	"ai_cover": {"label": "AI hint: cover spot", "kind": "hint", "size": Vector3(0.5, 1.0, 0.5), "color": Color("7bd389"), "resizable": false, "group": "Tactics"},
	"ai_hold": {"label": "AI hint: hold point", "kind": "hint", "size": Vector3(0.5, 1.0, 0.5), "color": Color("5aa9e6"), "resizable": false, "group": "Tactics"},
	"ai_angle": {"label": "AI hint: angle point", "kind": "hint", "size": Vector3(0.5, 1.0, 0.5), "color": Color("e07be0"), "resizable": false, "group": "Tactics"},
	# --- Training --------------------------------------------------------------------------------
	"target_dummy": {"label": "Target dummy", "kind": "marker", "size": Vector3(0.6, 1.8, 0.6), "color": Color("c9b48a"), "resizable": false, "group": "Training"},
	"course_start": {"label": "Course start", "kind": "zone", "size": Vector3(4, 3, 4), "color": Color(0.3, 0.85, 0.45, 0.25), "resizable": true, "group": "Training"},
	"course_checkpoint": {"label": "Course checkpoint", "kind": "zone", "size": Vector3(4, 3, 4), "color": Color(0.95, 0.8, 0.25, 0.25), "resizable": true, "group": "Training"},
	"course_finish": {"label": "Course finish", "kind": "zone", "size": Vector3(4, 3, 4), "color": Color(0.95, 0.35, 0.3, 0.25), "resizable": true, "group": "Training"},
}

const GROUP_ORDER: Array[String] = ["Structure", "Openings", "Slopes", "Props", "Cover", "Vehicles", "Lights",
	"Gameplay", "Tactics", "Training"]
const SOLID_KINDS: Array[String] = ["block", "ramp", "stairs", "compound", "surface"]
## Level slabs are placed by their walking surface. Raised platforms and ramps use their base.
const FLOOR_SLAB_TYPES: Array[String] = ["floor", "floor_sand", "floor_paved", "floor_tile", "floor_planks", "fallen_trunk"]
## Kept for saved maps and prefabs. New pieces choose their finish in the inspector.
const MATERIAL_VARIANTS: Array[String] = [
	"floor_sand", "floor_paved", "floor_tile", "floor_planks",
	"wall_adobe", "wall_plaster", "wall_stone", "ramp_earth", "stairs_stone",
]


static func has_type(type: String) -> bool:
	return TYPES.has(type)


static func info(type: String) -> Dictionary:
	return TYPES.get(type, {})


static func kind(type: String) -> String:
	return str(info(type).get("kind", ""))


static func label(type: String) -> String:
	return str(info(type).get("label", type))


static func default_size(type: String) -> Vector3:
	return info(type).get("size", Vector3.ONE)


static func color(type: String) -> Color:
	return info(type).get("color", Color.WHITE)


static func default_material(type: String) -> String:
	return str(info(type).get("material", ""))


## Lamp fixtures carry a light of their own (see "light" in TYPES).
static func is_fixture(type: String) -> bool:
	return info(type).has("light")


## Default light settings of a lamp fixture: energy, range and colour.
static func fixture_light(type: String) -> Dictionary:
	return (info(type).get("light", {}) as Dictionary).duplicate()


## Where a fixture's light sits, relative to the piece origin, for a piece of [param size].
static func fixture_light_position(type: String, size: Vector3) -> Vector3:
	return (info(type).get("light_at", Vector3.ZERO) as Vector3) * size


static func is_resizable(type: String) -> bool:
	return bool(info(type).get("resizable", false))


## Undergrowth: drawn, but nothing collides with it, so it can never snag a player or stop a bullet.
## Keep it low or flat against a wall, where nobody can hide in it.
static func is_soft(type: String) -> bool:
	return bool(info(type).get("soft", false))


static func is_solid(type: String) -> bool:
	return kind(type) in SOLID_KINDS and not is_soft(type)


## Pieces drawn with a palette material, which the inspector can change: solids and undergrowth.
static func has_finish(type: String) -> bool:
	return kind(type) in SOLID_KINDS


## Floor-like pieces: navigation that rests on them counts as playable floor.
static func is_walkable(type: String) -> bool:
	return bool(info(type).get("walkable", false))


static func palette_types_in_group(group: String) -> Array[String]:
	var list: Array[String] = []
	for type: String in TYPES:
		if TYPES[type]["group"] == group and type not in MATERIAL_VARIANTS:
			list.append(type)
	return list
