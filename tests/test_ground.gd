extends TestCase
## Wheels, takeoff, touchdowns, and moving between the pad and the runway.

const FT := 3.28084


func _on_runway() -> Simulation:
	var sim := Simulation.new()
	start_engine(sim)
	sim.command("parking_brake", false)
	sim.command("throttle", 0.0)
	sim.line_up()
	return sim


## Full power, nose up at the given speed. Returns how it left the ground.
func _take_off(sim: Simulation, rotate_at: float, seconds := 60.0) -> Dictionary:
	var pilot := ScriptedPilot.new()
	pilot.sim = sim
	var from := sim.state.east_ft
	sim.command("throttle", 1.0)
	for i in roundi(seconds / Simulation.TICK):
		if sim.state.airspeed_kt >= rotate_at:
			pilot.hold_pitch(deg_to_rad(8.0))
		sim.tick()
		if not sim.state.on_ground and sim.state.airspeed_kt > 30.0:
			return {"lifted": true, "feet": sim.state.east_ft - from, "knots": sim.state.airspeed_kt}
	return {"lifted": false, "feet": sim.state.east_ft - from, "knots": sim.state.airspeed_kt}


func test_parked_stays_put() -> void:
	var sim := Simulation.new()
	var start := sim.state.position
	sim.run_for(10.0)
	check(sim.state.position.distance_to(start) < 0.01, "moved %s m" % sim.state.position.distance_to(start))
	near(sim.state.altitude_ft, 0.0, 0.2, "height")
	near(sim.state.airspeed_kt, 0.0, 0.05, "airspeed")
	check(sim.state.on_ground, "on its wheels")
	done()


func test_starts_on_the_pad() -> void:
	var sim := Simulation.new()
	near(sim.state.east_ft, 30.0 * FT, 1.0, "just past the threshold")
	near(sim.state.north_ft, -45.0 * FT, 1.0, "beside the runway")
	near(sim.state.heading_deg, 90.0, 0.01, "facing east")
	done()


func test_takeoff_roll() -> void:
	var sim := _on_runway()
	var result := _take_off(sim, 55.0)
	check(result.lifted, "got airborne")
	near(result.feet, 1000.0, 250.0, "ground roll")
	done()


func test_parking_brake_takeoff() -> void:
	var normal := _take_off(_on_runway(), 55.0)
	var sim := _on_runway()
	sim.command("parking_brake", true)
	sim.command("throttle", 1100.0 / 1600.0)
	var from := sim.state.east_ft
	sim.run_for(10.0)
	check(absf(sim.state.east_ft - from) < 10.0, "held at run-up power: %s ft" % (sim.state.east_ft - from))
	var dragged := _take_off(sim, 55.0)
	check(dragged.feet > 10.0, "creeps at full power")
	check(not dragged.lifted or dragged.feet > 2.0 * normal.feet,
			"needs far more runway: %s ft against %s" % [dragged.feet, normal.feet])
	done()


func test_full_flap_takeoff() -> void:
	var clean := _take_off(_on_runway(), 40.0)
	var sim := _on_runway()
	sim.command("flaps_lever", 30)
	sim.run_for(7.0)
	var flapped := _take_off(sim, 40.0)
	check(clean.lifted and flapped.lifted, "both flew")
	check(flapped.knots < clean.knots - 3.0, "lifts early: %s against %s" % [flapped.knots, clean.knots])
	done()


func test_rudder_steers_on_the_ground() -> void:
	var sim := _on_runway()
	sim.command("throttle", 0.4)
	sim.command("rudder_input", 0.5)
	sim.run_for(8.0)
	check(sim.state.heading_deg > 100.0, "right rudder turns right: %s" % sim.state.heading_deg)
	done()


func test_brakes_stop_the_roll() -> void:
	var sim := _on_runway()
	sim.command("throttle", 0.6)
	sim.run_for(14.0)
	check(sim.state.airspeed_kt > 15.0, "rolling: %s" % sim.state.airspeed_kt)
	sim.command("throttle", 0.0)
	sim.command("wheel_brakes", true)
	sim.run_for(20.0)
	near(sim.state.airspeed_kt, 0.0, 0.05, "stopped")
	check(sim.state.pitch_deg > -3.0 and absf(sim.state.bank_deg) < 1.0, "still upright")
	done()


func test_touchdown_is_recorded_once() -> void:
	var sim := Simulation.new()
	sim.place(300.0, 0.0, 5.0, 90.0, 65.0, 4.0)
	sim.run_for(15.0)
	check(sim.state.touchdown_count == 1, "one touchdown, got %d" % sim.state.touchdown_count)
	if sim.state.touchdown_count == 1:
		var touchdown: Dictionary = sim.state.touchdowns[0]
		check(touchdown.fpm > 0.0 and touchdown.fpm < 900.0, "sink rate %s" % touchdown.fpm)
		check(touchdown.east_ft > 900.0, "where it happened")
		near(touchdown.north_ft, 0.0, 5.0, "on the centerline")
		near(touchdown.bank_deg, 0.0, 1.0, "level")
		check(touchdown.airspeed_kt > 30.0, "with some speed")
	check(sim.state.on_ground, "down")
	done()


func test_line_up_rules() -> void:
	var sim := Simulation.new()
	check(not sim.line_up(), "refused with the engine off")
	start_engine(sim)
	check(sim.line_up(), "allowed on the ground with the engine running")
	near(sim.state.north_ft, 0.0, 0.1, "on the centerline")
	near(sim.state.east_ft, 30.0 * FT, 0.5, "30 m past the threshold")
	near(sim.state.heading_deg, 90.0, 0.01, "heading 090")
	check(not sim.line_up(), "refused a second time")
	var flying := Simulation.new()
	start_engine(flying)
	flying.place(0.0, 0.0, 300.0, 90.0, 80.0, 2.0)
	check(not flying.line_up(), "refused in the air")
	done()


func test_clear_runway_after_landing() -> void:
	var sim := Simulation.new()
	start_engine(sim)
	check(not sim.clear_runway(), "refused before any landing")
	sim.command("throttle", 0.0)
	sim.place(300.0, 0.0, 6.0, 90.0, 55.0, 4.0)
	sim.run_for(6.0)
	check(sim.state.airspeed_kt > 5.0, "still rolling")
	check(not sim.clear_runway(), "refused while rolling")
	sim.command("wheel_brakes", true)
	sim.run_for(30.0)
	check(sim.clear_runway(), "allowed once stopped")
	check(sim.state.cleared_runway, "noted")
	near(sim.state.north_ft, -45.0 * FT, 1.0, "back on the pad")
	check(not sim.clear_runway(), "only once")
	done()


func test_the_tail_stops_the_nose() -> void:
	var sim := _on_runway()
	sim.command("throttle", 1.0)
	sim.command("pitch_input", 1.0)
	var highest := 0.0
	for i in roundi(30.0 / Simulation.TICK):
		sim.tick()
		if not sim.state.on_ground:
			break
		highest = maxf(highest, sim.state.pitch_deg)
	check(not sim.state.on_ground, "still flies off")
	check(highest > 8.0 and highest < 16.0, "the tail touches first: %s degrees" % highest)
	done()
