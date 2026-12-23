extends RefCounted

static func badge(rank: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size.x = 105
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = "[center][font_size=14]" + ("[rainbow freq=0.55 sat=0.7 val=1]MYTHICAL[/rainbow]" if rank == 7 else "[color=#%s]%s[/color]" % [DropCatalog.COLOURS[rank], str(DropCatalog.TIERS[rank]).to_upper()]) + "[/font_size][/center]"
	return label
