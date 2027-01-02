class_name Panel172
extends PanelContainer
## The instrument panel. Sends commands and shows state. Holds no rules.

var _runner: MissionRunner
var _widgets: Dictionary[String, Control] = {}
var _yoke := YokePad.new()
var _line_up := Look.button("LINE UP", 18)  # dark, so its glow reads like the others
var _checklist := Checklist.new()
var _line_up_next := false


func _ready() -> void:
	add_theme_stylebox_override("panel", Look.box(Look.PANEL, Look.EDGE, 2, 0, 6))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 8)
	add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	columns.add_child(left)
	columns.add_child(_checklist)
	left.add_child(_build_gauges())
	left.add_child(_build_switches())
	left.add_child(_build_levers())


func bind(runner: MissionRunner) -> void:
	_runner = runner
	if runner.mission.get("free", false):
		_checklist.show_keys()
	refresh()


func checklist_shown() -> bool:
	return _checklist.visible


func toggle_checklist() -> void:
	_checklist.visible = not _checklist.visible


## The widget for a control or reading, or null.
func widget_for(key: String) -> Control:
	return _widgets.get(key)


func widget_keys() -> Array[String]:
	return _widgets.keys()


## Lets go of anything the player is holding.
func release_held() -> void:
	for widget: Control in _widgets.values():
		if widget is PanelWidget:
			(widget as PanelWidget).release()


func refresh() -> void:
	if _runner == null:
		return
	var state := _runner.sim.state
	var target := _runner.instructor.highlight
	for key: String in _widgets:
		var widget := _widgets[key] as PanelWidget
		if widget != null and widget != _yoke:
			widget.show_value(state.get_value(key))
			widget.set_highlighted(key == target)
	(_widgets["pitch_deg"] as Gauge).second = state.bank_deg
	(_widgets["turn_rate_dps"] as Gauge).second = state.slip
	_yoke.show_yoke(state.pitch_input, state.roll_input)
	_yoke.set_highlighted(target in ["pitch_input", "roll_input"])
	_line_up.disabled = not state.engine_running or not state.on_ground or state.lined_up
	# It's a Button, not a panel widget, so its glow is drawn on top of it here.
	if _line_up_next or target == "lined_up":
		_line_up.queue_redraw()
	_line_up_next = target == "lined_up"
	_checklist.refresh(_runner.referee, _runner.mission.phases,
			_runner.instructor.help == Instructor.Help.COACH)


func _add(widget: PanelWidget, to: Container) -> PanelWidget:
	_widgets[widget.key] = widget
	widget.commanded.connect(_on_commanded)
	widget.looked.connect(_on_looked)
	to.add_child(widget)
	return widget


func _on_commanded(key: String, value: Variant) -> void:
	if _runner != null:
		_runner.sim.command(key, value)
		refresh()


func _on_looked(key: String) -> void:
	if _runner != null:
		_runner.sim.look(key)


func _dial(key: String, title: String, limits: Vector2, major: float, unit := "", divide_by := 1.0) -> Gauge:
	var gauge := Gauge.new(key, title)
	gauge.min_value = limits.x
	gauge.max_value = limits.y
	gauge.major = major
	gauge.unit = unit
	gauge.divide_by = divide_by
	return gauge


