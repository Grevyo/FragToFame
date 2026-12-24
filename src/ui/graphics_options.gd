class_name GraphicsOptions
extends VBoxContainer
## The list of graphics options ([VideoSettings]), as shown in Settings and in a match's pause menu. Every change is
## saved at once and told to whoever shows the picture.

signal changed

const FIELD_WIDTH: float = 205.0

var options: Dictionary = {}:
	set(value):
		options = value
		_show()
var config_path: String = VideoSettings.FILE
var quality: OptionButton
var controls: Dictionary[String, Control] = {}
var _brightness: Label


func _init(path: String = VideoSettings.FILE) -> void:
	config_path = path
	add_theme_constant_override(&"separation", 10)
	quality = _dropdown(VideoSettings.QUALITY_NAMES)
	quality.set_item_disabled(VideoSettings.QUALITY.size(), true)
	quality.item_selected.connect(set_quality)
	_line("Quality").add_child(quality)
	for choice: Array in VideoSettings.CHOICES:
		var key := str(choice[0])
		var dropdown := _dropdown(choice[2] as Array)
		dropdown.item_selected.connect(func(index: int) -> void: use({key: index}))
		_line(str(choice[1])).add_child(dropdown)
		controls[key] = dropdown
	var row := _line("Brightness")
	var slider := HSlider.new()
	slider.min_value = VideoSettings.EXPOSURE.x
	slider.max_value = VideoSettings.EXPOSURE.y
	slider.step = 5
	slider.custom_minimum_size.x = 142
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: use({"exposure": int(value)}))
	row.add_child(slider)
	controls["exposure"] = slider
	_brightness = UIFactory.label("")
	row.add_child(_brightness)
	options = VideoSettings.read(config_path)


func set_quality(level: int) -> void:
	if level < VideoSettings.QUALITY.size():
		use(VideoSettings.QUALITY[level])


func reset() -> void:
	use(VideoSettings.DEFAULTS)


## Changes some options, saves them all and says so.
func use(values: Dictionary) -> void:
	options.merge(values, true)
	_show()
	if VideoSettings.write(options, config_path) != OK:
		push_warning("Could not save graphics settings")
	changed.emit()


func _show() -> void:
	if _brightness == null:
		return
	for key: String in controls:
		if key == "exposure":
			(controls[key] as HSlider).set_value_no_signal(options[key])
		else:
			(controls[key] as OptionButton).select(options[key])
	_brightness.text = "%d%%" % options["exposure"]
	quality.select(VideoSettings.quality_of(options))


func _line(title: String) -> HBoxContainer:
	var row := UIFactory.hbox(12)
	add_child(row)
	var label := UIFactory.label(title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _dropdown(labels: Array) -> OptionButton:
	var dropdown := OptionButton.new()
	dropdown.custom_minimum_size.x = FIELD_WIDTH
	for caption: String in labels:
		dropdown.add_item(caption)
	return dropdown
