extends TestCase


func test_command_sets_a_control() -> void:
	var sim := Simulation.new()
	check(sim.command("master", true), "accepted")
	check(sim.state.master, "master is on")
	done()


func test_bad_commands_are_refused() -> void:
	var sim := Simulation.new()
	check(not sim.command("airspeed_kt", 100.0), "readings can't be set")
	check(not sim.command("no_such_key", true), "unknown key")
	check(not sim.command("ignition", "SIDEWAYS"), "unknown position")
	check(not sim.command("flaps_lever", 15), "no such detent")
	check(not sim.command("master", "yes"), "wrong type")
	check(not sim.command("throttle", NAN), "not a number")
	done()


func test_ranges_are_clamped() -> void:
	var sim := Simulation.new()
	sim.command("throttle", 4.0)
	near(sim.state.throttle, 1.0, 0.0, "throttle tops out at 1")
	sim.command("trim", -9)
	near(sim.state.trim, -1.0, 0.0, "trim stops at -1")
	done()


func test_a_long_hitch_is_dropped() -> void:
	var sim := Simulation.new()
	check(sim.advance(5.0) == 30, "at most 0.25 s of catch-up")
	check(sim.advance(0.0) == 0, "the rest was discarded")
	done()


func test_looks_are_taken_once() -> void:
	var sim := Simulation.new()
	sim.look("rpm")
	check(sim.take_looks() == (["rpm"] as Array[String]), "one look")
	check(sim.take_looks().is_empty(), "cleared")
	done()


func test_keys() -> void:
	check(AirplaneState.has_key("master") and AirplaneState.is_control("master"), "control")
	check(AirplaneState.has_key("rpm") and not AirplaneState.is_control("rpm"), "reading")
	check(not AirplaneState.has_key("position"), "internals stay hidden")
	var state := AirplaneState.new()
	for key: String in AirplaneState.CONTROLS + AirplaneState.READINGS:
		check(state.get_value(key) != null, key + " has a value")
	done()
