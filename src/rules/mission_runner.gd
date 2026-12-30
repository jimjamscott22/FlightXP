class_name MissionRunner
extends RefCounted
## Runs one attempt at a mission, from the starting position to the grade.

var sim := Simulation.new()
var referee := Referee.new()
var scorekeeper := Scorekeeper.new()
var mission: Dictionary = {}
var finished := false
var outcome: Dictionary = {}
var rng := RandomNumberGenerator.new()

var _phases: Array[Procedure] = []
var _ends_when: Condition
var _ends_from := ""
var _was_running := false


func start(new_mission: Dictionary, rng_seed: int) -> void:
	mission = new_mission
	rng.seed = rng_seed
	sim.reset(mission.start)
	# Conditions keep timers, so every attempt loads its own copies.
	var loader := DataLoader.new()
	_phases = loader.load_phases(mission.phases)
	assert(loader.errors.is_empty(), "\n".join(loader.errors))
	if mission.has("ends_when"):
		_ends_when = Condition.parse(mission.ends_when, loader.errors, mission.id)
	_ends_from = mission.get("ends_from_phase", mission.phases[0])
	_was_running = sim.state.engine_running
	referee.setup(_phases, sim.state)


func advance(delta: float) -> void:
	if finished:
		return
	for i in sim.ticks_due(delta):
		_tick()
		if finished:
			return


## The player gave up, or can't go on.
func end_now() -> void:
	if not finished:
		_finish("")


func _tick() -> void:
	sim.tick()
	scorekeeper.note(referee.update(sim.state, sim.take_looks(), Simulation.TICK))
	_notice_engine()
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
			scorekeeper.note_event(referee.time, "The engine quit.", _why_it_quit(state))
	_was_running = state.engine_running


func _why_it_quit(state: AirplaneState) -> String:
	if state.ignition == "OFF":
		return "The key was turned off, which cuts the spark."
	if state.mixture < 0.5:
		return "The mixture was too lean to keep it running."
	if not state.fuel_shutoff_in:
		return "It used up the fuel in the lines, and the shutoff was keeping more from arriving."
	return "The selected tank ran dry."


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
