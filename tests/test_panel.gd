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


func _panel_widgets() -> Array[PanelWidget]:
	var found: Array[PanelWidget] = []
	for key in _flight.panel.widget_keys():
		var widget := _flight.panel.widget_for(key) as PanelWidget
		if widget != null and widget not in found:  # the yoke is listed twice
			found.append(widget)
	return found


func test_panel_writing_is_big_enough_to_read() -> void:
	await _open()
	var small: Array[String] = []
	for widget in _panel_widgets():
		# Names of controls and their positions are read most; dial markings can be smaller.
		var least := 12 if widget is Gauge or widget is PanelLever else 14
		for word in widget.words():
			if word.text != "" and word.px < least:
				small.append("%s '%s' %d" % [widget.key, word.text, word.px])
	check(small.is_empty(), "%d too small, such as %s" % [small.size(), small.slice(0, 5)])
	for free: bool in [false, true]:
		if free:
			_flight.begin_free()
			await _frames(3)
		for node: Node in _flight.panel.find_children("*", "Label", true, false):
			var label := node as Label
			var px := label.get_theme_font_size("font_size")
			check(px >= 15, "checklist '%s' is %d" % [label.text, px])
	await _close()
	done()


func test_panel_writing_fits_and_stays_apart() -> void:
	await _open()
	var font := _flight.panel.get_theme_default_font()
	var wrong: Dictionary[String, bool] = {}
	for widget in _panel_widgets():
		var gauge := widget as Gauge
		# The heading card turns, so its letters are checked all the way round.
		var turns := range(0, 360, 5) if gauge != null and gauge.style == Gauge.Style.HEADING else [null]
		for turn: Variant in turns:
			if turn != null:
				gauge._shown = float(turn)
			var words := widget.words().filter(func(word: PanelWidget.Words) -> bool: return word.text != "")
			for i in words.size():
				var box: Rect2 = words[i].box(font)
				var inside := Rect2(Vector2.ZERO, widget.size).grow(-1).encloses(box)
				if gauge != null:  # a round face, not a rectangle
					for corner: Vector2 in [box.position, box.end,
							Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)]:
						inside = inside and corner.distance_to(widget.size / 2.0) <= gauge.face_radius() + 2.0
				if not inside:
					wrong["%s '%s' runs off" % [widget.key, words[i].text]] = true
				for j in range(i + 1, words.size()):
					if box.intersects(words[j].box(font)):
						wrong["%s '%s' hits '%s'" % [widget.key, words[i].text, words[j].text]] = true
	check(wrong.is_empty(), "%d: %s" % [wrong.size(), wrong.keys()])
	await _close()
	done()


## Nobody scrolls a list of keys in mid-air.
func test_free_flight_keys_all_show() -> void:
	await _open()
	_flight.begin_free()
	await _frames(3)
	var list := _flight.panel._checklist
	check(list._rows.size.y <= list._scroll.size.y,
			"the list is %d px in a %d px space" % [list._rows.size.y, list._scroll.size.y])
	await _close()
	done()
