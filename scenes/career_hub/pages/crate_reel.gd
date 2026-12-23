class_name CrateReel
extends Control
## A cosmetic reveal. Ownership and payment have already committed on the host.
signal finished
const STEP := 166.0
const SPIN := 4.2
const BURST := 1.35
const GOLD := Color("ffb049")
const ICE := Color("60edff")
var cover := false
var accent := ICE
var entries: Array[String] = []
var pictures: Dictionary[String, Texture2D] = {}
var elapsed := 0.0
var stop := 0
var _tick := -1
var _impact := false
var _done := false


func _ready() -> void:
	custom_minimum_size.y = 126 if cover else 322
	clip_contents = true
	set_process(false)


func start(ids: Array[String], winner: String, quick: bool) -> void:
	entries = ids.duplicate()
	entries.shuffle()
	stop = entries.size() * maxi(1, ceili(25.0 / entries.size())) + entries.find(winner)
	elapsed = 0.0
	_tick = -1
	_impact = false
	_done = false
	if quick:
		skip()
	else:
		SoundPlayer.play_flat(self, &"grenade_bounce", &"UI", -7.0)
		set_process(true)
	queue_redraw()


func skip() -> void:
	if _done or entries.is_empty():
		return
	elapsed = SPIN + BURST
	_done = true
	set_process(false)
	queue_redraw()
	finished.emit()


func _cursor() -> float:
	var t := clampf((elapsed - 0.42) / (SPIN - 0.42), 0.0, 1.0)
	return stop * (1.0 - pow(1.0 - t, 2.4))


func _process(delta: float) -> void:
	elapsed += delta
	var step := roundi(_cursor())
	if step != _tick and elapsed > 0.42:
		_tick = step
		SoundPlayer.play_flat(self, &"ui_click", &"UI", -13.0, 0.08)
	if elapsed >= SPIN and not _impact:
		_impact = true
		SoundPlayer.play_flat(self, &"frag_explode", &"UI", -13.0)
		SoundPlayer.play_flat(self, &"ui_buy", &"UI", -3.0)
	if elapsed >= SPIN + BURST:
		skip()
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color("080f1f"))
	for i: int in 27:
		var x := fposmod(i * 83.0 - minf(elapsed, SPIN) * 105.0, size.x + 280.0)
		draw_line(Vector2(x, 0), Vector2(x - 230, size.y), Color(ICE, 0.045), 20)
	if entries.is_empty():
		_case(center, 0)
		return
	var age := maxf(0, elapsed - SPIN)
	var cursor := _cursor()
	var pick := roundi(cursor)
	if _impact:
		for i: int in 32:
			var angle := TAU * i / 32 + age * 0.32
			var dir := Vector2.from_angle(angle)
			var ray := PackedVector2Array([center, center + dir * size.x, center + dir.rotated(0.09) * size.x])
			draw_colored_polygon(ray, Color(GOLD, 0.11 * exp(-age * 1.8)))
	var shake := exp(-age * 7.0) * 9.0 if _impact else 0.0
	center += Vector2(sin(age * 85), cos(age * 76)) * shake
	var count := ceili(size.x / STEP * 0.5) + 1
	for i: int in range(pick - count, pick + count + 1):
		if i != pick:
			_tile(center, cursor, i, 1.0, false)
	_tile(center, cursor, pick, 1.0 + (0.19 + 0.1 * sin(age * 17) * exp(-age * 5)) * smoothstep(0.0, 0.18, age), true)
	for sign_y: float in [-1.0, 1.0]:
		var p := center + Vector2(0, sign_y * 152)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 0), p + Vector2(12, 0), p - Vector2(0, sign_y * 19)]), GOLD)
	if elapsed < 0.64:
		_case(center, smoothstep(0.28, 0.64, elapsed))
	if _impact and age < BURST:
		_sparks(center, age)
	elif elapsed > 0.32 and elapsed < 1.0:
		_sparks(center, (elapsed - 0.32) * 2.0)


