extends TestCase
## The flight model against the numbers in IMPLEMENTATION_PLAN.md, Task 9.

const FT := 3.28084


func _flying(knots: float, height_m := 600.0, pitch := 3.0) -> ScriptedPilot:
	var sim := Simulation.new()
	start_engine(sim)
	sim.place(0.0, 0.0, height_m, 90.0, knots, pitch)
	var pilot := ScriptedPilot.new()
	pilot.sim = sim
	return pilot


func _fly(pilot: ScriptedPilot, seconds: float, each_tick: Callable) -> void:
	for i in roundi(seconds / Simulation.TICK):
		each_tick.call()
		pilot.sim.tick()


## Settles for a minute, then averages over the next half minute.
func _average(pilot: ScriptedPilot, each_tick: Callable) -> Dictionary:
	_fly(pilot, 60.0, each_tick)
	var state := pilot.sim.state
	var from_height := state.altitude_ft
	var distance_ft := 0.0
	var speed := 0.0
	var ticks := roundi(30.0 / Simulation.TICK)
	for i in ticks:
		each_tick.call()
		var east := state.east_ft
		var north := state.north_ft
		pilot.sim.tick()
		distance_ft += Vector2(state.east_ft - east, state.north_ft - north).length()
		speed += state.airspeed_kt
	return {
		"airspeed": speed / ticks,
		"climb_fpm": (state.altitude_ft - from_height) * 2.0,
		"glide_ratio": distance_ft / maxf(from_height - state.altitude_ft, 0.01),
	}


func _climb_rate(knots: float, flaps: int) -> Dictionary:
	var pilot := _flying(knots)
	pilot.sim.command("throttle", 1.0)
	pilot.sim.command("flaps_lever", flaps)
	pilot.sim.state.flaps_deg = flaps
	return _average(pilot, func() -> void:
		pilot.hold_speed(knots)
		pilot.hold_heading(90.0))


func _glide(knots: float) -> Dictionary:
	var pilot := _flying(knots, 1500.0, -3.0)
	pilot.sim.command("ignition", "OFF")
	return _average(pilot, func() -> void:
		pilot.hold_speed(knots)
		pilot.hold_heading(90.0))


func test_placing_sets_the_readings() -> void:
	var sim := Simulation.new()
	sim.place(100.0, 200.0, 300.0, 180.0, 90.0, 2.0)
	var state := sim.state
	near(state.heading_deg, 180.0, 0.01, "heading")
	near(state.pitch_deg, 2.0, 0.01, "pitch")
	near(state.bank_deg, 0.0, 0.01, "bank")
	near(state.airspeed_kt, 90.0, 0.01, "airspeed")
	near(state.east_ft, 100.0 * FT, 0.1, "east")
	near(state.north_ft, 200.0 * FT, 0.1, "north")
	near(state.altitude_ft, (300.0 - 1.13) * FT, 0.5, "height above the parked height")
	check(not state.on_ground, "in the air")
	done()


func test_controls_move_the_airplane_the_right_way() -> void:
	var pitch := _flying(90.0)
	pitch.sim.command("pitch_input", 0.5)
	pitch.sim.run_for(1.0)
	check(pitch.sim.state.pitch_deg > 5.0, "yoke back raises the nose: %s" % pitch.sim.state.pitch_deg)

	var roll := _flying(90.0)
	roll.sim.command("roll_input", 0.5)
	roll.sim.run_for(2.0)
	check(roll.sim.state.bank_deg > 10.0, "yoke right banks right: %s" % roll.sim.state.bank_deg)
	check(roll.sim.state.turn_rate_dps > 0.5, "and turns right: %s" % roll.sim.state.turn_rate_dps)

	var yaw := _flying(90.0)
	yaw.sim.command("rudder_input", 0.5)
	yaw.sim.run_for(1.0)
	check(yaw.sim.state.heading_deg > 91.0, "right rudder yaws right: %s" % yaw.sim.state.heading_deg)
	check(yaw.sim.state.slip < -0.1, "and the ball swings left: %s" % yaw.sim.state.slip)

	var trimmed := _flying(90.0)
	trimmed.sim.command("trim", 0.5)
	trimmed.sim.run_for(2.0)
	var plain := _flying(90.0)
	plain.sim.run_for(2.0)
	check(trimmed.sim.state.pitch_deg > plain.sim.state.pitch_deg + 2.0, "nose-up trim raises the nose")
	done()


func test_climb() -> void:
	var result := _climb_rate(74.0, 0)
	near(result.airspeed, 74.0, 2.0, "held the speed")
	near(result.climb_fpm, 730.0, 100.0, "climb rate")
	done()


func test_full_flap_climb() -> void:
	var result := _climb_rate(60.0, 30)
	near(result.airspeed, 60.0, 2.0, "held the speed")
	check(result.climb_fpm < 450.0, "climbs poorly: %s" % result.climb_fpm)
	done()


