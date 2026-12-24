class_name Crosshair
extends Control
## The player's crosshair, drawn from [PlaySettings]: four lines whose gap follows the spread of the weapon (unless
## they want it still), a dot, and a fading hit marker.

const HIT_TIME: float = 0.25

## Redrawn only when it opens, closes or marks a hit.
var gap: float = 4.0:
	set(value):
		if not is_equal_approx(value, gap):
			gap = value
			if PlaySettings.is_on(PlaySettings.MOVES):
				queue_redraw()
var hit_time: float = 0.0
var hit_color: Color = Color.WHITE


func _process(delta: float) -> void:
	if hit_time > 0.0:
		hit_time = maxf(hit_time - delta, 0.0)
		queue_redraw()


## Pixels between the middle and each line.
func opening() -> float:
	var still := PlaySettings.value(PlaySettings.GAP)
	return still if not PlaySettings.is_on(PlaySettings.MOVES) else maxf(gap + still - float(PlaySettings.RANGES[PlaySettings.GAP][0]), 0.0)


func _draw() -> void:
	var c := (size / 2.0).round()
	var thickness := PlaySettings.value(PlaySettings.THICKNESS)
	var length := PlaySettings.value(PlaySettings.LENGTH)
	var open := opening()
	var t := thickness / 2.0
	var parts: Array[Rect2] = []
	if length > 0.0:
		parts = [Rect2(c.x - t, c.y - open - length, thickness, length), Rect2(c.x - t, c.y + open, thickness, length),
			Rect2(c.x - open - length, c.y - t, length, thickness), Rect2(c.x + open, c.y - t, length, thickness)]
	if PlaySettings.is_on(PlaySettings.DOT):
		parts.append(Rect2(c.x - t, c.y - t, thickness, thickness))
	var color := PlaySettings.crosshair_colour()
	if PlaySettings.is_on(PlaySettings.OUTLINE):
		for part: Rect2 in parts:
			draw_rect(part.grow(1.0), Color(0.0, 0.0, 0.0, color.a))
	for part: Rect2 in parts:
		draw_rect(part, color)
	if hit_time > 0.0:
		var hit := Color(hit_color, clampf(hit_time / HIT_TIME, 0.0, 1.0))
		for direction: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + direction * 6.0, c + direction * 13.0, hit, 2.0)