func _case(center: Vector2, split: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Color("0b1524"), 1.0 - split))
	for side: float in [-1.0, 1.0]:
		var scale_factor := 0.51 if cover else 1.0
		var c := center + Vector2(side * (100 * scale_factor + size.x * split), 0)
		draw_set_transform(c, side * split * 0.26, Vector2.ONE * scale_factor)
		var box := Rect2(-99, -96, 198, 192)
		draw_rect(Rect2(-99, -85, 198, 192), Color("060b14"))
		draw_rect(Rect2(-99, -104, 198, 192), Color("425e73"))
		draw_rect(box, Color("1e354d"))
		draw_rect(box, accent, false, 2)
		draw_rect(Rect2(-94, -90, 188, 180), Color("101f32"))
		for i: int in 5:
			var x := -84 + i * 34
			draw_line(Vector2(x, -76), Vector2(x + 16, -59), accent, 10)
			draw_line(Vector2(x, 59), Vector2(x + 16, 76), accent, 10)
		for x: float in [-87, 87]:
			for y: float in [-84, 84]:
				draw_circle(Vector2(x, y), 5, Color("618492"))
				draw_circle(Vector2(x, y), 3, Color("0a1927"))
		draw_rect(Rect2(-93, -39, 186, 78), Color("2b435c"))
		draw_line(Vector2(-93, -39), Vector2(93, -39), Color("64889f"), 2)
		draw_string(get_theme_default_font(), Vector2(-90, 11), "FRAG" if side < 0 else "FAME", HORIZONTAL_ALIGNMENT_CENTER, 180, 34, Color.WHITE)
		draw_set_transform(Vector2.ZERO)
	if split == 0 and cover:
		draw_circle(center, 14, accent)
		draw_circle(center, 9, Color("081623"))
	elif split == 0:
		draw_circle(center, 27, GOLD)
		draw_circle(center, 21, Color("081623"))
		draw_string(get_theme_default_font(), center + Vector2(-19, 5), "TO", HORIZONTAL_ALIGNMENT_CENTER, 38, 15, GOLD)


func _tile(center: Vector2, cursor: float, index: int, zoom: float, active: bool) -> void:
	var id := entries[posmod(index, entries.size())]
	var rank := DropCatalog.tier(id)
	var shade := DropCatalog.colour(rank, elapsed * 0.7)
	draw_set_transform(center + Vector2((index - cursor) * STEP, 0), 0, Vector2.ONE * zoom)
	var rect := Rect2(-78, -109, 156, 218)
	if active and _impact:
		for i: int in 10:
			draw_rect(rect.grow(i * 2), Color(shade, 0.065), false, 4)
	draw_rect(rect, Color("1b3046"))
	if pictures.has(id):
		draw_texture_rect(pictures[id], Rect2(-76, -107, 152, 173), false)
	draw_rect(Rect2(-78, 66, 156, 43), Color("122032"))
	var font := get_theme_default_font()
	var caption := CareerCloset.title(id)
	var point := clampi(int(14.0 * 145 / maxf(1, font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)), 10, 14)
	draw_string(font, Vector2(-72, 92), caption, HORIZONTAL_ALIGNMENT_CENTER, 144, point, Color.WHITE)
	draw_rect(rect, Color(shade, 1.0 if active else 0.6), false, 3 if active else 1)
	for i: int in 39:
		var stripe := DropCatalog.colour(rank, elapsed + i / 39.0)
		draw_rect(Rect2(-78 + i * 4, 62, 4, 5), stripe)
	if not active:
		draw_rect(rect, Color(Color.BLACK, 0.34))
	draw_set_transform(Vector2.ZERO)


func _sparks(center: Vector2, age: float) -> void:
	var fade := clampf(1.0 - age / BURST, 0.0, 1.0)
	for i: int in 5:
		draw_arc(center, 25 + (age * 600 + i * 7), 0, TAU, 96, Color(ICE, fade * 0.45), 2)
	for i: int in 155:
		var axis := Vector2.from_angle(float(i) * 2.39996)
		var speed := 140.0 + float((i * 97) % 820)
		var pos := center + axis * (42.0 + speed * age) + Vector2(0, 155 * age * age)
		var col := DropCatalog.colour(DropCatalog.tier(entries[stop % entries.size()]), i / 155.0 + age) if i % 3 else ICE
		draw_line(pos, pos + axis * (4 + speed * 0.05 * fade), Color(col, fade), 2 + i % 3, true)
		draw_circle(pos, 6 * fade, Color(col, fade * 0.18))
		if i % 4 == 0 and fade > 0.05:
			var shard := axis.rotated(age * (i % 13)) * 11.0 * fade
			draw_colored_polygon(PackedVector2Array([pos + shard, pos - shard, pos + shard.orthogonal() * 0.55]), Color(col, fade))
	draw_rect(Rect2(Vector2.ZERO, size), Color(GOLD, maxf(0, 0.46 - age * 3)))
