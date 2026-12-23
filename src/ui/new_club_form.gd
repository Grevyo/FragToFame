class_name NewClubForm
extends GridContainer
## Name, region and colour of a club a manager starts ([OwnClub]).

var name_edit := LineEdit.new()
var region_option := OptionButton.new()
var colour_button := ColorPickerButton.new()


func _init() -> void:
	columns = 2
	add_theme_constant_override(&"h_separation", 16)
	add_theme_constant_override(&"v_separation", 8)
	name_edit.max_length = OwnClub.NAME_LENGTH.y
	name_edit.custom_minimum_size.x = 280
	for region: String in CareerCatalog.REGIONS:
		region_option.add_item(CareerCatalog.region_name(region))
	colour_button.color = Color("2f7fd0")
	colour_button.edit_alpha = false
	colour_button.custom_minimum_size.y = 34
	for field: Array in [["Club name", name_edit], ["Plays in", region_option], ["Colour", colour_button]]:
		add_child(UIFactory.label(str(field[0]), &"MutedLabel"))
		add_child(field[1] as Control)


func choose_region(region_id: String) -> void:
	region_option.select(maxi(CareerCatalog.REGIONS.keys().find(region_id), 0))


func values() -> Dictionary:
	return {"name": name_edit.text, "region_id": CareerCatalog.REGIONS.keys()[region_option.selected], "colour": colour_button.color.to_html(false)}
