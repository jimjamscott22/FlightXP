extends TestCase
## Keys to controls.


func _airborne() -> AirplaneState:
	var state := AirplaneState.new()
	state.on_ground = false
	return state


func test_keys_ease_in_and_out() -> void:
	var input := FlightInput.new()
	var state := _airborne()
	near(input.update({KEY_RIGHT: true}, state, 0.3).roll_input, 0.5, 0.001, "half at 0.3 s")
	near(input.update({KEY_RIGHT: true}, state, 0.3).roll_input, 1.0, 0.001, "full at 0.6 s")
	near(input.update({}, state, 0.15).roll_input, 0.5, 0.001, "easing back")
	near(input.update({}, state, 0.15).roll_input, 0.0, 0.001, "centered 0.3 s after release")
	check(not input.update({}, state, 0.1).has("roll_input"), "then leaves the yoke to the mouse")
	done()


func test_down_arrow_raises_nose() -> void:
	var input := FlightInput.new()
	check(input.update({KEY_DOWN: true}, _airborne(), 0.2).pitch_input > 0.0, "down arrow is back")
	var inverted := FlightInput.new()
	inverted.invert_pitch = true
	check(inverted.update({KEY_DOWN: true}, _airborne(), 0.2).pitch_input < 0.0, "unless inverted")
	done()


func test_focus_lost_releases_everything() -> void:
	var input := FlightInput.new()
	var state := _airborne()
	input.update({KEY_DOWN: true, KEY_RIGHT: true, KEY_X: true, KEY_B: true}, state, 0.6)
	var released := input.release_all()
	near(released.pitch_input, 0.0, 0.0, "pitch")
	near(released.roll_input, 0.0, 0.0, "roll")
	near(released.rudder_input, 0.0, 0.0, "rudder")
	check(released.wheel_brakes == false, "brakes")
	near(input.update({}, state, 0.01).get("roll_input", 0.0), 0.0, 0.0, "and it stays let go")
	done()


func test_manual_rudder_beats_assist() -> void:
	var input := FlightInput.new()
	var state := _airborne()
	for slip: float in [-0.2, 0.0, 0.2]:
		state.sideslip_rad = slip
		check(input.update({KEY_Z: true}, state, 0.6).rudder_input < 0.0, "Z is left at sideslip %s" % slip)
	done()


func test_turn_assist_steps_on_the_ball() -> void:
	var input := FlightInput.new()
	var state := _airborne()
	state.sideslip_rad = 0.1
	near(input.update({}, state, 0.1).rudder_input, 0.3, 0.001, "three times the sideslip")
	input.turn_assist = false
	near(input.update({}, state, 0.1).rudder_input, 0.0, 0.0, "centers when switched off")
	check(not input.update({}, state, 0.1).has("rudder_input"), "then stays out of the way")
	var taxiing := FlightInput.new()
	var ground := AirplaneState.new()
	ground.sideslip_rad = 0.1
	near(taxiing.update({}, ground, 0.1).get("rudder_input", 0.0), 0.0, 0.0, "no help on the ground")
	done()


func test_levers_and_brakes() -> void:
	var input := FlightInput.new()
	var state := _airborne()
	state.throttle = 0.5
	state.mixture = 0.5
	var commands := input.update({KEY_PAGEUP: true, KEY_END: true, KEY_G: true}, state, 0.2)
	near(commands.throttle, 0.6, 0.001, "page up adds power")
	near(commands.mixture, 0.4, 0.001, "end leans")
	near(commands.trim, 0.05, 0.001, "G trims nose up")
	check(input.update({KEY_PAGEDOWN: true}, state, 0.2).throttle < 0.5, "page down")
	check(input.update({KEY_HOME: true}, state, 0.2).mixture > 0.5, "home enriches")
	check(input.update({KEY_T: true}, state, 0.2).trim < 0.0, "T trims nose down")
	check(input.update({KEY_B: true}, state, 0.1).wheel_brakes == true, "brakes on")
	check(input.update({}, state, 0.1).wheel_brakes == false, "and off")
	done()


func test_flaps_move_one_notch_per_press() -> void:
	var input := FlightInput.new()
	var state := _airborne()
	check(input.update({KEY_V: true}, state, 0.1).flaps_lever == 10, "V lowers")
	state.flaps_lever = 10
	check(not input.update({KEY_V: true}, state, 0.1).has("flaps_lever"), "once per press")
	input.update({}, state, 0.1)
	check(input.update({KEY_V: true}, state, 0.1).flaps_lever == 20, "again")
	input.update({}, state, 0.1)
	check(input.update({KEY_F: true}, state, 0.1).flaps_lever == 0, "F raises")
	done()
