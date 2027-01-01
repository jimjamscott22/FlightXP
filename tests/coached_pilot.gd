class_name CoachedPilot
extends RefCounted
## A beginner. Knows nothing, and does only what the caption and the glow say,
## at human speed. If this pilot gets stuck, so will a person.

const THINKING := 1.6

var log: Array[String] = []

var _runner: MissionRunner


## Returns true if the mission was finished within the time limit.
func fly(runner: MissionRunner, limit := 600.0) -> bool:
	_runner = runner
	var spent := 0.0
	while not runner.finished and spent < limit:
		_wait(THINKING)
		spent += THINKING
		if not runner.finished:
			_obey(runner.instructor)
	return runner.finished


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		_runner.advance(1.0 / 60.0)


func _obey(coach: Instructor) -> void:
	var words := coach.caption
	if log.is_empty() or log[-1] != words:
		log.append(words)
	if coach.needs_look:
		_runner.sim.look(coach.highlight)
		return
	match coach.highlight:
		"throttle":
			for option: Array in [["1,800", 0.6875], ["1,000", 0.1875], ["idle", 0.0], ["slightly", 0.1]]:
				if words.contains(option[0]):
					_runner.sim.command("throttle", option[1])
					return
		"mixture":
			_runner.sim.command("mixture", 0.0 if words.contains("cut-off") else 1.0)
		"ignition":
			if words.contains("Start"):
				_runner.sim.command("ignition", "START")
				_wait(1.4)
				_runner.sim.command("ignition", "BOTH")
				return
			for option: Array in [["Right", "R"], ["Left", "L"], ["Both", "BOTH"]]:
				if words.contains(option[0]):
					_runner.sim.command("ignition", option[1])
					return
		"pitch_input":
			_runner.sim.command("pitch_input", 1.0 if words.contains("back") else -1.0)
		"roll_input":
			_runner.sim.command("roll_input", 1.0 if words.contains("right") else -1.0)
		"fuel_selector":
			_runner.sim.command("fuel_selector", "BOTH")
		"flaps_lever":
			_runner.sim.command("flaps_lever", 0)
		"trim":
			_runner.sim.command("trim", 0.0)
		"lined_up":
			_runner.sim.line_up()
		_:
			if coach.highlight in AirplaneState.SWITCHES:
				_runner.sim.command(coach.highlight, not words.to_lower().contains(": off")
						and not words.to_lower().contains("brake off"))
