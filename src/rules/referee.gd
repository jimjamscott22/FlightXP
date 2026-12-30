class_name Referee
extends RefCounted
## Judges checklist steps against the airplane. Never changes the airplane.
##
## Results are keyed "phase_id/step_id" and are one of:
## pending, done, late, fixed, missed.

const CATCH_WINDOW := 10.0

var results: Dictionary[String, String] = {}
var time := 0.0

var _phases: Array[Procedure] = []
var _index := 0
var _cursor := 0
var _was_true: Dictionary[String, bool] = {}
var _is_true: Dictionary[String, bool] = {}
var _look_queue: Array[String] = []
var _catches: Dictionary[String, float] = {}  ## key -> deadline
var _by_key: Dictionary[String, Dictionary] = {}
var _found: Array[Dictionary] = []


func setup(phases: Array[Procedure], state: AirplaneState) -> void:
	_phases = phases
	for phase in phases:
		for step in phase.steps:
			var key := key_of(phase, step)
			results[key] = "pending"
			_by_key[key] = {"phase": phase, "step": step}
	_index = -1
	_begin_next(state)
	_found.clear()


static func key_of(phase: Procedure, step: Procedure.Step) -> String:
	return phase.id + "/" + step.id


func current_phase() -> Procedure:
	return _phases[_index] if _index < _phases.size() else null


## The step the player should do next, or null.
func expected_step() -> Procedure.Step:
	var phase := current_phase()
	if phase == null:
		return null
	if phase.ordered and _cursor < phase.steps.size():
		return phase.steps[_cursor]
	for step in phase.steps:
		if results[key_of(phase, step)] == "pending":
			return step
	return null


func update(state: AirplaneState, looks: Array[String], dt: float) -> Array[Dictionary]:
	_found = []
	time += dt
	_look_queue.append_array(looks)
	var looked: String = _look_queue.pop_front() if not _look_queue.is_empty() else ""
	var used := _check_catches(state, looked, dt)
	var phase := current_phase()
	if phase != null:
		_measure(phase, state, "" if used else looked, dt)
		var before := _found.size()
		_judge(phase)
		if looked != "" and not used:
			_report_wrong_look(phase, looked, before)
		if not _jump_ahead(state, dt):
			var ends := phase.ends_when != null and phase.ends_when.update(state, dt)
			if ends or (phase.ends_when_complete and _is_complete(phase)):
				_end_phase(phase, state)
				_begin_next(state)
	return _found


## For use while paused: only checks whether caught steps are fixed yet.
func recheck(state: AirplaneState, looks: Array[String]) -> Array[Dictionary]:
	_found = []
	_check_catches(state, "", 0.0)
	for looked in looks:
		_check_catches(state, looked, 0.0)
	return _found


## Gives a missed step ten seconds to be put right.
func open_catch(key: String) -> void:
	if results.get(key) == "missed":
		_catches[key] = time + CATCH_WINDOW
		(_by_key[key].step as Procedure.Step).when.reset()


func close_catch(key: String) -> void:
	_catches.erase(key)


## Judges the current phase one last time, then marks everything left as missed.
func finish(state: AirplaneState) -> Array[Dictionary]:
	_found = []
	var phase := current_phase()
	if phase != null:
		_measure(phase, state, "", 0.0)
		_judge(phase)
	while current_phase() != null:
		_end_phase(current_phase(), state)
		_index += 1
	return _found


func _measure(phase: Procedure, state: AirplaneState, looked: String, dt: float) -> void:
	_was_true = _is_true
	_is_true = {}
	for step in phase.steps:
		var now := step.when.update(state, dt)
		if step.kind == "look":
			now = now and looked == step.control
		_is_true[step.id] = now


func _judge(phase: Procedure) -> void:
	if not phase.ordered:
		var look_spent := false
		for step in phase.steps:
			if not _is_true[step.id] or results[key_of(phase, step)] != "pending":
				continue
			if step.kind == "look":
				if look_spent:
					continue
				look_spent = true
			_mark(phase, step, "done")
		return
	# In order: at most one step per tick. See IMPLEMENTATION_PLAN.md, Task 4.
	if _cursor < phase.steps.size() and _is_true[phase.steps[_cursor].id]:
		_mark(phase, phase.steps[_cursor], "done")
		_cursor += 1
		return
	for i in range(_cursor + 1, phase.steps.size()):
		var step := phase.steps[i]
		if _is_true[step.id] and not _was_true.get(step.id, false):
			_mark(phase, step, "done")
			_cursor = i + 1
			return
	for i in mini(_cursor, phase.steps.size()):
		var step := phase.steps[i]
		if results[key_of(phase, step)] == "pending" and _is_true[step.id]:
			_mark(phase, step, "late")
			return


func _report_wrong_look(phase: Procedure, looked: String, before: int) -> void:
	for i in range(before, _found.size()):
		if (_found[i].step as Procedure.Step).kind == "look":
			return
	for step in phase.steps:
		if (step.kind == "look" and step.control == looked
				and results[key_of(phase, step)] == "pending"):
			_report("look_wrong", phase, step)
			return


## Returns true if the look was used up.
func _check_catches(state: AirplaneState, looked: String, dt: float) -> bool:
	for key: String in _catches.keys():
		var step: Procedure.Step = _by_key[key].step
		var ok := step.when.update(state, dt)
		if step.kind == "look":
			ok = ok and looked == step.control
		if ok:
			_catches.erase(key)
			_mark(_by_key[key].phase, step, "fixed")
			if step.kind == "look":
				return true
		elif time > _catches[key]:
			_catches.erase(key)
	return false


func _jump_ahead(state: AirplaneState, dt: float) -> bool:
	for i in range(_index + 1, _phases.size()):
		var starts := _phases[i].starts_when
		if starts != null and starts.update(state, dt):
			while _index < i:
				_end_phase(current_phase(), state)
				_index += 1
			_index = i - 1
			_begin_next(state)
			return true
	return false


func _is_complete(phase: Procedure) -> bool:
	for step in phase.steps:
		if results[key_of(phase, step)] == "pending":
			return false
	return true


func _end_phase(phase: Procedure, state: AirplaneState) -> void:
	for step in phase.steps:
		var result := results[key_of(phase, step)]
		var broken := step.kind == "hold" and result == "done" and not step.when.update(state, 0.0)
		if result == "pending" or broken:
			_mark(phase, step, "missed")
	_report("phase_ended", phase, null)


func _begin_next(state: AirplaneState) -> void:
	_index += 1
	while current_phase() != null and current_phase().skip_if != null \
			and current_phase().skip_if.update(state, 0.0):
		for step in current_phase().steps:
			results.erase(key_of(current_phase(), step))
		_index += 1
	_cursor = 0
	_is_true = {}
	var phase := current_phase()
	if phase == null:
		return
	for step in phase.steps:
		step.when.reset()
	_measure(phase, state, "", 0.0)
	_report("phase_started", phase, null)


func _mark(phase: Procedure, step: Procedure.Step, result: String) -> void:
	results[key_of(phase, step)] = result
	_report(result, phase, step)


func _report(type: String, phase: Procedure, step: Procedure.Step) -> void:
	_found.append({
		"type": type, "phase": phase, "step": step, "time": time,
		"key": key_of(phase, step) if step != null else phase.id,
	})
