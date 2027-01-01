extends TestCase


func _running() -> Simulation:
	var sim := Simulation.new()
	start_engine(sim)
	return sim


func _crank(sim: Simulation, seconds: float) -> void:
	sim.command("ignition", "START")
	sim.run_for(seconds)


func test_correct_start() -> void:
	var sim := _running()
	check(sim.state.engine_running, "running")
	near(sim.state.rpm, 860, 30, "idle rpm")
	near(sim.state.vacuum_inhg, 0.0, 0.0, "no vacuum below 900 rpm")
	sim.run_for(15.0)
	check(sim.state.oil_pressure_psi > 50, "oil pressure came up")
	check(sim.state.ammeter_a > 0, "charging")
	done()


func test_no_prime_no_start() -> void:
	var sim := Simulation.new()
	sim.command("fuel_shutoff_in", true)
	sim.command("master", true)
	_crank(sim, 5.0)
	check(not sim.state.engine_running, "not running")
	near(sim.state.rpm, 200, 1, "starter rpm")
	done()


func test_flooded_engine() -> void:
	var sim := Simulation.new()
	for key: String in ["fuel_shutoff_in", "master", "fuel_pump"]:
		sim.command(key, true)
	sim.command("mixture", 1.0)
	sim.run_for(11.0)
	sim.command("fuel_pump", false)
	sim.command("mixture", 0.0)
	_crank(sim, 3.0)
	check(not sim.state.engine_running, "flooded engine won't start")
	sim.command("ignition", "OFF")
	sim.run_for(20.1)
	_crank(sim, 1.5)
	check(sim.state.engine_running, "starts after clearing")
	done()


func test_master_off_no_starter() -> void:
	var sim := Simulation.new()
	_crank(sim, 1.0)
	near(sim.state.rpm, 0, 0, "nothing turns")
	done()


func test_shutoff_out_quits_at_idle() -> void:
	var sim := _running()
	sim.command("throttle", 0.0)
	sim.command("fuel_shutoff_in", false)
	sim.run_for(38.0)
	check(sim.state.engine_running, "still running at 38 s")
	sim.run_for(4.0)
	check(not sim.state.engine_running, "quit by 42 s")
	near(sim.state.rpm, 0, 25, "propeller winds down")
	done()


func test_shutoff_out_quits_at_full_power() -> void:
	var sim := _running()
	sim.command("throttle", 1.0)
	sim.command("fuel_shutoff_in", false)
	sim.run_for(13.0)
	check(sim.state.engine_running, "still running at 13 s")
	sim.run_for(4.0)
	check(not sim.state.engine_running, "quit by 17 s")
	done()


func test_one_magneto_drop() -> void:
	var sim := _running()
	sim.command("throttle", (1800.0 - 700.0) / 1600.0)
	sim.run_for(5.0)
	near(sim.state.rpm, 1800, 5, "run-up rpm")
	sim.command("ignition", "R")
	sim.run_for(3.0)
	near(sim.state.rpm, 1700, 15, "drop on one magneto")
	done()


func test_mixture_cutoff_stops_engine() -> void:
	var sim := _running()
	sim.command("mixture", 0.0)
	sim.run_for(1.0)
	check(not sim.state.engine_running, "stopped")
	done()


func test_key_off_stops_engine() -> void:
	var sim := _running()
	sim.command("ignition", "OFF")
	sim.run_for(0.1)
	check(not sim.state.engine_running, "stopped")
	done()


func test_catch_needs_mixture() -> void:
	var sim := Simulation.new()
	for key: String in ["fuel_shutoff_in", "master", "fuel_pump"]:
		sim.command(key, true)
	sim.command("mixture", 1.0)
	sim.run_for(4.0)
	sim.command("mixture", 0.0)
	_crank(sim, 1.5)
	check(sim.state.engine_running, "caught")
	sim.command("ignition", "BOTH")
	sim.run_for(5.0)
	check(sim.state.engine_running, "a person gets a few seconds")
	sim.run_for(1.5)
	check(not sim.state.engine_running, "died without mixture")
	done()


func test_master_off_in_flight() -> void:
	var sim := _running()
	check(sim.state.fuel_left_gauge > 20, "gauge works with power")
	sim.command("master", false)
	sim.command("flaps_lever", 10)
	sim.run_for(5.0)
	check(sim.state.engine_running, "engine doesn't need the master")
	near(sim.state.fuel_left_gauge, 0, 0, "gauge dead")
	near(sim.state.flaps_deg, 0, 0, "flaps don't move")
	sim.command("master", true)
	sim.run_for(3.0)
	near(sim.state.flaps_deg, 10, 0.01, "flaps move with power")
	done()


func test_empty_selected_tank() -> void:
	var sim := _running()
	sim.command("throttle", 1.0)
	sim.command("fuel_selector", "LEFT")
	sim.state.fuel_left_gal = 0.0
	sim.place(0.0, 0.0, 1500.0, 90.0, 90.0, 0.0)
	sim.run_for(18.0)
	check(not sim.state.engine_running, "left tank is dry")
	check(sim.state.rpm > 500, "propeller windmills")
	sim.command("fuel_selector", "BOTH")
	sim.run_for(5.0)
	check(sim.state.engine_running, "restarts in the air")
	done()


func test_fuel_burns_evenly_on_both() -> void:
	var sim := _running()
	var left := sim.state.fuel_left_gal
	sim.run_for(60.0)
	check(sim.state.fuel_left_gal < left, "burning")
	near(sim.state.fuel_left_gal, sim.state.fuel_right_gal, 0.001, "even")
	done()


func test_one_dry_tank_on_both_burns_full_flow_from_the_other() -> void:
	for dry: String in ["fuel_left_gal", "fuel_right_gal"]:
		var full := "fuel_right_gal" if dry == "fuel_left_gal" else "fuel_left_gal"
		var sim := _running()
		sim.command("throttle", 1.0)
		sim.run_for(5.0)
		sim.state.set(dry, 0.0)
		sim.state.set(full, 20.0)
		sim.run_for(60.0)
		near(20.0 - float(sim.state.get(full)), sim.state.fuel_flow_gph / 60.0, 0.002, dry + " dry")
	done()
