extends TestCase


func _start(help: Instructor.Help) -> MissionRunner:
	var mission := DataLoader.new().load_mission("res://data/missions/1_wake_her_up.json")
	var runner := MissionRunner.new()
	runner.start(mission, 1, help)
	return runner


## Master on with the shutoff out (and, optionally, the selector wrong too).
func _miss(runner: MissionRunner, fix_selector := true) -> void:
	runner.sim.command("belts_fastened", true)
	if fix_selector:
		runner.sim.command("fuel_selector", "BOTH")
	runner.advance(0.1)
	runner.sim.command("master", true)
	runner.advance(0.1)


func test_coach_points_at_next_step() -> void:
	var runner := _start(Instructor.Help.COACH)
	runner.advance(0.1)
	check(runner.instructor.highlight == "belts_fastened", "first thing not yet done")
	check(runner.instructor.caption.contains("belts"), "says what: " + runner.instructor.caption)
	check(runner.instructor.reason != "", "says why")
	done()


func test_coach_says_how_to_move_on() -> void:
	var runner := _start(Instructor.Help.COACH)
	for move: Array in [["belts_fastened", true], ["fuel_shutoff_in", true], ["fuel_selector", "BOTH"]]:
		runner.sim.command(move[0], move[1])
	runner.advance(0.1)
	check(runner.instructor.highlight == "master", "checks done, so point at the master")
	check(runner.instructor.caption != "", "and say so")
	done()


func test_coach_pauses_and_resumes() -> void:
	var runner := _start(Instructor.Help.COACH)
	_miss(runner)
	check(runner.instructor.wants_pause, "paused")
	check(runner.instructor.caption.begins_with("Forgetting something?"), runner.instructor.caption)
	check(runner.instructor.highlight == "fuel_shutoff_in", "points at the control")
	var stopped_at := runner.sim.time
	runner.advance(0.2)
	near(runner.sim.time, stopped_at, 0.0, "time stands still")
	runner.sim.command("fuel_shutoff_in", true)
	runner.advance(0.1)
	check(not runner.instructor.wants_pause, "resumes")
	check(runner.referee.results["before_start/fuel_shutoff_in"] == "fixed", "fixed")
	runner.advance(0.1)
	check(runner.sim.time > stopped_at, "time moves again")
	done()


func test_continue_anyway() -> void:
	var runner := _start(Instructor.Help.COACH)
	_miss(runner)
	runner.instructor.continue_anyway(runner.referee)
	check(not runner.instructor.wants_pause, "resumes")
	runner.sim.command("fuel_shutoff_in", true)
	runner.advance(0.1)
	check(runner.referee.results["before_start/fuel_shutoff_in"] == "missed", "stays missed")
	done()


func test_two_misses_queue() -> void:
	var runner := _start(Instructor.Help.COACH)
	_miss(runner, false)
	check(runner.instructor.highlight == "fuel_shutoff_in", "first catch")
	runner.sim.command("fuel_shutoff_in", true)
	runner.advance(0.1)
	check(runner.instructor.wants_pause, "still paused")
	check(runner.instructor.highlight == "fuel_selector", "second catch")
	runner.sim.command("fuel_selector", "BOTH")
	runner.advance(0.1)
	check(not runner.instructor.wants_pause, "resumes after both")
	done()


func test_fixing_the_second_miss_first() -> void:
	var runner := _start(Instructor.Help.COACH)
	_miss(runner, false)
	runner.sim.command("fuel_selector", "BOTH")
	runner.advance(0.1)
	check(runner.instructor.highlight == "fuel_shutoff_in", "still on the first")
	runner.sim.command("fuel_shutoff_in", true)
	runner.advance(0.1)
	check(not runner.instructor.wants_pause, "nothing left to fix")
	check(runner.referee.results["before_start/fuel_selector_both"] == "fixed", "second one counts")
	done()


## Every critical miss at Line Up must be fixable while time stands still,
## and the mission must wait for it.
func test_catches_at_the_very_end() -> void:
	var runner := _start(Instructor.Help.COACH)
	var pilot := ScriptedPilot.new()
	pilot.skips = ["selector_check", "flaps_takeoff", "parking_brake_off"]
	while runner.referee.current_phase().id != "before_takeoff":
		pilot.fly_phase(runner)
	runner.sim.command("flaps_lever", 10)
	runner.advance(0.2)
	runner.advance(0.2)
	runner.advance(0.2)
	pilot.fly_phase(runner)
	check(runner.instructor.wants_pause and not runner.finished, "waits for the player")
	check(runner.instructor.needs_look, "the first fix is a look")
	runner.sim.look("fuel_selector")
	runner.advance(0.1)
	check(runner.referee.results["before_takeoff/selector_check"] == "fixed", "looking works while paused")
	runner.sim.command("flaps_lever", 0)
	runner.advance(0.1)
	check(runner.referee.results["before_takeoff/flaps_takeoff"] == "fixed", "flaps can be fixed")
	runner.sim.command("parking_brake", false)
	runner.advance(0.1)
	check(runner.finished, "now it's over")
	done()


func test_continue_anyway_at_the_very_end() -> void:
	var runner := _start(Instructor.Help.COACH)
	var pilot := ScriptedPilot.new()
	pilot.skips = ["parking_brake_off"]
	for i in 5:
		pilot.fly_phase(runner)
	check(runner.instructor.wants_pause, "caught")
	runner.instructor.continue_anyway(runner.referee)
	runner.advance(0.1)
	check(runner.finished, "ends")
	done()


func test_speak_does_not_pause() -> void:
	var runner := _start(Instructor.Help.SPEAK)
	_miss(runner)
	check(not runner.instructor.wants_pause, "no pause")
	check(runner.instructor.caption.begins_with("Forgetting something?"), "speaks")
	check(runner.instructor.highlight == "", "doesn't point")
	runner.sim.command("fuel_shutoff_in", true)
	runner.advance(0.1)
	check(runner.referee.results["before_start/fuel_shutoff_in"] == "fixed", "half credit in time")
	check(runner.instructor.caption == "", "and stops talking")
	done()


func test_speak_caption_fades() -> void:
	var runner := _start(Instructor.Help.SPEAK)
	_miss(runner)
	for i in 110:
		runner.advance(0.1)
	check(runner.instructor.caption == "", "gone after the window closes")
	done()


func test_quiet_says_nothing() -> void:
	var runner := _start(Instructor.Help.QUIET)
	_miss(runner)
	check(runner.instructor.caption == "" and runner.instructor.highlight == "", "silent")
	check(not runner.instructor.wants_pause, "no pause")
	check(runner.referee.results["before_start/fuel_shutoff_in"] == "missed", "missed")
	done()


func test_wrong_look_is_explained() -> void:
	var runner := _start(Instructor.Help.COACH)
	ScriptedPilot.new().fly_phase(runner)
	runner.sim.look("oil_pressure_psi")
	runner.advance(0.1)
	check(runner.instructor.notice != "", "says it isn't there yet")
	check(not runner.instructor.needs_look, "the next step is a move")
	done()


func test_perfect_run_with_coach() -> void:
	var runner := _start(Instructor.Help.COACH)
	ScriptedPilot.new().fly(runner)
	check(runner.finished and runner.outcome.grade == 100, "coaching never gets in the way")
	done()
