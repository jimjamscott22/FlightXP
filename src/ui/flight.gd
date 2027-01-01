class_name Flight
extends Control
## One attempt: the view, the panel, the instructor, and the pause menu.

signal finished(outcome: Dictionary)
signal left
signal settings_changed

const LOOK_KEYS: Dictionary[Key, String] = {KEY_Q: "left", KEY_E: "right", KEY_S: "behind"}
const CHECKLIST_KEY := KEY_C

var runner: MissionRunner
var panel: Panel172
var paused := false
var world: World
var flight_input := FlightInput.new()
var sounds := SoundBoard.new()
var settings: Dictionary = {}  ## the player's choices; set before begin()

var _mission: Dictionary = {}
var _reported := false
var _help := Instructor.Help.COACH
var _view := Control.new()
var _nose := Nose.new()
var _held: Dictionary = {}
var _title := Look.label("Paused", 28)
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
	_build_view(column)
	panel = (load("res://src/ui/panel/panel.tscn") as PackedScene).instantiate()
	column.add_child(panel)
	_build_overlay()
	_build_menu()
	add_child(sounds)


## Flying for its own sake: no checklist, no grade.
func begin_free() -> void:
	begin(MissionRunner.FREE_FLIGHT, Instructor.Help.SPEAK)


func begin(mission: Dictionary, help: Instructor.Help) -> void:
	_mission = mission
	_help = help
	_reported = false
	runner = MissionRunner.new()
	runner.start(mission, randi(), help)
	_nose.state = runner.sim.state
	flight_input.invert_pitch = settings.get("invert_pitch", false)
	flight_input.turn_assist = settings.get("turn_assist", true)
	sounds.silence()
	panel.bind(runner)
	world.follow(runner.sim.state)
	_show_menu_for("Paused")
	set_paused(false)


func set_paused(on: bool) -> void:
	paused = on
	panel.release_held()
	_release_keys()
	sounds.set_paused(on)
	_menu.visible = on
	if on:
		(_menu.find_child("Resume", true, false) as Button).grab_focus()


func _process(delta: float) -> void:
	if runner == null or paused or _reported:
		return
	_apply(flight_input.update(_held, runner.sim.state, delta))
	runner.advance(delta)
	_look_around()
	panel.refresh()
	_show_instructor()
	sounds.update(runner.sim.state, _caption.text if _speech.visible else "")
	var seconds := int(runner.sim.time)
	_status.text = "%s    %d:%02d    Esc: pause" % [_mission.title, seconds / 60, seconds % 60]
	if runner.finished:
		_report()


## Flight keys are taken here, before a button can use an arrow to move focus.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or runner == null:
		return
	var code := key.keycode
	if not key.pressed:
		_held.erase(code)
		return
	if paused or _reported:
		return
	if code == CHECKLIST_KEY:
		if not key.echo:
			panel.toggle_checklist()
	elif code in FlightInput.KEYS or LOOK_KEYS.has(code):
		_held[code] = true
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and runner != null and not runner.finished and not _reported:
		set_paused(not paused)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and runner != null and not runner.finished:
		set_paused(true)


func _apply(commands: Dictionary) -> void:
	for control: String in commands:
		runner.sim.command(control, commands[control])


func _release_keys() -> void:
	_held.clear()
	var released := flight_input.release_all()
	if runner != null:
		_apply(released)


func _look_around() -> void:
	world.look_direction = "forward"
	for code: Key in LOOK_KEYS:
		if _held.has(code):
			world.look_direction = LOOK_KEYS[code]
	_nose.visible = world.look_direction == "forward"
	world.follow(runner.sim.state)


func _build_view(column: Container) -> void:
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.clip_contents = true
	column.add_child(_view)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(container)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	world = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	viewport.add_child(world)
	_nose.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(_nose)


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
	_view.add_child(bar)
	_view.add_child(_speech)
	# Over the sky, so it never hides the runway. Narrow enough to clear the status bar.
	_speech.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_speech.anchor_left = 0.23
	_speech.anchor_right = 0.77
	_speech.offset_left = 0
	_speech.offset_right = 0
	_speech.offset_top = 10
	_speech.offset_bottom = 10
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
	column.custom_minimum_size.x = 340
	card.add_child(column)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	for entry: Array in [["Resume", func() -> void: set_paused(false)],
			["Start over", func() -> void: begin(_mission, _help)],
			["End and grade", _end_now], ["Leave", func() -> void: left.emit()]]:
		var button := Look.button(entry[0], 18, entry[0] == "Resume")
		button.name = (entry[0] as String).replace(" ", "")
		button.pressed.connect(entry[1])
		column.add_child(button)
	for entry: Array in [["invert_pitch", "Invert pitch", false], ["turn_assist", "Turn assist", true]]:
		var choice := CheckButton.new()
		choice.name = entry[0]
		choice.text = entry[1]
		choice.set_meta("unset", entry[2])
		choice.toggled.connect(_on_choice.bind(entry[0]))
		column.add_child(choice)


func _on_choice(on: bool, setting: String) -> void:
	if settings.get(setting) == on:
		return
	settings[setting] = on
	flight_input.invert_pitch = settings.get("invert_pitch", false)
	flight_input.turn_assist = settings.get("turn_assist", true)
	settings_changed.emit()


## The same card pauses the game and reports a crash in Free Flight.
func _show_menu_for(title: String, crashed := false) -> void:
	var free: bool = _mission.get("free", false)
	_title.text = title
	(_menu.find_child("Resume", true, false) as Button).visible = not crashed
	(_menu.find_child("Endandgrade", true, false) as Button).visible = not free
	for setting: String in ["invert_pitch", "turn_assist"]:
		var choice := _menu.find_child(setting, true, false) as CheckButton
		choice.visible = not crashed
		choice.set_pressed_no_signal(settings.get(setting, choice.get_meta("unset")))


func _end_now() -> void:
	set_paused(false)
	runner.end_now()
	_report()


func _report() -> void:
	if _reported:
		return
	_reported = true
	panel.release_held()
	_release_keys()
	sounds.silence()
	if _mission.get("free", false):
		_show_menu_for(runner.outcome.crash_reason, true)
		_menu.visible = true
		(_menu.find_child("Startover", true, false) as Button).grab_focus()
	else:
		finished.emit(runner.outcome)
