extends TestCase

var _flight: Flight


func _open() -> void:
	var mission := DataLoader.new().load_mission("res://data/missions/1_wake_her_up.json")
	_flight = (load("res://src/ui/flight.tscn") as PackedScene).instantiate()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.size = Vector2i(1280, 720)
	root.add_child(_flight)
	_flight.begin(mission, Instructor.Help.COACH)
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _close() -> void:
	_flight.queue_free()
	await _frames(1)


func _mouse(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = at
	event.global_position = at
	_flight.get_viewport().push_input(event, true)


func _click(at: Vector2) -> void:
	_mouse(at, true)
	_mouse(at, false)


func _state() -> AirplaneState:
	return _flight.runner.sim.state


func test_every_control_has_a_widget() -> void:
	await _open()
	var needed: Array[String] = []
	for key in AirplaneState.CONTROLS:
		if key not in ["pitch_input", "roll_input", "rudder_input", "wheel_brakes"]:
			needed.append(key)
	var loader := DataLoader.new()
	for file: String in DirAccess.get_files_at("res://data/procedures"):
		var procedure := loader.load_procedure("res://data/procedures/" + file)
		for step in procedure.steps:
			needed.append(step.control)
		if procedure.next_control != "":
			needed.append(procedure.next_control)
	for key in needed:
		var widget := _flight.panel.widget_for(key)
		check(widget != null, "widget for " + key)
		if widget != null:
			var rect := widget.get_global_rect()
			check(rect.size.x > 20 and rect.size.y > 20, key + " is big enough to click")
			check(Rect2(0, 0, 1280, 720).encloses(rect), "%s is on screen: %s" % [key, rect])
	await _close()
	done()


func test_widgets_do_not_overlap() -> void:
	await _open()
	var keys := _flight.panel.widget_keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			var a := _flight.panel.widget_for(keys[i])
			var b := _flight.panel.widget_for(keys[j])
			if a != b:
				check(not a.get_global_rect().grow(-1).intersects(b.get_global_rect().grow(-1)),
						"%s and %s overlap" % [keys[i], keys[j]])
	await _close()
	done()


func test_clicking_sends_a_command() -> void:
	await _open()
	var widget := _flight.panel.widget_for("master") as PanelWidget
	_click(widget.get_global_transform() * widget.body_rect().get_center())
	check(_state().master, "master is on")
	_click(widget.get_global_transform() * widget.body_rect().get_center())
	check(not _state().master, "and off again")
	await _close()
	done()


func test_clicking_a_label_only_looks() -> void:
	await _open()
	var widget := _flight.panel.widget_for("fuel_selector") as PanelWidget
	_click(widget.get_global_transform() * Vector2(widget.size.x / 2.0, 6))
	check(_state().fuel_selector == "RIGHT", "the control didn't move")
	check("fuel_selector" in _flight.runner.sim.take_looks(), "but it was checked")
	await _close()
	done()


func test_clicking_a_gauge_looks() -> void:
	await _open()
	_click(_flight.panel.widget_for("rpm").get_global_rect().get_center())
	check("rpm" in _flight.runner.sim.take_looks(), "looked at rpm")
	await _close()
	done()


func test_key_springs_back() -> void:
	await _open()
	var key := _flight.panel.widget_for("ignition") as PanelSelector
	var at := key.get_global_transform() * key.option_rect("START").get_center()
	_mouse(at, true)
	check(_state().ignition == "START", "held at Start")
	_mouse(at, false)
	check(_state().ignition == "BOTH", "springs back to Both")
	_mouse(at, true)
	_flight.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(_state().ignition == "BOTH", "springs back when the window loses focus")
	await _close()
	done()


func test_wheel_moves_a_lever() -> void:
	await _open()
	var lever := _flight.panel.widget_for("throttle")
	_mouse(lever.get_global_rect().get_center(), true, MOUSE_BUTTON_WHEEL_UP)
	near(_state().throttle, 0.05, 0.001, "one notch")
	await _close()
	done()


func test_pause_stops_everything() -> void:
	await _open()
	_flight.set_paused(true)
	var before := _flight.runner.sim.time
	var widget := _flight.panel.widget_for("master") as PanelWidget
	_click(widget.get_global_transform() * widget.body_rect().get_center())
	await _frames(5)
	near(_flight.runner.sim.time, before, 0.0, "the clock stops")
	check(not _state().master, "the panel is out of reach")
	await _close()
	done()


func test_line_up_button_needs_an_engine() -> void:
	await _open()
	check((_flight.panel.widget_for("lined_up") as Button).disabled, "off while the engine is off")
	start_engine(_flight.runner.sim)
	await _frames(2)
	check(not (_flight.panel.widget_for("lined_up") as Button).disabled, "on once it runs")
	await _close()
	done()


func test_the_view_gets_enough_room() -> void:
	await _open()
	var height := _flight._view.size.y
	check(height >= 720 * 0.45, "the view is at least 45%% of the screen: %s px" % height)
	_flight.begin_free()
	await _frames(3)
	height = _flight._view.size.y
	check(height >= 720 * 0.45, "and in Free Flight: %s px" % height)
	await _close()
	done()


## The runway is below the horizon, which is halfway down the view.
func test_the_coach_stays_above_the_horizon() -> void:
	await _open()
	_flight.set_process(false)  # so the words below aren't replaced
	var view := _flight._view.get_global_rect()
	var loader := DataLoader.new()
	for file: String in DirAccess.get_files_at("res://data/procedures"):
		for step in loader.load_procedure("res://data/procedures/" + file).steps:
			# The most the box ever holds: the warning, why, how to check, and the button.
			var instructor := _flight.runner.instructor
			instructor.caption = step.catch_line if step.catch_line != "" else step.text
			instructor.reason = step.why
			instructor.needs_look = step.kind == "look"
			instructor.highlight = step.control
			instructor.wants_pause = true
			_flight._show_instructor()
			await _frames(3)
			var box := _flight._speech.get_global_rect()
			check(box.position.y >= view.position.y and box.end.y <= view.get_center().y,
					"%s: coach is above the horizon: %s in %s" % [step.id, box, view])
			check(not box.intersects(_flight._status.get_parent().get_global_rect()),
					"%s: coach is clear of the status bar: %s" % [step.id, box])
	await _close()
	done()


## Amber already means "on" or "selected", so "do this next" needs its own colour.
func test_the_next_step_has_its_own_colour() -> void:
	await _open()
	var next: Label
	for node: Node in _flight.panel.find_children("*", "Label", true, false):
		if (node as Label).text.begins_with("[>]"):
			next = node
	check(next != null, "the checklist marks the next step")
	if next != null:
		var colour := next.get_theme_color("font_color")
		for other: Color in [Look.AMBER, Look.GREEN, Look.YELLOW, Look.RED, Look.CREAM]:
			check(not colour.is_equal_approx(other), "not a colour that means something else: %s" % colour)
	await _close()
	done()
