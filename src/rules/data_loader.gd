class_name DataLoader
extends RefCounted
## Loads checklists and missions, and explains exactly what's wrong with bad ones.

const PROCEDURES := "res://data/procedures/"

var errors: Array[String] = []


func load_procedure(path: String) -> Procedure:
	var before := errors.size()
	var data := _read(path)
	if errors.size() > before:
		return null
	var file := path.get_file()
	var procedure := Procedure.new()
	procedure.id = _text(data, "id", file)
	procedure.title = _text(data, "title", file)
	procedure.ordered = data.get("ordered", false) == true
	procedure.needs_engine = data.get("needs_engine", false) == true
	procedure.ends_when_complete = data.get("ends_when_complete", false) == true
	procedure.ends_when = _condition(data, "ends_when", file)
	procedure.starts_when = _condition(data, "starts_when", file)
	procedure.skip_if = _condition(data, "skip_if", file)
	procedure.next_text = data.get("next_text", "")
	procedure.next_control = data.get("next_control", "")
	if procedure.next_control != "" and not AirplaneState.has_key(procedure.next_control):
		errors.append("%s: unknown next_control '%s'" % [file, procedure.next_control])
	procedure.targets.assign(data.get("targets", []))
	if procedure.ends_when == null and not procedure.ends_when_complete:
		errors.append("%s: needs 'ends_when' or 'ends_when_complete'" % file)
	var seen: Array[String] = []
	for entry: Variant in data.get("steps", []):
		if not entry is Dictionary:
			errors.append("%s: a step isn't an object" % file)
			continue
		var step := _step(entry, file)
		if step.id in seen:
			errors.append("%s, step '%s': used twice" % [file, step.id])
		seen.append(step.id)
		procedure.steps.append(step)
	return procedure if errors.size() == before else null


func load_phases(ids: Array) -> Array[Procedure]:
	var phases: Array[Procedure] = []
	for id: Variant in ids:
		var phase := load_procedure(PROCEDURES + str(id) + ".json")
		if phase != null:
			phases.append(phase)
	return phases


## Returns the mission, or an empty dictionary if anything is wrong with it.
func load_mission(path: String) -> Dictionary:
	var before := errors.size()
	var data := _read(path)
	if errors.size() > before:
		return {}
	var file := path.get_file()
	for field: String in ["id", "title", "briefing", "tip"]:
		_text(data, field, file)
	if not data.get("number") is float:
		errors.append("%s: missing 'number'" % file)
	var start: Dictionary = data.get("start", {})
	for key: String in start:
		if not AirplaneState.has_key(key):
			errors.append("%s: unknown start key '%s'" % [file, key])
	if (data.get("phases", []) as Array).is_empty():
		errors.append("%s: missing 'phases'" % file)
	load_phases(data.get("phases", []))
	var total := 0.0
	var weights: Dictionary = data.get("weights", {})
	for part: String in weights:
		total += float(weights[part])
	if total != 100.0:
		errors.append("%s: weights add up to %s, not 100" % [file, total])
	_condition(data, "ends_when", file)
	return data if errors.size() == before else {}


func _step(data: Dictionary, file: String) -> Procedure.Step:
	var step := Procedure.Step.new()
	step.id = str(data.get("id", "?"))
	var where := "%s, step '%s'" % [file, step.id]
	_text(data, "id", where)
	step.text = _text(data, "text", where)
	step.why = _text(data, "why", where)
	step.kind = _text(data, "kind", where)
	step.control = _text(data, "control", where)
	step.critical = data.get("critical", false) == true
	if step.critical:
		step.catch_line = _text(data, "catch", where)
	if step.kind not in ["do", "hold", "look"]:
		errors.append("%s: unknown kind '%s'" % [where, step.kind])
	if not AirplaneState.has_key(step.control):
		errors.append("%s: unknown control '%s'" % [where, step.control])
	step.when = _condition(data, "when", where)
	if step.when == null and not data.has("when"):
		errors.append("%s: missing 'when'" % where)
	step.only_if = _condition(data, "only_if", where)
	step.no_skip_to = data.get("no_skip_to", false) == true
	step.needs_engine = data.get("needs_engine", false) == true
	step.takes_time = data.get("takes_time", false) == true
	for entry: Variant in data.get("needs", []):
		if not entry is Dictionary or not entry.has("when"):
			errors.append("%s: a need is missing 'when'" % where)
			continue
		var need := Procedure.Need.new()
		need.when = _condition(entry, "when", where)
		need.text = _text(entry, "text", where)
		need.control = _text(entry, "control", where)
		if not AirplaneState.has_key(need.control):
			errors.append("%s: unknown control '%s'" % [where, need.control])
		step.needs.append(need)
	return step


func _condition(data: Dictionary, field: String, where: String) -> Condition:
	if not data.has(field):
		return null
	if not data[field] is Dictionary:
		errors.append("%s: '%s' isn't a condition" % [where, field])
		return null
	return Condition.parse(data[field], errors, where)


func _text(data: Dictionary, field: String, where: String) -> String:
	var value: Variant = data.get(field)
	if not value is String or value == "":
		errors.append("%s: missing '%s'" % [where, field])
		return ""
	return value


func _read(path: String) -> Dictionary:
	var file := path.get_file()
	if not FileAccess.file_exists(path):
		errors.append("%s: file not found" % file)
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s, line %d: %s" % [file, json.get_error_line() + 1, json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		errors.append("%s: isn't an object" % file)
		return {}
	return json.data
