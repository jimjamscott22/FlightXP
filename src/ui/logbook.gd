class_name Logbook
extends Control
## The first screen: pick a mission, see your best.

signal chosen(mission: Dictionary)
signal free_chosen

const LATER: Array[String] = ["", "Up We Go", "Back to Earth", "Once Around", "It's Gotten Quiet"]


func setup(missions: Array[Dictionary], progress: Progress, notice: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Screen.frame(self, 760)
	column.add_child(Look.label("FlightXP", 54, Look.AMBER))
	column.add_child(Screen.paragraph("Fly a Cessna 172 the way its pilot would. Forget something, and the airplane will remember.", 18))
	column.add_child(Screen.paragraph("A game, not flight training. Never use it to fly a real aircraft.", 14, Look.MUTED))
	if notice != "":
		column.add_child(Screen.paragraph(notice, 15, Look.YELLOW))
	column.add_child(Look.label("Logbook", 24))
	var first: Button
	for number in range(1, 6):
		var mission: Dictionary = {}
		for candidate in missions:
			if int(candidate.number) == number:
				mission = candidate
		var button := _add_row(column, number, mission, progress)
		if first == null and not button.disabled:
			first = button
	var free := Look.button("Free Flight", 19)
	free.custom_minimum_size = Vector2(300, 46)
	free.alignment = HORIZONTAL_ALIGNMENT_LEFT
	free.pressed.connect(func() -> void: free_chosen.emit())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	row.add_child(free)
	row.add_child(Look.label("Always open. Nothing is graded.", 15, Look.MUTED))
	if first != null:
		first.grab_focus.call_deferred()


func _add_row(column: Container, number: int, mission: Dictionary, progress: Progress) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	var name_text: String = mission.get("title", LATER[number - 1])
	var button := Look.button(name_text, 19)
	button.custom_minimum_size = Vector2(300, 46)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = mission.is_empty() or not progress.is_unlocked(number)
	row.add_child(button)
	if mission.is_empty():
		row.add_child(Look.label("Not built yet", 15, Look.MUTED))
	elif button.disabled:
		row.add_child(Look.label("Locked: earn a star on the mission before", 15, Look.MUTED))
	else:
		button.pressed.connect(func() -> void: chosen.emit(mission))
		var best := progress.best(mission.id)
		row.add_child(Stars.new(best.stars))
		row.add_child(Look.label("Best grade %d" % best.grade if progress.has_flown(mission.id)
				else "Not flown yet", 15, Look.MUTED))
	return button
