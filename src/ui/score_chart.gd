class_name ScoreChart
extends Control
## Scores from 1 to 100 in the order they were made, as a line.

var scores: Array = []


func _init(shown: Array = []) -> void:
	scores = shown
	custom_minimum_size.y = 56.0


func _draw() -> void:
	draw_line(Vector2(0.0, size.y - 1.0), Vector2(size.x, size.y - 1.0), F2FTheme.BORDER)
	if scores.is_empty():
		return
	var points := PackedVector2Array()
	for index: int in scores.size():
		points.append(Vector2(6.0 + (size.x - 12.0) * index / maxf(scores.size() - 1.0, 1.0), lerpf(size.y - 6.0, 6.0, float(scores[index]) / 100.0)))
	if points.size() > 1:
		draw_polyline(points, F2FTheme.ACCENT_ALT, 2.0, true)
	draw_circle(points[-1], 4.0, F2FTheme.ACCENT)
