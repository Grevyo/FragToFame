class_name MoneyChart
extends Control
## Money that came in and went out, month by month: two bars for each, and the amounts when the mouse is over them.

const HEIGHT: float = 170.0
const LABELS: float = 22.0

## Each: {label, came, went}.
var months: Array[Dictionary] = []


func _init(shown: Array[Dictionary] = []) -> void:
	months = shown
	custom_minimum_size.y = HEIGHT


func _draw() -> void:
	var most := 1.0
	for month: Dictionary in months:
		most = maxf(most, maxf(float(month["came"]), float(month["went"])))
	var font := get_theme_default_font()
	var width := size.x / maxi(months.size(), 1)
	var floor_y := size.y - LABELS
	draw_line(Vector2(0.0, floor_y), Vector2(size.x, floor_y), F2FTheme.BORDER)
	for index: int in months.size():
		var left := index * width
		var bar := minf(width * 0.32, 26.0)
		var middle := left + width / 2.0
		for part: Array in [["came", F2FTheme.ACCENT_ALT, -bar - 1.0], ["went", F2FTheme.ACCENT, 1.0]]:
			var tall := float(months[index][part[0]]) / most * (floor_y - 6.0)
			draw_rect(Rect2(middle + float(part[2]), floor_y - tall, bar, tall), part[1] as Color)
		draw_string(font, Vector2(left, size.y - 5.0), str(months[index]["label"]), HORIZONTAL_ALIGNMENT_CENTER, width, 12, F2FTheme.TEXT_MUTED)


func _get_tooltip(at: Vector2) -> String:
	var index := floori(at.x / maxf(size.x / maxi(months.size(), 1), 1.0))
	if index < 0 or index >= months.size():
		return ""
	return "%s: %s in, %s out" % [months[index]["label"], CareerCatalog.format_money(int(months[index]["came"])), CareerCatalog.format_money(int(months[index]["went"]))]
