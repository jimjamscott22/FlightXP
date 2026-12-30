class_name Flight
extends Control
## One mission attempt: the view, the panel, the instructor, and the pause menu.

signal finished(outcome: Dictionary)
signal left

var runner: MissionRunner
var panel: Panel172
var paused := false

var _mission: Dictionary = {}
var _reported := false
var _help := Instructor.Help.COACH
var _windshield := Windshield.new()
var _status := Look.label("", 14, Look.INK)
var _speech := PanelContainer.new()
var _caption := Look.label("", 20)
var _reason := Look.label("", 15, Look.MUTED)
var _continue := Look.button("Continue anyway", 15)
var _menu := ColorRect.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	_windshield.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_windshield.clip_contents = true
	column.add_child(_windshield)
	panel = (load("res://src/ui/panel/panel.tscn") as PackedScene).instantiate()
	column.add_child(panel)
	_build_overlay()
	_build_menu()


func begin(mission: Dictionary, help: Instructor.Help) -> void:
	_mission = mission
	_help = help
	_reported = false
	runner = MissionRunner.new()
	runner.start(mission, randi(), help)
	_windshield.state = runner.sim.state
	panel.bind(runner)
	set_paused(false)


func set_paused(on: bool) -> void:
	paused = on
	panel.release_held()
	_menu.visible = on
	if on:
		(_menu.find_child("Resume", true, false) as Button).grab_focus()


func _process(delta: float) -> void:
	if runner == null or paused or _reported:
		return
	runner.advance(delta)
	panel.refresh()
	_show_instructor()
	var seconds := int(runner.sim.time)
	_status.text = "%s    %d:%02d    Esc: pause" % [_mission.title, seconds / 60, seconds % 60]
	if runner.finished:
		_report()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and runner != null and not runner.finished:
		set_paused(not paused)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and runner != null and not runner.finished:
		set_paused(true)


func _show_instructor() -> void:
	var instructor := runner.instructor
	var aside := instructor.notice
	_speech.visible = instructor.caption != "" or aside != ""
	_caption.text = instructor.caption if instructor.caption != "" else aside
	_reason.text = instructor.reason
	if instructor.needs_look:
		var gauge := panel.widget_for(instructor.highlight) is Gauge
		_reason.text = ("Click the glowing gauge to check it. " if gauge
				else "Click the name on the glowing control to check it. ") + instructor.reason
	if aside != "" and instructor.caption != "":
		_reason.text = aside
	_reason.add_theme_color_override("font_color", Look.YELLOW if aside != "" else Look.MUTED)
	_reason.visible = _reason.text != "" and instructor.caption != ""
	if instructor.wants_pause and not _continue.visible:
		panel.release_held()
	_continue.visible = instructor.wants_pause
	_speech.add_theme_stylebox_override("panel", Look.box(Color(Look.INK, 0.90),
			Look.AMBER if instructor.wants_pause else Look.EDGE, 3 if instructor.wants_pause else 1, 6, 12))


func _build_overlay() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Look.box(Color(Look.CREAM, 0.88), Color.TRANSPARENT, 0, 4, 6))
	bar.position = Vector2(10, 10)
	bar.add_child(_status)
	_windshield.add_child(bar)
	_windshield.add_child(_speech)
	_speech.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_speech.anchor_left = 0.14
	_speech.anchor_right = 0.86
	_speech.offset_left = 0
	_speech.offset_right = 0
	_speech.offset_bottom = -10
	_speech.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_speech.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	for line: Label in [_caption, _reason]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(line)
	_continue.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_continue.visible = false
	_continue.pressed.connect(func() -> void: runner.instructor.continue_anyway(runner.referee))
	row.add_child(_continue)


func _build_menu() -> void:
	_menu.color = Color(Look.INK, 0.72)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	add_child(_menu)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(middle)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Look.box(Look.PANEL, Look.EDGE, 2, 6, 24))
	middle.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size.x = 260
	card.add_child(column)
	column.add_child(Look.label("Paused", 28))
	for entry: Array in [["Resume", func() -> void: set_paused(false)],
			["Start over", func() -> void: begin(_mission, _help)],
			["End and grade", _end_now], ["Leave", func() -> void: left.emit()]]:
		var button := Look.button(entry[0], 18, entry[0] == "Resume")
		button.name = (entry[0] as String).replace(" ", "")
		button.pressed.connect(entry[1])
		column.add_child(button)


func _end_now() -> void:
	set_paused(false)
	runner.end_now()
	_report()


func _report() -> void:
	if not _reported:
		_reported = true
		panel.release_held()
		finished.emit(runner.outcome)
