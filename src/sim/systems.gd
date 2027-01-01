class_name Systems
extends RefCounted
## Electrics, fuel, engine, flaps, and the gauges that read them.
## Timings are tuned for play. See IMPLEMENTATION_PLAN.md, Task 2.

const LINE_FUEL := 40.0
const PRIMED_AT := 2.95
const FLOODED_AT := 10.0
const FLOOD_CLEAR := 20.0
const CRANK_TIME := 1.0
const STARTER_RPM := 200.0
const LEAN_GRACE := 6.0
const CUT_OFF := 0.05
const WINDMILL_KT := 50.0
const WINDMILL_TIME := 2.0
const MAGNETO_DROP := 100.0
const FLAP_RATE := 5.0
const FLAP_LIMIT_10 := 110.0  ## knots
const FLAP_LIMIT_30 := 85.0
const NEVER_EXCEED := 163.0
const STRAIN_TIME := 3.0


static func full_rpm(airspeed_kt: float) -> float:
	return 2300.0 + 3.3 * airspeed_kt


static func idle_rpm(airspeed_kt: float) -> float:
	return 700.0 + 5.0 * airspeed_kt


func step(state: AirplaneState, dt: float) -> void:
	_feed_lines(state)
	_prime(state, dt)
	if state.engine_running:
		_run(state, dt)
	else:
		_try_to_start(state, dt)
	_turn_propeller(state, dt)
	_move_flaps(state, dt)
	_strain(state, dt)
	_read_gauges(state, dt)


func _tank_has_fuel(state: AirplaneState) -> bool:
	match state.fuel_selector:
		"LEFT": return state.fuel_left_gal > 0.0
		"RIGHT": return state.fuel_right_gal > 0.0
	return state.fuel_left_gal > 0.0 or state.fuel_right_gal > 0.0


func _feed_lines(state: AirplaneState) -> void:
	if state.fuel_shutoff_in and _tank_has_fuel(state):
		state.line_fuel = LINE_FUEL


func _is_priming(state: AirplaneState) -> bool:
	return (state.master and state.fuel_pump and state.mixture >= 0.95
			and state.line_fuel > 0.0 and not state.engine_running)


func _prime(state: AirplaneState, dt: float) -> void:
	if _is_priming(state):
		state.prime_s += dt
		if state.prime_s > FLOODED_AT:
			state.flooded = true
	if not state.flooded:
		return
	state.flood_clear_s = state.flood_clear_s + dt if state.mixture <= CUT_OFF else 0.0
	if state.flood_clear_s >= FLOOD_CLEAR:
		state.flooded = false
		state.flood_clear_s = 0.0
		state.prime_s = PRIMED_AT


func _is_cranking(state: AirplaneState) -> bool:
	return state.master and state.ignition == "START" and not state.engine_running


func _try_to_start(state: AirplaneState, dt: float) -> void:
	state.crank_s = state.crank_s + dt if _is_cranking(state) else 0.0
	if (state.crank_s >= CRANK_TIME and state.prime_s >= PRIMED_AT
			and not state.flooded and state.line_fuel > 0.0):
		_catch(state)
		return
	var can_windmill := (state.airspeed_kt > WINDMILL_KT and state.line_fuel > 0.0
			and state.mixture >= 0.5 and state.ignition != "OFF")
	state.windmill_s = state.windmill_s + dt if can_windmill else 0.0
	if state.windmill_s >= WINDMILL_TIME:
		_catch(state)


func _catch(state: AirplaneState) -> void:
	state.engine_running = true
	state.prime_s = 0.0
	state.crank_s = 0.0
	state.windmill_s = 0.0
	state.lean_after_catch_s = 0.0


func _run(state: AirplaneState, dt: float) -> void:
	state.line_fuel = maxf(state.line_fuel - (1.0 + 1.67 * state.throttle) * dt, 0.0)
	_burn(state, dt)
	var starved := state.mixture <= CUT_OFF
	if state.lean_after_catch_s >= 0.0:
		if state.mixture >= 0.5:
			state.lean_after_catch_s = -1.0
		else:
			state.lean_after_catch_s += dt
		starved = state.lean_after_catch_s > LEAN_GRACE
	if starved or state.line_fuel <= 0.0 or state.ignition == "OFF":
		state.engine_running = false


