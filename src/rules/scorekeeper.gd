class_name Scorekeeper
extends RefCounted
## Turns the referee's findings into points, stars, and debrief lines.

const CREDIT: Dictionary[String, float] = {
	"done": 1.0, "late": 0.5, "fixed": 0.5, "missed": 0.0, "pending": 0.0,
}
const CRITICAL_WEIGHT := 3.0
const STAR_CUTOFFS: Array[int] = [60, 75, 90]

var _times: Dictionary[String, float] = {}
var _events: Array[Dictionary] = []


static func stars(grade_points: int, crashed: bool, cap: int) -> int:
	if crashed:
		return 0
	var earned := 0
	for cutoff in STAR_CUTOFFS:
		if grade_points >= cutoff:
			earned += 1
	return mini(earned, cap)


## Remembers when each step was settled.
func note(findings: Array[Dictionary]) -> void:
	for finding in findings:
		if finding.type in ["done", "late", "fixed", "missed"]:
			_times[finding.key] = finding.time


## Adds something that happened, which costs nothing by itself.
func note_event(time: float, text: String, why: String) -> void:
	_events.append({"time": time, "text": text, "why": why, "result": "event", "points_lost": 0.0})


func procedure_score(results: Dictionary[String, String], phases: Array[Procedure]) -> float:
	var total := 0.0
	var earned := 0.0
	for phase in phases:
		for step in phase.steps:
			var key := Referee.key_of(phase, step)
			if results.has(key):
				total += _weight(step)
				earned += _weight(step) * CREDIT[results[key]]
	return 100.0 * earned / total if total > 0.0 else 100.0


func exact_grade(parts: Dictionary, weights: Dictionary) -> float:
	var sum := 0.0
	for part: String in weights:
		sum += float(weights[part]) * float(parts.get(part, 0.0)) / 100.0
	return sum


func grade(parts: Dictionary, weights: Dictionary) -> int:
	return floori(exact_grade(parts, weights) + 0.000001)


## One line per step plus events, in the order they happened.
func debrief_lines(results: Dictionary[String, String], phases: Array[Procedure],
		procedure_weight: float) -> Array[Dictionary]:
	var total := 0.0
	for phase in phases:
		for step in phase.steps:
			if results.has(Referee.key_of(phase, step)):
				total += _weight(step)
	var lines := _events.duplicate()
	for phase in phases:
		for step in phase.steps:
			var key := Referee.key_of(phase, step)
			if not results.has(key):
				continue
			var lost := (1.0 - CREDIT[results[key]]) * _weight(step) / total * procedure_weight
			lines.append({
				"time": _times.get(key, 0.0), "text": step.text, "why": step.why,
				"result": results[key], "points_lost": lost,
			})
	# sort_custom isn't stable, so break ties by original position.
	for i in lines.size():
		lines[i]["order"] = i
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.order < b.order if a.time == b.time else a.time < b.time)
	for line in lines:
		line.erase("order")
	return lines


func _weight(step: Procedure.Step) -> float:
	return CRITICAL_WEIGHT if step.critical else 1.0
