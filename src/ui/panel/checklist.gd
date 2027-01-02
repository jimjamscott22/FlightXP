class_name Checklist
extends PanelContainer
## Shows the current phase's steps and how each one went.

const MARKS: Dictionary[String, String] = {
	"done": "[x]", "late": "[~]", "fixed": "[~]", "missed": "[!]", "pending": "[ ]",
}

var _heading := Look.label("", 20, Look.AMBER)
var _progress := Look.label("", 15, Look.MUTED)
var _rows := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _shown_phase: Procedure
var _labels: Dictionary[String, Label] = {}
var _next := ""


func _init() -> void:
	custom_minimum_size = Vector2(312, 0)
	add_theme_stylebox_override("panel", Look.box(Look.FACE, Look.EDGE, 2, 4, 12))
	var column := VBoxContainer.new()
	add_child(column)
	column.add_child(_heading)
	column.add_child(_progress)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 5)
	_scroll.add_child(_rows)
	column.add_child(_scroll)


## Free Flight has no checklist, so the space lists the keys instead.
func show_keys() -> void:
	_shown_phase = null
	_labels.clear()
	_heading.text = "Free Flight"
	_progress.text = "Nothing is graded. Have fun."
	for row in _rows.get_children():
		row.queue_free()
	_rows.add_theme_constant_override("separation", 2)  # so every key shows at once
	for text: String in ["Brake off, Line Up, full power. Lift the nose at 55 knots.",
			"Arrows: yoke (down raises the nose)", "Z / X: rudder", "Page Up / Down: throttle",
			"Home / End: mixture", "F / V: flaps up / down", "T / G: trim nose down / up",
			"B: wheel brakes", "Hold Q / E / S: look left, right, back", "C: hide this    Esc: pause"]:
		var row := Look.label(text, 16)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(row)


func refresh(referee: Referee, phase_ids: Array, coach: bool) -> void:
	var phase := referee.current_phase()
	if phase == null:
		return
	if phase != _shown_phase:
		_build(phase, phase_ids)
	var expected := referee.expected_step()
	var next := expected.id if expected != null and coach else ""
	for step in phase.steps:
		var result: String = referee.results.get(Referee.key_of(phase, step), "pending")
		var row := _labels[step.id]
		var color := Look.CREAM
		match result:
			"done": color = Look.GREEN
			"late", "fixed": color = Look.YELLOW
			"missed": color = Look.RED
		var mark := "[>]" if step.id == next and result == "pending" else MARKS[result]
		if mark == "[>]":
			color = Look.NEXT
		row.text = "%s %s%s" % [mark, step.text, "  (click to check)" if step.kind == "look" else ""]
		row.add_theme_color_override("font_color", color)
	if next != _next:
		_next = next
		if next != "":
			_scroll.ensure_control_visible(_labels[next])


func _build(phase: Procedure, phase_ids: Array) -> void:
	_shown_phase = phase
	_next = ""
	_heading.text = phase.title
	_progress.text = "Checklist %d of %d%s" % [phase_ids.find(phase.id) + 1, phase_ids.size(),
			", in order" if phase.ordered else ", any order"]
	_labels.clear()
	for row in _rows.get_children():
		row.queue_free()
	_rows.add_theme_constant_override("separation", 5)
	for step in phase.steps:
		var row := Look.label("", 17)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(row)
		_labels[step.id] = row
