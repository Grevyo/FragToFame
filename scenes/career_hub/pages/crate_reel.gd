class_name CrateReel
extends Control
## A cosmetic reveal. Ownership and payment have already committed on the host.
signal finished
const STEP := 196.0
const SPIN := 4.55
const BURST := 2.15
const GOLD := Color("ffb049")
const ICE := Color("60edff")
var collection := ""
var _blast := false
var _rising := false
var _glow: GradientTexture2D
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
	if not cover:
		_glow = GradientTexture2D.new()
		_glow.width = 256
		_glow.height = 256
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.gradient = Gradient.new()
		_glow.gradient.offsets = PackedFloat32Array([0, 0.24, 0.62, 1])
		_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.56), Color(1,1,1,0.13), Color(1,1,1,0)])
	set_process(false)


func start(ids: Array[String], winner: String, quick: bool) -> void:
	entries = ids.duplicate()
	entries.shuffle()
	stop = entries.size() * maxi(1, ceili(25.0 / entries.size())) + entries.find(winner)
	elapsed = 0.0
	_tick = -1
	_impact = false
	_blast = false
	_rising = false
	_done = false
	if quick:
		skip()
	else:
		set_process(true)
	queue_redraw()


func skip() -> void:
	if _done or entries.is_empty():
		return
	elapsed = SPIN + BURST
	_impact = true
	_done = true
	set_process(false)
	queue_redraw()
	finished.emit()


func _cursor() -> float:
	var t := clampf((elapsed - 0.58) / (SPIN - 0.88), 0.0, 1.0)
	return stop * (1.0 - pow(1.0 - t, 2.12))


func _process(delta: float) -> void:
	if elapsed == 0.0:
		_charge(1.5)
		SoundPlayer.play_flat(self, &"grenade_bounce", &"UI", -7.0)
	elapsed += delta
	var step := roundi(_cursor())
	if not _blast and elapsed >= 0.5:
		_blast = true
		SoundPlayer.play_flat(self, &"frag_explode", &"UI", -9.0)
	if not _rising and elapsed >= SPIN - 0.78:
		_rising = true
		_charge()
	if step != _tick and elapsed > 0.58:
		_tick = step
		SoundPlayer.play_flat(self, &"ui_click", &"UI", -13.0, 0.08)
	if elapsed >= SPIN and not _impact:
		_impact = true
		SoundPlayer.play_flat(self, &"frag_explode", &"UI", -5.0)
		SoundPlayer.play_flat(self, &"ui_buy", &"UI", -3.0)
	if elapsed >= SPIN + BURST:
		skip()
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	if cover:
		_case(c, 0.0)
		return
	if entries.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color("071020"))
		_light(c, Vector2(1050, 490), Color(accent, 0.42))
		_case(c, 0)
		return
	var age := maxf(0, elapsed - SPIN)
	var lead := elapsed - 0.5
	var cursor := _cursor()
	var pick := roundi(cursor)
	var rank := DropCatalog.tier(entries[stop % entries.size()])
	var colour := DropCatalog.colour(rank, elapsed * 0.42)
	var unit := minf(size.x / 1440.0, size.y / 810.0)
	var split := smoothstep(0.48, 0.89, elapsed)
	var tension := smoothstep(SPIN - 0.65, SPIN, elapsed)
	var power := exp(-age * 6) if _impact else exp(-absf(lead) * 10)
	c += Vector2(sin(elapsed * 98), cos(elapsed * 135)) * power * 19 * unit
	_sky(c, colour if _impact else accent, rank == 7 and _impact, power)
	if _impact:
		_fireworks(c, age, colour, rank == 7, unit)
		if age > 0.24:
			_fireworks(c, age - 0.24, ICE, false, unit * 0.72)
	elif lead > 0:
		_fireworks(c, lead, accent, true, unit)
	if lead < 0 or (not _impact and tension > 0):
		var pull := smoothstep(0.0, 0.5, elapsed) if lead < 0 else tension
		for i: int in 86:
			var dir := Vector2.from_angle(i * 2.39996 + pull * 0.3)
			var radius := (1.0 - pull) * (280 + i * 91 % 700)
			var point := c + dir * radius * unit
			draw_line(point, point + dir * 92 * unit, Color(accent, pull), 4, true)
			_light(point, Vector2.ONE * 44 * unit, Color.WHITE)
	if split > 0:
		var zoom := unit * (1.42 + tension * 0.32)
		var n := ceili(c.x / (zoom * STEP)) + 2
		if age < 0.4:
			for i: int in range(-n, n + 1):
				if i == 0:
					continue
				var x := (pick + i - cursor) * STEP * zoom
				var fly := signf(x) * age * age
				_tile(c + Vector2(x + fly * size.x * 4, fly * size.y * 1.7), pick + i, zoom, fly * 4, false)
		var pop := 1.0 - exp(-age * 10.0) * cos(age * 14.0)
		var focus := lerpf(zoom, unit * 2.38, pop)
		var pos := c + Vector2((pick - cursor) * STEP * zoom, 0)
		if _impact:
			_light(c, Vector2(1000, 850) * unit, Color.WHITE)
		_tile(pos, pick, focus, 0, _impact)
		if not _impact:
			for side: float in [-1, 1]:
				var point := c + Vector2(0, side * zoom * 117)
				var offset := Vector2(18, 0) * unit
				draw_colored_polygon(PackedVector2Array([point, point - offset + Vector2(0, side * 25 * unit), point + offset + Vector2(0, side * 25 * unit)]), Color.WHITE)
	if split < 1:
		_case(c, split)
		_light(c, Vector2(130, 670) * unit, Color(accent, smoothstep(0, 0.5, elapsed) * (1 - split)))
	if not collection.is_empty():
		_title(c + Vector2(0, -307 * unit), "NEW  UNLOCK" if _impact else collection.to_upper(), unit * (46 if _impact else 30))
		if _impact:
			_title(c + Vector2(0, 342 * unit), DropCatalog.TIERS[rank].to_upper(), unit * 53)
		elif tension > 0:
			_light(c, Vector2(820, 820) * unit * (1 - tension * 0.7), Color(Color.WHITE, tension * 0.72))
	if _impact:
		_confetti(c, age, colour, unit)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Color.WHITE, 0.63 * power if _impact or lead > 0 else 0.0))


