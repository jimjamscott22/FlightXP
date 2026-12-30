class_name ScriptedPilot
extends RefCounted
## Plays missions through the same commands a person uses.

const HUMAN_PACE := 2.0
const PATIENCE := 45.0

## Simple steps: what to move, and where.
const MOVES: Dictionary[String, Array] = {
	"parking_brake_set": ["parking_brake", true],
	"belts_on": ["belts_fastened", true],
	"avionics_off": ["avionics", false],
	"fuel_shutoff_in": ["fuel_shutoff_in", true],
	"fuel_selector_both": ["fuel_selector", "BOTH"],
	"master_on": ["master", true],
	"beacon_on": ["beacon", true],
	"throttle_cracked": ["throttle", 0.1],
	"mixture_cutoff_first": ["mixture", 0.0],
	"pump_on": ["fuel_pump", true],
	"prime": ["mixture", 1.0],
	"mixture_cutoff_again": ["mixture", 0.0],
	"pump_off": ["fuel_pump", false],
	"key_start": ["ignition", "START"],
	"avionics_on": ["avionics", true],
	"flaps_up": ["flaps_lever", 0],
	"runup_mixture": ["mixture", 1.0],
	"runup_rpm": ["throttle", 0.6875],
	"magneto_right": ["ignition", "R"],
	"magneto_both_first": ["ignition", "BOTH"],
	"magneto_left": ["ignition", "L"],
	"magneto_both_last": ["ignition", "BOTH"],
	"throttle_idle": ["throttle", 0.0],
	"throttle_1000": ["throttle", 0.1875],
	"yoke_back": ["pitch_input", 1.0],
	"yoke_forward": ["pitch_input", -1.0],
	"yoke_right": ["roll_input", 1.0],
	"yoke_left": ["roll_input", -1.0],
	"trim_takeoff": ["trim", 0.0],
	"flaps_takeoff": ["flaps_lever", 0],
	"landing_light_on": ["landing_light", true],
	"strobe_on": ["strobe", true],
	"parking_brake_off": ["parking_brake", false],
}

var pace := 0.2  ## seconds between actions
var engine_quits := 0
var cut_mixture_in := ""  ## phase in which to stop the engine by mistake
var skips: Array[String] = []
var stop_before := ""  ## stop when this step comes up
var stopped := false

var _runner: MissionRunner
var _was_running := false


func fly(runner: MissionRunner, careless := false) -> void:
	if careless:
		skips = ["fuel_shutoff_in"]
		pace = HUMAN_PACE
	for i in 40:  # a guard, so a stuck pilot fails the test instead of hanging it
		if runner.finished:
			return
		fly_phase(runner)


## Works through the current phase and does whatever ends it.
func fly_phase(runner: MissionRunner) -> void:
	_runner = runner
	var phase := runner.referee.current_phase()
	if phase.id == cut_mixture_in:
		cut_mixture_in = ""
		_move("mixture", 0.0)
		_wait(3.0)
	for step in phase.steps:
		if runner.referee.current_phase() != phase:
			return
		if step.id == stop_before:
			stopped = true
			return
		if step.id not in skips:
			_do(phase, step)
	match phase.id:
		"before_start": _move("master", true)
		"before_takeoff": runner.sim.line_up()
		"run_up":
			# Still here means a check went wrong. Do what a person would: go anyway.
			if runner.referee.current_phase() == phase:
				runner.sim.line_up()
	_wait(pace)


func _do(phase: Procedure, step: Procedure.Step) -> void:
	var key := Referee.key_of(phase, step)
	var results := _runner.referee.results
	var waited := 0.0
	while results.get(key) == "pending" and waited < PATIENCE:
		if step.kind == "look":
			_runner.sim.look(step.control)
		elif step.id == "mixture_rich_running":
			_release_key_when_running()
		elif step.id == "key_start" and _runner.sim.state.engine_running:
			return
		else:
			_move(MOVES[step.id][0], MOVES[step.id][1])
		_wait(pace)
		waited += pace


func _release_key_when_running() -> void:
	for i in 40:
		if _runner.sim.state.engine_running:
			break
		_wait(0.1)
	_move("ignition", "BOTH")
	_move("mixture", 1.0)


func _move(key: String, value: Variant) -> void:
	var ok := _runner.sim.command(key, value)
	assert(ok, "the pilot can't set %s to %s" % [key, value])


func _wait(seconds: float) -> void:
	for i in roundi(seconds / Simulation.TICK):
		_runner.advance(Simulation.TICK)
		var running := _runner.sim.state.engine_running
		if _was_running and not running:
			_was_running = false
			engine_quits += 1
			_restart()
			return
		_was_running = running


func _restart() -> void:
	var throttle := _runner.sim.state.throttle
	var steps := [["fuel_shutoff_in", true], ["throttle", 0.1], ["fuel_pump", true], ["mixture", 1.0]]
	for move: Array in steps:
		_move(move[0], move[1])
	_wait(4.0)
	_move("mixture", 0.0)
	_move("fuel_pump", false)
	_move("ignition", "START")
	_release_key_when_running()
	_wait(2.0)
	_move("throttle", throttle)
