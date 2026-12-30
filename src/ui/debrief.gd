class_name Debrief
extends Control
## The grade, and the reason behind every point.

signal retried
signal left

const REMARKS: Array[String] = [
	"The airplane survived. Let's build on that.",
	"She runs. A few loose ends, but she runs.",
	"Good work. Tidy, with a wrinkle or two.",
	"By the book. The book is flattered.",
]
const MARKS: Dictionary[String, String] = {
	"done": "[x]", "late": "[~]", "fixed": "[~]", "missed": "[!]", "event": " * ", "pending": "[ ]",
}
const EXPLAIN: Dictionary[String, String] = {
	"late": "Done out of order. ", "fixed": "Fixed after a reminder. ", "missed": "Not done. ",
}


func setup(mission: Dictionary, outcome: Dictionary, is_best: bool) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Screen.frame(self, 1120)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 40)
	sides.custom_minimum_size.y = 620
	column.add_child(sides)
	var summary := VBoxContainer.new()
	summary.custom_minimum_size.x = 300
	summary.add_theme_constant_override("separation", 10)
	sides.add_child(summary)
	summary.add_child(Look.label("Debrief", 16, Look.MUTED))
	summary.add_child(Screen.paragraph(mission.title, 30, Look.AMBER))
	summary.add_child(Look.label(str(outcome.grade), 96))
	summary.add_child(Stars.new(outcome.stars, 24))
	summary.add_child(Screen.paragraph(outcome.crash_reason if outcome.crash_reason != ""
			else REMARKS[outcome.stars], 18))
	var seconds := int(outcome.seconds)
	summary.add_child(Look.label("Time %d:%02d%s" % [seconds / 60, seconds % 60,
			"   New best!" if is_best else ""], 15, Look.MUTED))
	var retry := Look.button("Retry", 20, true)
	retry.pressed.connect(func() -> void: retried.emit())
	summary.add_child(retry)
	var back := Look.button("Logbook", 18)
	back.pressed.connect(func() -> void: left.emit())
	summary.add_child(back)
	retry.grab_focus.call_deferred()
	_add_lines(sides, outcome.lines)


func _add_lines(sides: Container, lines: Array) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sides.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	var lost := lines.filter(func(line: Dictionary) -> bool:
		return line.points_lost > 0.0 or line.result == "event")
	if lost.is_empty():
		list.add_child(Look.label("Points lost: none", 22, Look.GREEN))
	else:
		list.add_child(Look.label("Points lost", 22))
	for line: Dictionary in lost:
		var cost := "" if line.result == "event" else "    -%.1f" % line.points_lost
		list.add_child(Screen.paragraph(line.text + cost, 17,
				Look.RED if line.result in ["missed", "event"] else Look.YELLOW))
		list.add_child(Screen.paragraph(EXPLAIN.get(line.result, "") + line.why, 15, Look.MUTED))
	list.add_child(Look.label("Timeline", 22))
	for line: Dictionary in lines:
		var color := Look.CREAM
		match line.result:
			"late", "fixed": color = Look.YELLOW
			"missed", "event": color = Look.RED
		var at := int(line.time)
		list.add_child(Screen.paragraph("%d:%02d  %s %s" % [at / 60, at % 60, MARKS[line.result], line.text], 15, color))