func test_best_glide() -> void:
	var best_speed := 0
	var best_ratio := 0.0
	for knots in range(60, 77, 2):
		var ratio: float = _glide(knots).glide_ratio
		if ratio > best_ratio:
			best_ratio = ratio
			best_speed = knots
	near(best_speed, 68.0, 4.0, "best glide speed")
	done()


func test_glide_ratio() -> void:
	var result := _glide(68.0)
	near(result.airspeed, 68.0, 2.0, "held the speed")
	near(result.glide_ratio, 9.0, 1.0, "glide ratio")
	done()


func test_top_speed() -> void:
	var pilot := _flying(110.0)
	pilot.sim.command("throttle", 1.0)
	var height := pilot.sim.state.altitude_ft
	var result := _average(pilot, func() -> void:
		pilot.hold_height(height)
		pilot.hold_heading(90.0))
	near(result.climb_fpm, 0.0, 60.0, "level")
	near(result.airspeed, 122.0, 6.0, "top speed")
	done()


func test_downwind_power() -> void:
	var pilot := _flying(95.0)
	var height := pilot.sim.state.altitude_ft
	var result := _average(pilot, func() -> void:
		var knots := pilot.sim.state.airspeed_kt
		var idle := Systems.idle_rpm(knots)
		pilot.sim.command("throttle", (2100.0 - idle) / (Systems.full_rpm(knots) - idle))
		pilot.hold_height(height)
		pilot.hold_heading(90.0))
	near(pilot.sim.state.rpm, 2100.0, 30.0, "held the power")
	near(result.climb_fpm, 0.0, 60.0, "level")
	near(result.airspeed, 95.0, 8.0, "downwind speed")
	done()


## Raises the nose slowly with the power off. Returns the horn and stall speeds.
func _stall(flaps: int) -> Dictionary:
	var pilot := _flying(70.0, 900.0, 3.0)
	pilot.sim.command("throttle", 0.0)
	pilot.sim.command("flaps_lever", flaps)
	pilot.sim.state.flaps_deg = flaps
	var target := deg_to_rad(3.0)
	var horn := 0.0
	for i in roundi(90.0 / Simulation.TICK):
		target += deg_to_rad(0.35) * Simulation.TICK
		pilot.hold_pitch(target)
		pilot.hold_bank(0.0)
		pilot.sim.tick()
		if horn == 0.0 and pilot.sim.state.stall_horn:
			horn = pilot.sim.state.airspeed_kt
		if pilot.sim.state.stalled:
			return {"horn": horn, "stall": pilot.sim.state.airspeed_kt}
	return {"horn": horn, "stall": 0.0}


func test_stall() -> void:
	near(_stall(0).stall, 48.0, 2.0, "flaps up")
	near(_stall(30).stall, 40.0, 2.0, "full flaps")
	done()


func test_stall_horn() -> void:
	for flaps: int in [0, 30]:
		var result := _stall(flaps)
		var margin: float = result.horn - result.stall
		check(margin >= 5.0 and margin <= 10.0,
				"flaps %d: horn %.1f knots above the stall" % [flaps, margin])
	done()


func test_hands_off() -> void:
	var pilot := _flying(80.0, 1000.0, 3.0)
	pilot.sim.command("throttle", 0.6)
	pilot.sim.run_for(100.0)
	var slowest := INF
	var fastest := -INF
	for i in roundi(20.0 / Simulation.TICK):
		pilot.sim.tick()
		slowest = minf(slowest, pilot.sim.state.airspeed_kt)
		fastest = maxf(fastest, pilot.sim.state.airspeed_kt)
	check(fastest - slowest < 10.0, "speed settles: %.1f to %.1f" % [slowest, fastest])
	done()


func test_wild_inputs() -> void:
	for seed_number in 12:
		var random := RandomNumberGenerator.new()
		random.seed = seed_number
		var pilot := _flying(90.0, 3000.0)
		var sim := pilot.sim
		var fastest_rotation := 0.0
		var finite := true
		for change in 120:
			for key: String in ["pitch_input", "roll_input", "rudder_input"]:
				sim.command(key, 1.0 if random.randf() < 0.5 else -1.0)
			sim.command("throttle", 1.0 if random.randf() < 0.5 else 0.0)
			for i in 60:
				sim.tick()
				fastest_rotation = maxf(fastest_rotation, sim.state.angular_velocity.length())
			finite = finite and sim.state.position.is_finite() and sim.state.velocity.is_finite() \
					and is_finite(sim.state.airspeed_kt) and is_finite(sim.state.pitch_deg)
		check(finite, "seed %d stays finite" % seed_number)
		check(fastest_rotation < 10.0, "seed %d spins at %.1f rad/s" % [seed_number, fastest_rotation])
	done()
