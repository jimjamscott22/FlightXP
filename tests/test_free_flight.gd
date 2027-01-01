extends TestCase
## Free Flight, and keyboard flying through the real screens.

const SAVE := "user://test_free_flight.json"

var _main: Main


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count := 3) -> void:
	for i in count:
		await _tree().process_frame


func _open() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	_main = (load("res://src/ui/main.tscn") as PackedScene).instantiate()
	_main.save_path = SAVE
	_tree().root.size = Vector2i(1280, 720)
	_tree().root.add_child(_main)
	await _frames()
	await _press("Play")


func _close() -> void:
	_main.queue_free()
	await _frames()


func _button(text: String) -> Button:
	for node: Node in _main.find_children("*", "Button", true, false):
		if (node as Button).text == text and (node as Button).is_visible_in_tree():
			return node
	return null


func _press(text: String) -> void:
	var button := _button(text)
	check(button != null and not button.disabled, "there is a '%s' button" % text)
	if button != null:
		button.pressed.emit()
	await _frames()


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	_main.get_viewport().push_input(event, true)


func _flight() -> Flight:
	return _main.screen as Flight


func _words() -> String:
	var all := ""
	for node: Node in _main.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree():
			all += (node as Label).text + "\n"
	return all


func test_free_flight_starts_ready_to_go() -> void:
	await _open()
	await _press("Free Flight")
	check(_main.screen is Flight, "flying")
	var state := _flight().runner.sim.state
	check(state.engine_running, "engine already running")
	near(state.rpm, 1000.0, 30.0, "warming up")
	near(state.north_ft, -147.6, 2.0, "on the pad")
	check(_words().contains("Page Up"), "the keys are listed")
	await _frames(30)
	check(not _flight().runner.finished, "nothing ends it")
	check(state.engine_running, "still running")
	await _close()
	done()


func test_keys_fly_the_airplane() -> void:
	await _open()
	await _press("Free Flight")
	var sim := _flight().runner.sim
	_key(KEY_DOWN, true)
	_key(KEY_PAGEUP, true)
	await _tree().create_timer(0.4).timeout
	check(sim.state.pitch_input > 0.3, "yoke back: %s" % sim.state.pitch_input)
	check(sim.state.throttle > 0.25, "power up: %s" % sim.state.throttle)
	_flight().notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(_flight().paused, "paused on focus loss")
	near(sim.state.pitch_input, 0.0, 0.0, "yoke released")
	_flight().set_paused(false)
	var throttle := sim.state.throttle
	await _frames(5)
	near(sim.state.pitch_input, 0.0, 0.0, "no key is stuck")
	near(sim.state.throttle, throttle, 0.0, "nor the throttle")
	await _close()
	done()


func test_looking_and_the_checklist_key() -> void:
	await _open()
	await _press("Free Flight")
	_key(KEY_Q, true)
	await _frames()
	check(_flight().world.look_direction == "left", "Q looks left")
	_key(KEY_Q, false)
	await _frames()
	check(_flight().world.look_direction == "forward", "and back")
	check(_flight().panel.checklist_shown(), "shown")
	_key(KEY_C, true)
	_key(KEY_C, false)
	check(not _flight().panel.checklist_shown(), "C hides it")
	await _close()
	done()


func test_flight_settings_are_kept() -> void:
	await _open()
	await _press("Free Flight")
	_flight().set_paused(true)
	await _frames()
	_button("Invert pitch").button_pressed = true
	_button("Turn assist").button_pressed = false
	await _frames()
	await _press("Leave")
	await _press("Free Flight")
	check(_flight().flight_input.invert_pitch, "still inverted")
	check(not _flight().flight_input.turn_assist, "assist still off")
	var progress := Progress.new()
	progress.load_from(SAVE)
	check(progress.settings.get("invert_pitch") == true, "saved")
	await _close()
	done()


func test_crashing_offers_another_go() -> void:
	await _open()
	await _press("Free Flight")
	_flight().runner.sim.state.broken_up = true
	await _frames()
	check(_main.screen is Flight, "no debrief for Free Flight")
	check(_words().contains("broke up"), "says why")
	check(_button("End and grade") == null, "nothing to grade")
	await _press("Start over")
	check(not _flight().runner.finished, "flying again")
	await _press_leave()
	check(_main.screen is Logbook, "and out")
	check(_main.progress.best("free_flight").grade == 0, "nothing recorded")
	await _close()
	done()


func _press_leave() -> void:
	_flight().set_paused(true)
	await _frames()
	await _press("Leave")


func test_heading_dial_turns_the_short_way() -> void:
	var gauge := Gauge.new("heading_deg", "HEADING")
	gauge.style = Gauge.Style.HEADING
	_tree().root.add_child(gauge)
	gauge.show_value(359.0)
	await _tree().create_timer(1.5).timeout
	gauge.show_value(1.0)
	await _tree().process_frame
	await _tree().process_frame
	var shown := gauge.shown()
	check(shown > 350.0 or shown < 10.0, "went through north, not south: %s" % shown)
	gauge.queue_free()
	await _tree().process_frame
	done()


func test_heading_dial_settles_on_the_heading() -> void:
	var gauge := Gauge.new("heading_deg", "HEADING")
	gauge.style = Gauge.Style.HEADING
	for heading: float in [90.0, 92.0]:  # a long swing, then a small correction
		gauge.show_value(heading)
		for frame in 180:
			gauge._process(1.0 / 60.0)
		near(gauge.shown(), heading, 0.1, "card reads %s" % heading)
	gauge.free()
	done()