func _light(at: Vector2, span: Vector2, tint: Color) -> void:
	draw_texture_rect(_glow, Rect2(at - span * 0.5, span), false, tint)


func _title(pos: Vector2, caption: String, height: float) -> void:
	var font := get_theme_default_font()
	var point := maxi(13, roundi(height))
	var start := pos - Vector2(size.x * 0.5, 0)
	draw_string_outline(font, start, caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, point, maxi(3, point / 6), Color("081324"))
	draw_string(font, start, caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, point, Color.WHITE)


func _sky(c: Vector2, tint: Color, rainbow: bool, power: float) -> void:
	var reach := size.length()
	draw_rect(Rect2(Vector2.ZERO, size), tint.darkened(0.51 if _impact else 0.87))
	for i: int in 56:
		var dir := Vector2.from_angle(TAU * i / 56.0 + elapsed * 0.075)
		var ray := PackedVector2Array([c, c + dir * reach, c + dir.rotated(0.025 + (i % 4) * 0.018) * reach])
		var shade := DropCatalog.colour(7, i / 56.0 + elapsed * 0.18) if rainbow else tint
		draw_colored_polygon(ray, Color(shade, 0.86 if rainbow else 0.26))
	_light(c, size * 1.68, Color(tint, 0.96 if _impact else 0.5))
	for i: int in 100:
		var dir := Vector2.from_angle(i * 2.39996)
		var t := fposmod(i * 0.417 + elapsed * (0.16 + (i % 9) * 0.04), 1.0)
		var pos := c + dir * reach * t * 0.62
		draw_line(pos, pos + dir * (1 + 130 * power + 44 * t), Color(Color.WHITE, 0.42 * t), 1 + i % 3, true)
		if i % 5 == 0:
			_light(pos, Vector2.ONE * 50, Color(tint, 0.62))


func _tile(pos: Vector2, index: int, zoom: float, tilt: float, hero: bool) -> void:
	var id := entries[posmod(index, entries.size())]
	var rank := DropCatalog.tier(id)
	var shade := DropCatalog.colour(rank, elapsed * 0.42)
	draw_set_transform(pos, tilt, Vector2.ONE * zoom)
	var rect := Rect2(-91, -110, 182, 220)
	draw_rect(rect.grow(3), Color("080e20"))
	draw_rect(rect, shade.darkened(0.25))
	for i: int in 46:
		var col := DropCatalog.colour(rank, elapsed * 0.42 + i / 46.0)
		draw_rect(Rect2(-91 + i * 4, -110, 4, 220), col.darkened(0.1 + absf(i - 23) * 0.014))
	_light(Vector2(0,-24), Vector2(180, 176), Color(1,1,1,0.8))
	for side: float in [-1, 1]:
		for i: int in 4:
			var a := Vector2(side * 91, -65 + i * 12)
			draw_line(a, a - Vector2(side * 40, 44), Color(Color.WHITE, 0.27), 5)
	if pictures.has(id) and pictures[id] != null:
		var tex := pictures[id]
		var span := tex.get_size()
		span *= minf(168.0 / span.x, 168.0 / span.y)
		var target := Rect2(Vector2(0,-26) - span * 0.5, span)
		draw_texture_rect(tex, Rect2(target.position + Vector2(3,3), span), false, Color(0,0,0,0.32))
		draw_texture_rect(tex, target, false)
	draw_rect(Rect2(-91, 58, 182, 52), Color("071426dc"))
	var font := get_theme_default_font()
	var caption := CareerCloset.title(id)
	var point := clampi(int(16.0 * 171 / maxf(1, font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)), 8, 16)
	draw_set_transform(pos, tilt)
	var baseline := 90 if hero and not collection.is_empty() else 80
	draw_string(font, Vector2(-88, baseline) * zoom, caption, HORIZONTAL_ALIGNMENT_CENTER, 176 * zoom, maxi(7, roundi(point * zoom)), Color.WHITE)
	if baseline == 80:
		draw_string(font, Vector2(-88, 99) * zoom, DropCatalog.TIERS[rank].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 176 * zoom, maxi(7, roundi(11 * zoom)), shade)
	draw_set_transform(pos, tilt, Vector2.ONE * zoom)
	draw_rect(rect, Color.WHITE if hero else shade, false, 2)
	draw_set_transform(Vector2.ZERO)


