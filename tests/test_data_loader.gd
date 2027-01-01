extends TestCase

const DT := 1.0 / 120.0


func _parse(data: Dictionary) -> Condition:
	var errors: Array[String] = []
	var condition := Condition.parse(data, errors, "test")
	check(errors.is_empty(), "no errors: %s" % [errors])
	return condition


func _yes(data: Dictionary, state: AirplaneState) -> bool:
	return _parse(data).update(state, DT)


func test_operators_and_groups() -> void:
	var state := AirplaneState.new()
	state.rpm = 1000.0
	state.master = true
	check(_yes({"key": "rpm", "op": "==", "value": 1000}, state), "==")
	check(not _yes({"key": "rpm", "op": "!=", "value": 1000}, state), "!=")
	check(not _yes({"key": "rpm", "op": "<", "value": 1000}, state), "<")
	check(_yes({"key": "rpm", "op": "<=", "value": 1000}, state), "<=")
	check(not _yes({"key": "rpm", "op": ">", "value": 1000}, state), ">")
	check(_yes({"key": "rpm", "op": ">=", "value": 1000}, state), ">=")
	check(_yes({"key": "rpm", "between": [1000, 1100]}, state), "between includes its ends")
	check(not _yes({"key": "rpm", "between": [1001, 1100]}, state), "outside between")
	check(_yes({"key": "ignition", "op": "==", "value": "OFF"}, state), "text")
	var on := {"key": "master", "op": "==", "value": true}
	var off := {"key": "master", "op": "==", "value": false}
	check(_yes({"any": [off, on]}, state), "any")
	check(not _yes({"all": [off, on]}, state), "all")
	check(_yes({"all": [on, on]}, state), "all true")
	done()


func test_for_seconds_restarts() -> void:
	var state := AirplaneState.new()
	var condition := _parse({"key": "master", "op": "==", "value": true, "for_seconds": 3})
	var ever := false
	state.master = true
	for i in 240:
		ever = condition.update(state, DT) or ever
	state.master = false
	ever = condition.update(state, DT) or ever
	state.master = true
	for i in 240:
		ever = condition.update(state, DT) or ever
	check(not ever, "never held for 3 s")
	for i in 121:
		ever = condition.update(state, DT) or ever
	check(ever, "now it has")
	done()


func _write(text: String) -> String:
	var path := "user://test_procedure.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path


func _error_for(text: String) -> String:
	var loader := DataLoader.new()
	check(loader.load_procedure(_write(text)) == null, "refused")
	return "\n".join(loader.errors)


func _step(extra: Dictionary) -> String:
	var step := {"id": "pump_on", "text": "Pump on", "kind": "do", "control": "fuel_pump",
			"when": {"key": "fuel_pump", "op": "==", "value": true}, "why": "Because."}
	step.merge(extra, true)
	for key: String in extra:
		if extra[key] == null:
			step.erase(key)
	return JSON.stringify({"id": "p", "title": "P", "ordered": true,
			"ends_when_complete": true, "steps": [step]})


func test_unknown_key_is_reported() -> void:
	var error := _error_for(_step({"when": {"key": "fuel_pmup", "op": "==", "value": true}}))
	for word: String in ["test_procedure.json", "pump_on", "fuel_pmup"]:
		check(error.contains(word), "%s is in: %s" % [word, error])
	done()


func test_wrong_value_type_is_reported() -> void:
	for value: Variant in ["on", 1]:
		var error := _error_for(_step({"when": {"key": "fuel_pump", "op": "==", "value": value}}))
		check(error.contains("fuel_pump"), "names the key: " + error)
	check(_error_for(_step({"when": {"key": "ignition", "op": "==", "value": "BTOH"}}))
			.contains("BTOH"), "names the impossible position")
	done()


func test_broken_json_is_reported() -> void:
	var error := _error_for("{\n\"id\": \"p\",\n oops\n}")
	check(error.contains("test_procedure.json") and error.contains("line 3"), error)
	done()


func test_missing_field_is_reported() -> void:
	check(_error_for(_step({"why": null})).contains("why"), "needs why")
	check(_error_for(_step({"critical": true})).contains("catch"), "critical needs catch")
	check(_error_for(_step({"kind": "guess"})).contains("kind"), "bad kind")
	check(_error_for(_step({"control": "nope"})).contains("nope"), "bad control")
	var loader := DataLoader.new()
	check(loader.load_procedure("res://missing.json") == null, "missing file")
	check(loader.errors[0].contains("missing.json"), "names the missing file")
	done()


func test_all_shipped_files_load() -> void:
	var files := DirAccess.get_files_at("res://data/procedures")
	check(files.size() >= 5, "five files")
	for file: String in files:
		var loader := DataLoader.new()
		var procedure := loader.load_procedure("res://data/procedures/" + file)
		check(procedure != null, "%s: %s" % [file, loader.errors])
		if procedure != null:
			check(procedure.id == file.get_basename(), "id matches file name")
			check(not procedure.steps.is_empty(), "has steps")
	done()