func _burn(state: AirplaneState, dt: float) -> void:
	if not state.fuel_shutoff_in:
		return
	var gallons := (10.0 * state.power_fraction + 1.0) * dt / 3600.0
	match state.fuel_selector:
		"LEFT":
			state.fuel_left_gal = maxf(state.fuel_left_gal - gallons, 0.0)
		"RIGHT":
			state.fuel_right_gal = maxf(state.fuel_right_gal - gallons, 0.0)
		_:
			# Half from each; what one tank can't give comes from the other.
			var left := minf(gallons / 2.0, state.fuel_left_gal)
			var right := minf(gallons - left, state.fuel_right_gal)
			left = minf(gallons - right, state.fuel_left_gal)
			state.fuel_left_gal -= left
			state.fuel_right_gal -= right


func _turn_propeller(state: AirplaneState, dt: float) -> void:
	var idle := idle_rpm(state.airspeed_kt)
	var full := full_rpm(state.airspeed_kt)
	var one_magneto := state.ignition == "L" or state.ignition == "R"
	var target := 0.0
	if state.engine_running:
		target = idle + state.throttle * (full - idle)
		if one_magneto:
			target -= MAGNETO_DROP
	elif state.airspeed_kt > WINDMILL_KT:
		target = 8.0 * state.airspeed_kt
	elif _is_cranking(state):
		target = STARTER_RPM
	state.rpm += (target - state.rpm) * (1.0 - exp(-dt / 0.5))
	state.power_fraction = 0.0
	if state.engine_running:
		var power := (state.rpm ** 2 - idle ** 2) / (full ** 2 - idle ** 2)
		var mix := 1.0
		if state.mixture < 0.6:
			mix = clampf(remap(state.mixture, CUT_OFF, 0.6, 0.3, 1.0), 0.3, 1.0)
		state.power_fraction = clampf(power, 0.0, 1.0) * mix * (0.95 if one_magneto else 1.0)


func _move_flaps(state: AirplaneState, dt: float) -> void:
	if state.master and not state.flaps_jammed:
		state.flaps_deg = move_toward(state.flaps_deg, state.flaps_lever, FLAP_RATE * dt)


## Too fast for too long breaks things.
func _strain(state: AirplaneState, dt: float) -> void:
	var flap_limit := INF
	if state.flaps_deg > 10.0:
		flap_limit = FLAP_LIMIT_30
	elif state.flaps_deg > 0.0:
		flap_limit = FLAP_LIMIT_10
	state.flap_strain_s = state.flap_strain_s + dt if state.airspeed_kt > flap_limit else 0.0
	if state.flap_strain_s >= STRAIN_TIME:
		state.flaps_jammed = true
	state.overspeed_s = state.overspeed_s + dt if state.airspeed_kt > NEVER_EXCEED else 0.0
	if state.overspeed_s >= STRAIN_TIME:
		state.broken_up = true


func _read_gauges(state: AirplaneState, dt: float) -> void:
	if state.engine_running:
		state.fuel_flow_gph = 10.0 * state.power_fraction + 1.0
	else:
		state.fuel_flow_gph = 8.0 if _is_priming(state) else 0.0
	var oil_target := 60.0 if state.engine_running else 0.0
	state.oil_pressure_psi += (oil_target - state.oil_pressure_psi) * (1.0 - exp(-dt / 5.0))
	var temp_target := 180.0 if state.engine_running else 60.0
	state.oil_temp_f += (temp_target - state.oil_temp_f) * (1.0 - exp(-dt / 120.0))
	state.vacuum_inhg = 5.0 if state.rpm > 900.0 else 0.0
	state.fuel_left_gauge = state.fuel_left_gal if state.master else 0.0
	state.fuel_right_gauge = state.fuel_right_gal if state.master else 0.0
	if not state.master:
		state.ammeter_a = 0.0
	else:
		state.ammeter_a = 5.0 if state.engine_running else -10.0