func _fireworks(c: Vector2, t: float, tint: Color, rainbow: bool, unit: float) -> void:
	if t > 1.7:
		return
	var fade := 1.0 - t / 1.7
	for i: int in 3:
		var radius := (95 + (1.0 - exp(-t * 2.7)) * (860 + i * 112)) * unit
		draw_arc(c, radius, 0, TAU, 120, Color(tint, fade * 0.36), 26 * fade)
		draw_arc(c, radius, 0, TAU, 120, Color(Color.WHITE, fade), 4 * fade)
	for i: int in 230:
		var axis := Vector2.from_angle(float(i) * 2.39996)
		var speed := 410.0 + float((i * 97) % 1600)
		var pos := c + (axis * (80 + speed * (1 - exp(-t * 1.85)) * 0.65) + Vector2(0, 175 * t * t)) * unit
		var col := DropCatalog.colour(7, i / 230.0 + t) if rainbow else tint
		if i % 4 == 0:
			col = GOLD
		elif i % 7 == 0:
			col = Color("ff5383")
		elif i % 5 == 0:
			col = ICE
		var end := pos + axis * (9 + speed * 0.085 * fade) * unit
		draw_line(pos, end, Color(col, fade * 0.32), 10 * fade, true)
		draw_line(pos, end, Color(Color.WHITE if i % 2 else col, fade), 3 * fade, true)
		_light(end, Vector2.ONE * (22 + i % 36) * unit, Color(col, fade))


func _confetti(c: Vector2, t: float, tint: Color, unit: float) -> void:
	for i: int in 156:
		var side := 1 if i % 2 else -1
		var time := t - (i % 9) * 0.046
		if time <= 0:
			continue
		var x := 230 + (i * 67 % 570) * (1.0 - exp(-time * 3)) + 35 * sin(time * 6 + i)
		var y := 320 - (670 + i * 113 % 750) * time + 490 * time * time
		var pos := c + Vector2(side * x, y) * unit
		var axis := Vector2.from_angle(i + time * (5 + i % 13))
		var col := [GOLD, tint, Color.WHITE, ICE, Color("ff5383")][i % 5] as Color
		draw_line(pos, pos + axis * unit * (9 + i % 19), col, 2 + 7 * absf(cos(time * 8 + i)), true)
		if i % 6 == 0:
			_light(pos, Vector2.ONE * 52 * unit, col)



func _case(center: Vector2, split: float) -> void:
	if cover:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0b1524"))
	for side: float in [-1.0, 1.0]:
		var scale_factor := 0.51 if cover else (1.0 if entries.is_empty() else minf(size.x / 890.0, size.y / 550.0) * (1.0 + 0.18 * split))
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


## An ascending sweep, a falling sub-bass hit and a short ringing chord.
## Keep the entire cue on the UI bus so volume and mute also apply here.
static var _cue: AudioStreamWAV


func _charge(rate: float = 1.0) -> void:
	if _cue == null:
		var data := PackedByteArray()
		data.resize(24000 * 2)
		for i: int in 24000:
			var t := i / 12000.0 - 0.78
			var sample := 0.0
			if t < 0:
				var u := (t + 0.78) / 0.78
				sample = sin(TAU * (72 * u + 150 * u * u)) * u * u * 0.18
			else:
				var phase := TAU * (48 * t + 6.2 * (1 - exp(-18 * t)))
				sample = (sin(phase) * 0.54 + sin(phase * 2) * 0.22) * exp(-4.9 * t)
				sample += (sin(3297 * t) + sin(4153 * t) + sin(4939 * t)) * 0.053 * exp(-3.9 * t)
			data.encode_s16(i * 2, roundi(sample * 32767))
		_cue = AudioStreamWAV.new()
		_cue.format = AudioStreamWAV.FORMAT_16_BITS
		_cue.mix_rate = 12000
		_cue.data = data
	var player := AudioStreamPlayer.new()
	player.bus = &"UI"
	player.stream = _cue
	player.pitch_scale = rate
	player.volume_db = -5.5
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
