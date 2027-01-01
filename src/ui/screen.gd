class_name Screen
extends RefCounted
## Layout shared by the logbook, briefing, and debrief.


## Fills a screen with the panel color and returns a centered column to fill.
static func frame(on: Control, width: float) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = Look.PANEL_DARK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	on.add_child(back)
	var stripe := ColorRect.new()
	stripe.color = Look.AMBER
	stripe.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	stripe.offset_right = 10
	on.add_child(stripe)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	on.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	return column


static func paragraph(text: String, size: int, color := Look.CREAM) -> Label:
	var made := Look.label(text, size, color)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made
