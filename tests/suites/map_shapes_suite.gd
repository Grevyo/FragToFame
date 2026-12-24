extends TestSuite
## The Creation Studio's shape tools, worked the way a person works them: clicks, keys and buttons.
## Ends with an audit that every piece of every official map is one these tools can make.

const STUDIO: String = "res://scenes/creation_studio/creation_studio.tscn"
const TEST_DIR: String = "user://test_shapes"

var _studio: Node
var _ui: StudioUI
var _ctl: MapEditController
var _camera: EditorFlyCamera


func run() -> void:
	_test_geometry()
	_test_large_map()
	await _test_by_hand()
	_test_official_maps_are_makable()


func _piece(type: String, position: Vector3, size: Vector3, rotation: float = 0.0) -> Dictionary:
	return MapDocument.make_piece(type, position, rotation, size)


func _areas(pieces: Array[Dictionary]) -> float:
	var total := 0.0
	for piece: Dictionary in pieces:
		var shape := ShapeTools.shape_of(piece)
		if not shape.is_empty():
			total += ShapeTools.area(shape["outline"] as PackedVector2Array)
	return total


func _test_geometry() -> void:
	section("Shapes: cutting, paths and steps")
	var turned := ShapeTools.shape_of(_piece("block", Vector3(5, 1, 5), Vector3(4, 2, 2), 30.0))
	check(is_equal_approx(ShapeTools.area(turned["outline"] as PackedVector2Array), 8.0) and turned["base"] == 1.0 and turned["top"] == 3.0,
		"a turned block is the shape it covers")
	check(ShapeTools.shape_of(_piece("ramp", Vector3.ZERO, Vector3(3, 1, 4))).is_empty()
		and ShapeTools.shape_of(_piece("crate", Vector3.ZERO, Vector3.ONE)).is_empty(), "slopes and props are not shapes to cut")

	var floor := _piece("floor", Vector3(0, -0.2, 0), Vector3(20, 0.2, 20))
	floor["material"] = "sand"
	var well := {"outline": ShapeTools.ring(Vector2.ZERO, 5.0, 12), "base": -1.0, "top": 1.0}
	var hole: Array[Dictionary] = []
	hole.assign(ShapeTools.cut(floor, well) as Array)
	var expected := 400.0 - ShapeTools.area(well["outline"] as PackedVector2Array)
	check(absf(_areas(hole) - expected) < 0.1, "a hole in the middle of a floor leaves exactly the rest (%.1f of %.1f m²)" % [_areas(hole), expected])
	var level := hole.filter(func(p: Dictionary) -> bool: return p["type"] == "drawn_surface" and p["material"] == "sand" and absf((p["position"] as Vector3).y + 0.2) < 0.001)
	check(level.size() == hole.size(), "and it is still walkable floor in the same finish at the same level")

	var wall := _piece("wall", Vector3.ZERO, Vector3(8, 4, 0.5))
	var door := {"outline": PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]), "base": 0.0, "top": 2.2}
	var parts := ShapeTools.cut(wall, door) as Array
	var above := parts.filter(func(p: Dictionary) -> bool: return absf((p["position"] as Vector3).y - 2.2) < 0.001 and absf((p["size"] as Vector3).y - 1.8) < 0.001)
	check(parts.size() == 3 and above.size() == 1,
		"a low cut through a wall leaves both sides and the piece above it")
	door["base"] = 4.0
	door["top"] = 6.0
	check(ShapeTools.cut(wall, door) == null, "a cut that only rests on a piece leaves it alone")

	var bent := ShapeTools.path(PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0), Vector3(10, 3, 10)]), 4.0, 0.3)
	check(bent.size() == 2 and bent.all(func(p: Dictionary) -> bool: return p["type"] == "drawn_surface"),
		"a path with a bend is one surface per leg")
	var straight := ShapeTools.path(PackedVector3Array([Vector3(1, 2, 3), Vector3(7, 2, 11)]), 3.0, 0.3)
	check(straight.size() == 1 and absf(_areas(straight) - 30.0) < 0.01, "a path is as wide as asked at any angle")
	check(ShapeTools.path(PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0), Vector3(0, 0, 0.5)]), 4.0, 0.3).is_empty(),
		"a path that doubles back is refused")

	var base := ShapeTools.shape_of(_piece("block", Vector3.ZERO, Vector3(10, 2, 10)))
	var step := ShapeTools.step_up(base, 1.0, 0.5, "limestone")
	check(step.size() == 1 and (step[0]["size"] as Vector3).is_equal_approx(Vector3(8, 0.5, 8)) and (step[0]["position"] as Vector3).is_equal_approx(Vector3(0, 2, 0)),
		"a step sits on top, set in all round")
	check(ShapeTools.step_up(base, 6.0, 0.5).is_empty(), "a step that would vanish is not made")
	var lip := ShapeTools.step_up(base, -0.2, 0.3)
	check(lip.size() == 1 and is_equal_approx((lip[0]["size"] as Vector3).x, 10.4), "a negative inset overhangs")


