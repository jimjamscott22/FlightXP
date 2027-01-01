extends TestCase
## What happens when someone slips up and then does exactly what the coach says.


func _start() -> MissionRunner:
	var mission := DataLoader.new().load_mission("res://data/missions/1_wake_her_up.json")
	var runner := MissionRunner.new()
	runner.start(mission, 1, Instructor.Help.COACH)
	return runner


## Plays by the book up to the given step.
func _until(step_id: String) -> MissionRunner:
	var runner := _start()
	var pilot := ScriptedPilot.new()
	for i in 5:
		for step in runner.referee.current_phase().steps:
			if step.id == step_id:
				pilot.stop_before = step_id
		pilot.fly_phase(runner)
		if pilot.stopped:
			return runner
	check(false, "never reached " + step_id)
	return runner


func _go(runner: MissionRunner, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		runner.advance(1.0 / 60.0)


func _recovers(runner: MissionRunner, at_least: int, what: String) -> void:
	var pilot := CoachedPilot.new()
	check(pilot.fly(runner), "%s: got stuck. Last words: %s" % [what, pilot.log.slice(-4)])
	if runner.finished:
		check(runner.outcome.grade >= at_least, "%s: grade %d. Lost: %s" % [what, runner.outcome.grade, _lost(runner)])


func _lost(runner: MissionRunner) -> Array:
	return runner.outcome.lines.filter(func(l: Dictionary) -> bool: return l.points_lost > 0) \
			.map(func(l: Dictionary) -> String: return "%s (%s)" % [l.text, l.result])


func test_coach_alone_is_enough() -> void:
	_recovers(_start(), 100, "just doing what it says")
	done()


func test_key_released_early() -> void:
	var runner := _until("key_start")
	runner.sim.command("ignition", "START")
	_go(runner, 0.5)
	check(runner.instructor.caption.contains("Start"), "still says to hold: " + runner.instructor.caption)
	runner.sim.command("ignition", "BOTH")
	_recovers(runner, 100, "early release")
	done()


func test_slow_mixture() -> void:
	var runner := _until("key_start")
	runner.sim.command("ignition", "START")
	_go(runner, 1.5)
	runner.sim.command("ignition", "BOTH")
	_go(runner, 8.0)
	check(not runner.sim.state.engine_running, "it died")
	_recovers(runner, 90, "slow mixture")
	done()


func test_flooded() -> void:
	var runner := _until("prime")
	runner.sim.command("mixture", 1.0)
	_go(runner, 12.0)
	check(runner.sim.state.flooded, "flooded")
	_recovers(runner, 90, "flooded")
	done()


func test_continue_without_fuel() -> void:
	var runner := _start()
	for move: Array in [["belts_fastened", true], ["fuel_selector", "BOTH"]]:
		runner.sim.command(move[0], move[1])
	_go(runner, 0.1)
	runner.sim.command("master", true)
	_go(runner, 0.1)
	runner.instructor.continue_anyway(runner.referee)
	_recovers(runner, 80, "shutoff left out")
	done()


func test_key_off_in_run_up() -> void:
	var runner := _until("magneto_left")
	runner.sim.command("ignition", "OFF")
	_go(runner, 0.2)
	check(runner.instructor.notice.contains("quit"), "says the engine quit: " + runner.instructor.notice)
	_recovers(runner, 90, "key off")
	done()


func test_starting_with_mixture_rich() -> void:
	var runner := _until("mixture_cutoff_again")
	runner.sim.command("ignition", "START")
	_go(runner, 1.5)
	runner.sim.command("ignition", "BOTH")
	check(runner.sim.state.engine_running, "starts anyway")
	var pilot := CoachedPilot.new()
	check(pilot.fly(runner), "finishes")
	for words in pilot.log:
		check(not words.contains("cut-off"), "never told to kill a running engine: " + words)
	check(runner.outcome.grade >= 90, "grade %d" % runner.outcome.grade)
	done()


func test_run_up_from_1000_rpm() -> void:
	var runner := _until("runup_mixture")
	runner.sim.command("throttle", 0.2)
	_go(runner, 4.0)
	_recovers(runner, 100, "resting at 1,000 RPM first")
	done()


func test_idle_before_run_up() -> void:
	var runner := _until("runup_rpm")
	runner.sim.command("throttle", 0.0)
	_go(runner, 3.0)
	_recovers(runner, 100, "resting at idle first")
	done()


func test_stray_gauge_click() -> void:
	var runner := _until("magneto_right")
	runner.sim.look("vacuum_inhg")
	_go(runner, 0.2)
	check(runner.instructor.caption.contains("Right"), "still on the magneto: " + runner.instructor.caption)
	_recovers(runner, 100, "stray click")
	done()


func test_left_before_right() -> void:
	var runner := _until("magneto_right")
	runner.sim.command("ignition", "L")
	_go(runner, 1.0)
	_recovers(runner, 85, "left first")
	check(runner.sim.state.ignition == "BOTH", "and the key ends on Both")
	done()


func test_old_notice_does_not_hide_a_catch() -> void:
	var runner := _until("oil_pressure_rising")
	runner.sim.look("oil_pressure_psi")
	_go(runner, 0.1)
	runner.sim.line_up()
	_go(runner, 0.3)
	check(runner.instructor.wants_pause, "caught")
	check(runner.instructor.notice == "", "old aside is gone: " + runner.instructor.notice)
	check(runner.instructor.highlight != "oil_pressure_psi", "doesn't stop the clock for something that needs time")
	_recovers(runner, 0, "lined up far too early")
	done()


func test_wrong_look_during_a_catch() -> void:
	var runner := _until("selector_check")
	runner.sim.command("fuel_selector", "LEFT")
	runner.sim.line_up()
	_go(runner, 0.2)
	check(runner.instructor.wants_pause, "caught")
	check(runner.instructor.highlight == "fuel_selector" and not runner.instructor.needs_look, "move it first")
	runner.sim.look("fuel_selector")
	_go(runner, 0.1)
	check(runner.instructor.notice.contains("Both"), "explains: " + runner.instructor.notice)
	runner.sim.command("fuel_selector", "BOTH")
	_go(runner, 0.1)
	check(runner.instructor.needs_look, "now look")
	runner.sim.look("fuel_selector")
	_go(runner, 0.1)
	check(runner.referee.results["before_takeoff/selector_check"] == "fixed", "fixed")
	done()


func test_steps_already_right_are_not_late() -> void:
	var runner := _until("throttle_cracked")
	runner.sim.command("fuel_pump", true)
	_go(runner, 0.2)
	check(runner.referee.results["engine_start/mixture_cutoff_first"] == "done", "was at cut-off all along")
	check(runner.referee.results["engine_start/throttle_cracked"] == "pending", "but the throttle wasn't")
	done()


func test_untouched_key_is_not_fixed() -> void:
	var runner := _until("runup_rpm")
	runner.sim.line_up()
	_go(runner, 0.3)
	check(runner.referee.results["run_up/magneto_both_last"] == "missed", "no credit for a check never done")
	done()


func test_throttle_left_high() -> void:
	var runner := _until("throttle_cracked")
	for i in 13:
		runner.sim.command("throttle", i * 0.05)
		_go(runner, 0.03)
	check(runner.referee.results["engine_start/throttle_cracked"] == "pending", "sweeping past doesn't count")
	_recovers(runner, 100, "swept the throttle")
	done()


func test_quit_reason_is_the_real_one() -> void:
	var runner := _until("runup_mixture")
	runner.sim.command("mixture", 0.3)
	runner.sim.command("fuel_shutoff_in", false)
	_go(runner, 50.0)
	check(not runner.sim.state.engine_running, "quit")
	runner.end_now()
	var found := false
	for line: Dictionary in runner.outcome.lines:
		if line.result == "event":
			found = true
			check(line.why.contains("shutoff"), "blames the shutoff: " + line.why)
	check(found, "mentions it")
	done()