func _build_gauges() -> Container:
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	var airspeed := _dial("airspeed_kt", "AIRSPEED", Vector2(0, 180), 20, "knots")
	airspeed.label_every = 2
	airspeed.green = Vector2(48, 129)
	airspeed.yellow = Vector2(129, 163)
	airspeed.red_line = 163
	var attitude := Gauge.new("pitch_deg", "ATTITUDE")
	attitude.style = Gauge.Style.ATTITUDE
	var altimeter := _dial("altitude_ft", "ALTITUDE", Vector2(0, 5000), 500, "x100 ft", 100)
	altimeter.label_every = 2
	var rpm := _dial("rpm", "RPM", Vector2(0, 3000), 500, "x100", 100)
	rpm.green = Vector2(2100, 2700)
	rpm.red_line = 2700
	rpm.smoothing = 0.05
	var oil_pressure := _dial("oil_pressure_psi", "OIL PRESS", Vector2(0, 120), 20, "psi")
	oil_pressure.green = Vector2(50, 90)
	oil_pressure.red_line = 20
	var oil_temp := _dial("oil_temp_f", "OIL TEMP", Vector2(50, 250), 50, "°F")
	oil_temp.green = Vector2(100, 245)
	oil_temp.red_line = 245
	var vacuum := _dial("vacuum_inhg", "VACUUM", Vector2(0, 8), 1, "in Hg")
	vacuum.green = Vector2(4.5, 5.5)
	var turn := Gauge.new("turn_rate_dps", "TURN")
	turn.style = Gauge.Style.TURN
	var heading := Gauge.new("heading_deg", "HDG")
	heading.style = Gauge.Style.HEADING
	var climb := _dial("vertical_speed_fpm", "CLIMB", Vector2(-2000, 2000), 500, "x100", 100)
	climb.label_every = 2
	climb.start_angle = 40
	climb.sweep = 280
	climb.title_at = Vector2(0.52, -0.06)
	climb.unit_at = Vector2(0.52, 0.2)
	var flow := _dial("fuel_flow_gph", "FLOW", Vector2(0, 20), 5, "gph")
	flow.green = Vector2(0, 12)
	var fuel_left := _dial("fuel_left_gauge", "L FUEL", Vector2(0, 30), 10, "gal")
	fuel_left.red_line = 0
	var fuel_right := _dial("fuel_right_gauge", "R FUEL", Vector2(0, 30), 10, "gal")
	fuel_right.red_line = 0
	var amps := _dial("ammeter_a", "AMPS", Vector2(-60, 60), 20)
	for gauge: Gauge in [airspeed, attitude, altimeter, rpm, oil_pressure, oil_temp, vacuum,
			turn, heading, climb, flow, fuel_left, fuel_right, amps]:
		_add(gauge, grid)
	return grid


func _build_switches() -> Container:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	for entry: Array in [["master", "MASTER"], ["avionics", "AVIONICS"], ["fuel_pump", "PUMP"],
			["beacon", "BEACON"], ["landing_light", "LANDING"], ["taxi_light", "TAXI"],
			["nav_light", "NAV"], ["strobe", "STROBE"]]:
		_add(PanelSwitch.new(entry[0], entry[1]), row)
	_add(PanelSwitch.new("fuel_shutoff_in", "SHUTOFF", ["IN", "OUT"]), row)
	var brake := _add(PanelSwitch.new("parking_brake", "PARK BRAKE", ["SET", "OFF"]), row)
	brake.custom_minimum_size.x = 90  # the longest name
	_add(PanelSwitch.new("belts_fastened", "BELTS", ["ON", "OFF"]), row)
	return row


func _build_levers() -> Container:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 6)
	row.add_child(stack)
	var selectors := HBoxContainer.new()
	selectors.add_theme_constant_override("separation", 6)
	stack.add_child(selectors)
	_add(PanelSelector.new("ignition", "KEY (hold START)", AirplaneState.POSITIONS["ignition"],
			["OFF", "R", "L", "BOTH", "START"]), selectors)
	_add(PanelSelector.new("fuel_selector", "FUEL SELECTOR", AirplaneState.POSITIONS["fuel_selector"],
			["LEFT", "BOTH", "RIGHT"]), selectors)
	_add(PanelSelector.new("flaps_lever", "FLAPS", AirplaneState.POSITIONS["flaps_lever"],
			["UP", "10", "20", "30"]), selectors)
	var levers := HBoxContainer.new()
	levers.add_theme_constant_override("separation", 6)
	stack.add_child(levers)
	_add(PanelLever.new("throttle", "THROTTLE", Vector2(0, 1), ["IDLE", "FULL"]), levers)
	_add(PanelLever.new("mixture", "MIXTURE", Vector2(0, 1), ["CUT-OFF", "RICH"], Look.RED), levers)
	_add(PanelLever.new("trim", "TRIM", Vector2(-1, 1), ["NOSE DOWN", "NOSE UP"]), levers)
	_add(_yoke, row)
	_widgets["roll_input"] = _yoke
	_yoke.size_flags_horizontal = Control.SIZE_SHRINK_END
	_line_up.custom_minimum_size = Vector2(108, 0)
	_line_up.focus_mode = Control.FOCUS_NONE  # so no key presses it by accident
	_line_up.tooltip_text = "Move onto the runway. The engine has to be running."
	_line_up.pressed.connect(func() -> void:
		if _runner != null:
			_runner.sim.line_up())
	_line_up.draw.connect(func() -> void:
		PanelWidget.draw_highlight(_line_up, Rect2(Vector2.ZERO, _line_up.size), _line_up_next,
				Time.get_ticks_msec() / 1000.0))
	_widgets["lined_up"] = _line_up
	row.add_child(_line_up)
	return row