## Rock round the floors of a finished map: hundreds of crossing outlines, the hardest case there is.
func _test_large_map() -> void:
	section("Shapes: rock and plants on a full-size map")
	var floors: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	var walls: Array[Dictionary] = []
	for piece: Dictionary in OfficialMaps.load_map("map_f2f_jadewell").pieces:
		(floors if piece["type"] == "drawn_surface" else others).append(piece)
		if piece["type"] == "mesh_brush":
			walls.append(piece)
	var rocks := ShapeTools.fill_rock(floors, others, 8.0, 4.0, 2.5, "Jungle rock")
	# Every spot a metre outside the floors must be rock, or another floor, ramp or stair.
	var solid: Array[PackedVector2Array] = []
	for piece: Dictionary in rocks:
		solid.append(ShapeTools.shape_of(piece)["outline"])
	for piece: Dictionary in others:
		if PieceCatalog.is_walkable(str(piece["type"])):
			solid.append(ShapeTools.footprint(piece))
	for piece: Dictionary in floors:
		solid.append(ShapeTools._surface_outline(piece))
	var spots := 0
	var gaps := 0
	for piece: Dictionary in floors:
		for grown: PackedVector2Array in Geometry2D.offset_polygon(ShapeTools._surface_outline(piece), 1.0):
			for corner: Vector2 in grown:
				spots += 1
				gaps += int(not solid.any(func(outline: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(corner, outline)))
	check(spots > 200 and gaps <= spots / 50.0, "rock fills in round every floor of Jadewell (%d pieces, %d gaps in %d spots)" % [rocks.size(), gaps, spots])
	var overlap := 0.0
	for floor: Dictionary in floors:
		var open := ShapeTools.shape_of(floor)
		if open.is_empty():
			continue
		for rock: Dictionary in rocks:
			var shape := ShapeTools.shape_of(rock)
			if float(shape["base"]) < float(open["base"]):  # The rock itself; lips overhang by design.
				for part: PackedVector2Array in Geometry2D.intersect_polygons(shape["outline"] as PackedVector2Array, open["outline"] as PackedVector2Array):
					overlap += absf(ShapeTools.area(part))
	check(overlap < 1.0, "and none of it stands on them (%.2f m²)" % overlap)
	check(ShapeTools.grow_plants(walls, OfficialMaps.load_map("map_f2f_jadewell").pieces, 0.6).size() > 100, "plants grow along its walls")


func _click(at: Vector3) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = _camera.unproject_position(at)
		_studio.call("_on_left_press" if pressed else "_on_left_release", event)


func _key(code: Key, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.ctrl_pressed = ctrl
	_studio.call("_handle_key", event)


func _press(text: String) -> bool:
	for node: Node in _ui.find_children("*", "Button", true, false):
		if (node as Button).text == text and not node.is_queued_for_deletion() and (node as Button).is_visible_in_tree():
			(node as Button).pressed.emit()
			return true
	return false


func _count() -> int:
	return _ctl.document.pieces.size()


func _test_by_hand() -> void:
	section("Creation Studio: a sunken court, a bridge and rock, all by hand")
	_studio = spawn_scene(STUDIO)
	if _studio == null:
		return
	await wait_frames(2)
	_ui = _studio.get_node("UI/StudioUI") as StudioUI
	_camera = _studio.get_node("EditorCamera") as EditorFlyCamera
	_ctl = _studio.get("controller") as MapEditController
	_studio.set("storage", MapStorage.new(TEST_DIR))
	_studio.set("tactic_storage", TacticStorage.new(TEST_DIR.path_join("tactics")))
	_ctl.set_document(MapDocument.create("By hand"))
	_studio.call("set_overhead", true)
	_studio.call("_set_snap", 0.5)

	# A floor, and an uneven hole in the middle of it.
	_key(KEY_3)
	_studio.call("_begin_draw", _camera.unproject_position(Vector3(-9, 0, -9)))
	_studio.call("_finish_draw", _camera.unproject_position(Vector3(9, 0, 9)))
	_ctl.select("")
	_key(KEY_0)
	for corner: Vector3 in [Vector3(-3, 0, -2), Vector3(1, 0, -4), Vector3(4, 0, 0), Vector3(1, 0, 4), Vector3(-3, 0, 3)]:
		_click(corner)
	check((_studio.get("_surface_outline") as MeshInstance3D).mesh != null, "the cut's outline shows while it is drawn")
	_key(KEY_ENTER)
	check(_count() >= 2 and _ctl.document.pieces.all(func(p: Dictionary) -> bool: return p["type"] == "drawn_surface"),
		"Enter cuts the outline out of the floor (%d pieces)" % _count())
	check(absf(_areas(_ctl.document.pieces) - (324.0 - 38.0)) < 0.5, "and leaves the rest of it (%.1f m²)" % _areas(_ctl.document.pieces))
	check(_ctl.selection.is_empty(), "with nothing left selected, so the next cut is free too")
	var pieces := _count()
	_key(KEY_Z, true)
	check(_count() == 1 and _ctl.document.pieces[0]["type"] == "floor", "one undo puts the whole floor back")
	_ctl.redo()
	check(_count() == pieces, "and redo cuts it again")

	# A solid of any outline, stepped up twice.
	_key(KEY_7)
	(_ui.get("_draw_heights") as Dictionary)[StudioUI.Tool.DRAW_SHAPE].value = 2.5
	for corner: Vector3 in [Vector3(-8, 0, -8), Vector3(-4, 0, -8), Vector3(-5, 0, -4), Vector3(-8, 0, -5)]:
		_click(corner)
	_key(KEY_BACKSPACE)
	check((_studio.get("_surface_points") as PackedVector3Array).size() == 3 and _count() == pieces, "Backspace takes back a corner, not a piece")
	_click(Vector3(-8, 0, -5))
	_key(KEY_ENTER)
	var rock := _ctl.selected_piece()
	check(rock.get("type") == "mesh_brush" and is_equal_approx((rock["size"] as Vector3).y, 2.5) and is_zero_approx((rock["position"] as Vector3).y),
		"Shape raises the clicked outline to the height set")
	_key(KEY_1)
	(_ui.get("_shape_values") as Dictionary)["inset"] = 0.4
	check(_press("Add a step on top") and _press("Add a step on top"), "the inspector offers a step on top, and again on the step")
	var crown := _ctl.selected_piece()
	check(_count() == pieces + 3 and is_equal_approx((crown["position"] as Vector3).y, 3.1), "two presses make two tiers")
	_key(KEY_7)
	for corner: Vector3 in [Vector3(5, 0, 5), Vector3(8, 0, 8), Vector3(8, 0, 5), Vector3(5, 0, 8)]:
		_click(corner)
	_key(KEY_ENTER)
	check(_count() == pieces + 3 and (_studio.get("_surface_points") as PackedVector3Array).size() == 4,
		"an outline that crosses itself is refused and stays up for correcting")
	_key(KEY_ESCAPE)

	# A round drum and a sloped path at an odd angle.
	_key(KEY_9)
	_studio.call("_begin_draw", _camera.unproject_position(Vector3(6, 0, -6)))
	_studio.call("_preview_draw", _camera.unproject_position(Vector3(7.5, 0, -6)))
	_studio.call("_finish_draw", _camera.unproject_position(Vector3(7.5, 0, -6)))
	var drum := ShapeTools.shape_of(_ctl.selected_piece())
	check(not drum.is_empty() and (drum["outline"] as PackedVector2Array).size() == 12, "Round makes a twelve-sided solid from one drag")
	_studio.set("snap_surface", false)
	_key(KEY_8)
	_click(Vector3(-7, 0, 6))
	_studio.set("build_level", -2.0)
	_click(Vector3(-2, -2, 0.5))
	_studio.set("build_level", 0.0)
	_key(KEY_ENTER)
	var slope := _ctl.selected_piece()
	check(slope.get("type") == "drawn_surface" and (slope["size"] as Vector3).y > 2.0, "Path makes a slope between two heights")

	# Rock round the floor, with plants on it.
	var floors: Array[String] = []
	for piece: Dictionary in _ctl.document.pieces:
		if piece["type"] == "drawn_surface" and piece["id"] != slope["id"]:
			floors.append(str(piece["id"]))
	_key(KEY_1)
	_ctl.select_many(floors)
	var before := _count()
	check(_press("Fill round these floors") and _count() > before + 8, "rock fills the space round the selected floors (%d pieces)" % (_count() - before))
	var rocks := _ctl.selected_pieces()
	var blocked := 0
	for p: Dictionary in rocks:
		for spot: Vector2 in [Vector2(-7, 7), Vector2(7, 0), Vector2(0, -7)]:
			blocked += int(Geometry2D.is_point_in_polygon(spot, ShapeTools.shape_of(p)["outline"] as PackedVector2Array))
	check(blocked == 0, "and leaves the floors open")
	before = _count()
	check(_press("Grow plants along the walls") and _count() > before + 5, "plants grow along the rock (%d)" % (_count() - before))
	check(_ctl.selected_pieces().all(func(p: Dictionary) -> bool: return PieceCatalog.is_soft(str(p["type"]))),
		"and none of them can snag a player")
	_ctl.set_selection_material("jungle_leaves_deep")
	check(_ctl.selected_pieces().all(func(p: Dictionary) -> bool: return p["material"] == "jungle_leaves_deep"), "plants take another colour of leaf")
	_key(KEY_Z, true)
	_key(KEY_Z, true)
	check(_count() == before, "one undo removes all the plants")

	check(int(_studio.call("save_map")) == OK, "the hand-built map saves")
	_ui.message_dialog.hide()
	var reopened := MapStorage.new(TEST_DIR).load_path(str(_studio.get("current_path")))
	check(reopened != null and reopened.content_fingerprint() == _ctl.document.content_fingerprint(), "and reopens exactly as it was")

	section("Creation Studio: cutting only what is selected, and locked layers")
	var doc := MapDocument.create("Cuts")
	var kept := doc.add_piece(_piece("block", Vector3(0, 0, 0), Vector3(6, 2, 6)))
	var chosen := doc.add_piece(_piece("block", Vector3(0, 2, 0), Vector3(6, 2, 6)))
	var cutter := doc.add_piece(_piece("block", Vector3(3, 0, 3), Vector3(2, 6, 2)))
	_ctl.set_document(doc)
	_ctl.select(chosen)
	var square := PackedVector3Array([Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)])
	check(int(_studio.call("cut_outline", square, 0.0, 10.0)) == 1 and not _ctl.document.get_piece(kept).is_empty()
		and _ctl.document.get_piece(chosen).is_empty(), "a cut with a selection leaves everything else alone")
	_ctl.undo()
	_ctl.select(cutter)
	check(_press("Cut this out of what it touches") and not _ctl.document.get_piece(cutter).is_empty()
		and _ctl.document.get_piece(kept).is_empty() and _ctl.document.get_piece(chosen).is_empty(), "a piece can cut its own shape out of the others")
	_ctl.undo()
	_ctl.set_layer_field(MapDocument.DEFAULT_LAYER, "locked", true)
	_ctl.select("")
	check(int(_studio.call("cut_outline", square, 0.0, 10.0)) == 0 and (_studio.call("draw_shape", square, 2.0) as Array).is_empty(),
		"locked layers are neither cut nor drawn on")

	section("Creation Studio: lighting colours")
	_ctl.select("")
	_studio.call("_refresh_inspector")
	var picker := _ui.find_child("SunColor", true, false) as ColorPickerButton
	check(picker != null, "the sun has a colour to pick")
	if picker != null:
		picker.color = Color("fff0c8")
		picker.popup_closed.emit()
		check(str(_ctl.document.lighting.get("sun_color")) == "fff0c8", "and closing the picker sets it")
	await despawn(_studio)


## Nothing in an official map may need a script: each piece comes from the palette or a drawing tool.
func _test_official_maps_are_makable() -> void:
	section("Official maps are made of pieces the studio can make")
	for entry: Dictionary in OfficialMaps.listing():
		var doc := OfficialMaps.load_map(str(entry["map_id"]))
		var odd: Dictionary[String, int] = {}
		var uneven := 0
		for piece: Dictionary in doc.pieces:
			var type := str(piece["type"])
			if type == "mesh_brush":
				uneven += int(ShapeTools.shape_of(piece).is_empty())
			elif type != "drawn_surface" and str(PieceCatalog.info(type).get("group", "")) not in PieceCatalog.GROUP_ORDER:
				odd[type] = 1
		check(odd.is_empty(), "%s: every piece has a button (%s); %d brushes are free-form" % [doc.name, str(odd.keys()), uneven])
		if doc.map_id == "map_f2f_jadewell":
			check(uneven <= 3, "Jadewell's rock and ruins are all shapes; only its three trunks were free-form")
