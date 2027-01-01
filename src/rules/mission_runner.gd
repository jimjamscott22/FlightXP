class_name MissionRunner
extends RefCounted
## Runs one attempt at a mission, from the starting position to the grade.

## Not a mission: nothing to check and nothing to finish. Starts on the pad, engine warm.
const FREE_FLIGHT: Dictionary = {
	"id": "free_flight", "title": "Free Flight", "free": true, "phases": [], "weights": {},
	"start": {
		"master": true, "avionics": true, "beacon": true, "belts_fastened": true,
		"fuel_selector": "BOTH", "fuel_shutoff_in": true, "mixture": 1.0, "ignition": "BOTH",
		"throttle": 0.1875, "parking_brake": true, "engine_running": true, "rpm": 1000.0,
		"oil_pressure_psi": 60.0, "oil_temp_f": 120.0,
	},
}

var sim := Simulation.new()
var referee := Referee.new()
var scorekeeper := Scorekeeper.new()
var instructor := Instructor.new()
var mission: Dictionary = {}
var finished := false
var outcome: Dictionary = {}
var rng := RandomNumberGenerator.new()

var _phases: Array[Procedure] = []
var _ends_when: Condition
var _ends_from := ""
var _was_running := false


func start(new_mission: Dictionary, rng_seed: int, help := Instructor.Help.COACH) -> void:
	mission = new_mission
	instructor.help = help
	rng.seed = rng_seed
	sim.reset(mission.start)
	# Conditions keep timers, so every attempt loads its own copies.
	var loader := DataLoader.new()
	_phases = loader.load_phases(mission.phases)
	assert(loader.errors.is_empty(), "\n".join(loader.errors))
	if mission.has("ends_when"):
		_ends_when = Condition.parse(mission.ends_when, loader.errors, mission.id)
	_ends_from = mission.get("ends_from_phase", "" if _phases.is_empty() else _phases[0].id)
	_was_running = sim.state.engine_running
	referee.setup(_phases, sim.state)
	instructor.react([], referee)


func advance(delta: float) -> void:
	if finished:
		return
	if instructor.wants_pause:
		_wait_for_player()
		return
	for i in sim.ticks_due(delta):
		_tick()
		if finished or instructor.wants_pause:
			return


## The player gave up, or can't go on.
func end_now() -> void:
	if not finished:
		_finish("")


func _tick() -> void:
	sim.tick()
	_pass_on(referee.update(sim.state, sim.take_looks(), Simulation.TICK))
	_notice_engine()
	_check_for_end()


## The clock is stopped, but the controls still move and caught steps can be fixed.
func _wait_for_player() -> void:
	_pass_on(referee.recheck(sim.state, sim.take_looks()))
	_check_for_end()


func _pass_on(findings: Array[Dictionary]) -> void:
	scorekeeper.note(findings)
	instructor.react(findings, referee)


func _check_for_end() -> void:
	var crash := CrashRules.check(sim.state, WorldData.load_world(), mission.get("fields_allowed", false))
	if crash != "":
		_finish(crash)
		return
	if mission.get("free", false) or instructor.wants_pause:
		return
	if referee.current_phase() == null or _mission_ends():
		_finish("")


func _mission_ends() -> bool:
	if _ends_when == null:
		return false
	for phase in _phases:
		if phase.id == _ends_from:
			return _ends_when.update(sim.state, Simulation.TICK)
		if phase == referee.current_phase():
			return false
	return false


func _notice_engine() -> void:
	var state := sim.state
	if _was_running and not state.engine_running:
		var phase := referee.current_phase()
		if phase == null or phase.id != "shutdown":
			var why := _why_it_quit(state)
			scorekeeper.note_event(referee.time, "The engine quit.", why)
			instructor.announce("The engine quit. " + why, referee)
	_was_running = state.engine_running


func _why_it_quit(state: AirplaneState) -> String:
	if state.ignition == "OFF":
		return "The key was turned off, which cuts the spark."
	if state.line_fuel <= 0.0 and not state.fuel_shutoff_in:
		return "It used up the fuel in the lines, and the shutoff was keeping more from arriving."
	if state.line_fuel <= 0.0:
		return "The selected tank ran dry."
	return "The mixture was too lean to keep it running."


func _finish(crash_reason: String) -> void:
	scorekeeper.note(referee.finish(sim.state))
	finished = true
	var parts := {"procedure": scorekeeper.procedure_score(referee.results, _phases)}
	var points := scorekeeper.grade(parts, mission.weights)
	outcome = {
		"mission_id": mission.id,
		"grade": points,
		"exact_grade": scorekeeper.exact_grade(parts, mission.weights),
		"stars": Scorekeeper.stars(points, crash_reason != "", 3),
		"crash_reason": crash_reason,
		"seconds": referee.time,
		"lines": scorekeeper.debrief_lines(referee.results, _phases, float(mission.weights.get("procedure", 0))),
	}
