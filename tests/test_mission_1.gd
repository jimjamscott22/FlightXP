extends TestCase


func _start() -> MissionRunner:
	var loader := DataLoader.new()
	var mission := loader.load_mission("res://data/missions/1_wake_her_up.json")
	check(loader.errors.is_empty(), "loads: %s" % [loader.errors])
	var runner := MissionRunner.new()
	runner.start(mission, 1, Instructor.Help.QUIET)
	return runner


func _line_with(runner: MissionRunner, text: String) -> Dictionary:
	for line: Dictionary in runner.outcome.lines:
		if (line.text as String).contains(text):
			return line
	return {}


func test_perfect_pilot() -> void:
	var runner := _start()
	ScriptedPilot.new().fly(runner)
	check(runner.finished, "finished")
	check(runner.outcome.grade == 100, "grade %s, results %s" % [runner.outcome.grade, runner.referee.results])
	check(runner.outcome.stars == 3, "three stars")
	for line: Dictionary in runner.outcome.lines:
		near(line.points_lost, 0, 0, line.text)
	done()


func test_careless_pilot() -> void:
	var runner := _start()
	var pilot := ScriptedPilot.new()
	pilot.fly(runner, true)
	check(pilot.engine_quits >= 1, "the engine quit")
	check(runner.finished, "still finished")
	var line := _line_with(runner, "Fuel shutoff")
	check(line.get("points_lost", 0.0) > 0, "the shutoff cost points")
	check((line.get("why", "") as String).contains("lines"), "and says why")
	check(not _line_with(runner, "engine quit").is_empty(), "the debrief mentions the engine quitting")
	done()


func test_engine_restart_mid_checklist() -> void:
	var runner := _start()
	var pilot := ScriptedPilot.new()
	pilot.cut_mixture_in = "after_start"
	pilot.fly(runner)
	check(pilot.engine_quits == 1, "quit once")
	check(runner.finished and runner.outcome.grade > 60, "finished with a grade")
	done()


func test_line_up_early() -> void:
	var runner := _start()
	var pilot := ScriptedPilot.new()
	check(not runner.sim.line_up(), "refused with the engine off")
	pilot.fly_phase(runner)
	pilot.fly_phase(runner)
	check(runner.sim.line_up(), "allowed once running")
	check(not runner.sim.line_up(), "but only once")
	runner.advance(0.2)
	check(runner.finished, "ends the mission")
	check(runner.referee.results["run_up/magneto_right"] == "missed", "run-up missed")
	check(runner.referee.results["before_start/belts_on"] == "done", "earlier steps kept")
	done()


func test_end_early() -> void:
	var runner := _start()
	runner.advance(0.1)
	runner.end_now()
	check(runner.finished, "ended")
	check(runner.outcome.stars == 0, "no stars for sitting there")
	done()


func test_same_seed_same_result() -> void:
	var outcomes: Array[String] = []
	for i in 2:
		var runner := _start()
		ScriptedPilot.new().fly(runner, true)
		outcomes.append(var_to_str(runner.outcome) + str(runner.sim.state.rpm))
	check(outcomes[0] == outcomes[1], "identical")
	done()


func test_lost_points_add_up() -> void:
	var runner := _start()
	ScriptedPilot.new().fly(runner, true)
	var lost := 0.0
	for line: Dictionary in runner.outcome.lines:
		lost += line.points_lost
	near(lost, 100.0 - runner.outcome.exact_grade, 0.01, "every lost point is explained")
	check(lost > 0, "something was lost")
	done()


func test_bad_mission_is_reported() -> void:
	var path := "user://test_mission.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"id":"x","number":1,"title":"X","briefing":"b","tip":"t","start":{"mastr":true},"phases":["nope"],"weights":{"procedure":90}}')
	file.close()
	var loader := DataLoader.new()
	check(loader.load_mission(path).is_empty(), "refused")
	var text := "\n".join(loader.errors)
	for word: String in ["mastr", "nope", "100"]:
		check(text.contains(word), "%s in %s" % [word, text])
	done()
