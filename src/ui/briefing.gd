class_name Briefing
extends Control
## What the mission is, before it starts.

signal started
signal left


func setup(mission: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Screen.frame(self, 680)
	column.add_child(Look.label("Mission %d" % int(mission.number), 16, Look.MUTED))
	column.add_child(Look.label(mission.title, 42, Look.AMBER))
	column.add_child(Screen.paragraph(mission.briefing, 20))
	for line: Variant in mission.get("speeds", []):
		column.add_child(Screen.paragraph(str(line), 17))
	column.add_child(Screen.paragraph("Tip: " + mission.tip, 17, Look.MUTED))
	column.add_child(Screen.paragraph("Switches, the ignition key, the fuel selector, and Line Up need the mouse. "
			+ "Throttle (Page Up / Down), mixture (Home / End), flaps (F / V), and trim (T / G) also have keys.",
			17, Look.MUTED))
	column.add_child(Screen.paragraph("The amber glow shows what's next. "
			+ "Clicking a gauge, or the name on a control, counts as checking it.", 17, Look.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var start := Look.button("Start", 22, true)
	start.custom_minimum_size = Vector2(180, 0)
	start.pressed.connect(func() -> void: started.emit())
	row.add_child(start)
	var back := Look.button("Back", 18)
	back.pressed.connect(func() -> void: left.emit())
	row.add_child(back)
	start.grab_focus.call_deferred()
