extends TestCase
## Things that break the airplane, and what counts as a crash.


func _at_speed(knots: float, flaps: float, seconds: float) -> AirplaneState:
	var state := AirplaneState.new()
	state.airspeed_kt = knots
	state.flaps_deg = flaps
	state.flaps_lever = int(flaps)
	var systems := Systems.new()
	for i in roundi(seconds / Simulation.TICK):
		systems.step(state, Simulation.TICK)
	return state


func test_flap_overspeed() -> void:
	check(_at_speed(95.0, 20.0, 3.1).flaps_jammed, "95 knots with flaps 20 jams them")
	check(not _at_speed(95.0, 20.0, 2.9).flaps_jammed, "not before three seconds")
	check(not _at_speed(105.0, 10.0, 5.0).flaps_jammed, "105 knots with flaps 10 is fine")
	check(_at_speed(115.0, 10.0, 3.1).flaps_jammed, "115 is not")
	check(not _at_speed(140.0, 0.0, 5.0).flaps_jammed, "flaps up have no limit here")
	done()


func test_jammed_flaps_stay_put() -> void:
	var state := _at_speed(95.0, 20.0, 3.1)
	state.master = true
	state.flaps_lever = 0
	state.airspeed_kt = 60.0
	var systems := Systems.new()
	for i in 600:
		systems.step(state, Simulation.TICK)
	near(state.flaps_deg, 20.0, 0.001, "stuck where they were")
	done()


func test_never_exceed() -> void:
	check(_at_speed(165.0, 0.0, 3.1).broken_up, "broke up")
	check(not _at_speed(165.0, 0.0, 2.9).broken_up, "not before three seconds")
	check(not _at_speed(160.0, 0.0, 10.0).broken_up, "160 is allowed")
	done()


## An airplane that has just touched down, well, on the runway.
func _landed(changes := {}) -> AirplaneState:
	var state := AirplaneState.new()
	var touchdown := {"fpm": 120.0, "east_ft": 900.0, "north_ft": 0.0, "airspeed_kt": 55.0,
			"bank_deg": 0.0, "pitch_deg": 4.0}
	touchdown.merge(changes, true)
	state.touchdowns.append(touchdown)
	state.touchdown_count = 1
	return state


func _reason(state: AirplaneState, fields_allowed := false) -> String:
	return CrashRules.check(state, WorldData.load_world(), fields_allowed)


func test_crash_reasons() -> void:
	var broken := _landed()
	broken.broken_up = true
	var reasons: Array[String] = [
		_reason(_landed({"fpm": 701.0})),
		_reason(_landed({"bank_deg": -16.0})),
		_reason(_landed({"pitch_deg": -3.5})),
		_reason(_landed({"north_ft": 900.0})),
		_reason(broken),
	]
	for i in reasons.size():
		check(reasons[i] != "", "case %d is a crash" % i)
		check(reasons.count(reasons[i]) == 1, "case %d has its own message" % i)
	check(_reason(_landed({"fpm": 650.0})) == "", "firm but fine")
	check(_reason(_landed({"north_ft": 200.0})) == "", "on the grass beside the runway is not a crash")
	check(_reason(_landed({"east_ft": 5900.0})) == "", "just past the end is still the airport")
	check(_reason(_landed({"east_ft": 6100.0})) != "", "past the grounds is a crash")
	check(_reason(_landed({"east_ft": -1100.0})) != "", "short of the grounds too")
	check(_reason(AirplaneState.new()) == "", "a parked airplane hasn't crashed")
	done()


func test_fields_count_only_when_allowed() -> void:
	var field: Dictionary = WorldData.load_world().fields[0]
	var state := _landed({"east_ft": field.east_m * 3.28084, "north_ft": field.north_m * 3.28084})
	check(_reason(state) != "", "a field is off the airport")
	check(_reason(state, true) == "", "unless fields are allowed")
	done()


func test_falling_out_of_the_sky_is_a_crash() -> void:
	var sim := Simulation.new()
	sim.place(300.0, 0.0, 120.0, 90.0, 60.0, -30.0)
	var reason := ""
	for i in roundi(20.0 / Simulation.TICK):
		sim.tick()
		reason = _reason(sim.state)
		if reason != "":
			break
	check(reason != "", "noticed")
	done()


func test_upside_down_on_the_ground_is_a_crash() -> void:
	var state := AirplaneState.new()
	state.position = Vector3(0, 100, -0.1)
	state.bank_deg = 178.0
	check(_reason(state) != "", "noticed without a wheel touching")
	done()


func test_a_crash_ends_the_mission() -> void:
	var mission := DataLoader.new().load_mission("res://data/missions/1_wake_her_up.json")
	var runner := MissionRunner.new()
	runner.start(mission, 1, Instructor.Help.QUIET)
	runner.sim.state.broken_up = true
	runner.advance(Simulation.TICK)
	check(runner.finished, "over")
	if runner.finished:
		check(runner.outcome.crash_reason != "", "with a reason")
		check(runner.outcome.stars == 0, "and no stars")
		check(not runner.outcome.lines.is_empty(), "but a full debrief")
	done()


func test_rough_handling_on_the_ground_is_not_a_crash() -> void:
	var sim := Simulation.new()
	start_engine(sim)
	sim.command("parking_brake", false)
	sim.line_up()
	sim.command("pitch_input", -1.0)
	sim.command("throttle", 1.0)
	for i in roundi(30.0 / Simulation.TICK):
		sim.tick()
		if _reason(sim.state) != "":
			break
	check(_reason(sim.state) == "", "pushing forward under power: " + _reason(sim.state))
	done()
