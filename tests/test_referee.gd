extends TestCase

const DT := 1.0 / 120.0

var _state: AirplaneState
var _referee: Referee
var _findings: Array[Dictionary]


func _when(key: String, value: Variant) -> Dictionary:
	return {"key": key, "op": "==", "value": value}


func _phase(id: String, ordered: bool, steps: Array, ends: Dictionary, extra := {}) -> Procedure:
	var errors: Array[String] = []
	var phase := Procedure.new()
	phase.id = id
	phase.ordered = ordered
	phase.ends_when = Condition.parse(ends, errors, id)
	if extra.has("starts_when"):
		phase.starts_when = Condition.parse(extra.starts_when, errors, id)
	if extra.has("skip_if"):
		phase.skip_if = Condition.parse(extra.skip_if, errors, id)
	phase.ends_when_complete = extra.get("complete", false)
	for entry: Array in steps:
		var step := Procedure.Step.new()
		step.id = entry[0]
		step.when = Condition.parse(entry[1], errors, id)
		step.control = entry[1].get("key", "")
		step.kind = entry[2] if entry.size() > 2 else "do"
		phase.steps.append(step)
	check(errors.is_empty(), "test data is valid: %s" % [errors])
	return phase


func _begin(phases: Array[Procedure]) -> void:
	_state = AirplaneState.new()
	_referee = Referee.new()
	_findings = []
	_referee.setup(phases, _state)


func _tick(count := 2, looks: Array[String] = []) -> void:
	for i in count:
		_findings.append_array(_referee.update(_state, looks if i == 0 else ([] as Array[String]), DT))


func _put(key: String, value: Variant) -> void:
	_state.set(key, value)
	_tick()


func _result(key: String) -> String:
	return _referee.results[key]


func _abc() -> void:
	_begin([_phase("p", true, [["a", _when("beacon", true)], ["b", _when("strobe", true)],
			["c", _when("nav_light", true)]], _when("master", true))])


func test_in_order_all_done() -> void:
	_abc()
	for key: String in ["beacon", "strobe", "nav_light", "master"]:
		_put(key, true)
	for id: String in ["p/a", "p/b", "p/c"]:
		check(_result(id) == "done", id)
	check(_referee.current_phase() == null, "finished")
	done()


func test_skip_costs_only_the_skipped_step() -> void:
	_abc()
	for key: String in ["beacon", "nav_light", "strobe"]:
		_put(key, true)
	check(_result("p/a") == "done" and _result("p/c") == "done", "a and c done")
	check(_result("p/b") == "late", "b late")
	done()


func test_never_done_is_missed() -> void:
	_abc()
	for key: String in ["beacon", "nav_light", "master"]:
		_put(key, true)
	check(_result("p/b") == "missed", "b missed")
	check(_findings.any(func(f: Dictionary) -> bool: return f.type == "missed" and f.key == "p/b"), "reported")
	done()


func test_repeated_position() -> void:
	_begin([_phase("m", true, [["r", _when("ignition", "R")], ["both1", _when("ignition", "BOTH")],
			["l", _when("ignition", "L")], ["both2", _when("ignition", "BOTH")]], _when("master", true))])
	_state.ignition = "BOTH"
	_put("ignition", "R")
	_put("ignition", "BOTH")
	_tick(10)
	check(_result("m/both1") == "done", "first Both")
	check(_result("m/both2") == "pending", "second Both waits")
	_put("ignition", "L")
	_put("ignition", "BOTH")
	check(_result("m/both2") == "done", "second Both")
	done()


func test_already_true_waits_its_turn() -> void:
	_state = AirplaneState.new()
	_state.strobe = true
	_referee = Referee.new()
	_referee.setup([_phase("p", true, [["a", _when("beacon", true)], ["b", _when("strobe", true)]],
			_when("master", true))], _state)
	_tick(5)
	check(_result("p/b") == "pending", "b waits")
	_put("beacon", true)
	check(_result("p/b") == "done", "b counts at its turn")
	done()


func test_hold_broken_before_end() -> void:
	_begin([_phase("p", false, [["h", _when("fuel_shutoff_in", true), "hold"],
			["d", _when("beacon", true)]], _when("master", true))])
	_put("fuel_shutoff_in", true)
	_put("beacon", true)
	check(_result("p/h") == "done", "held so far")
	_state.fuel_shutoff_in = false
	_state.beacon = false
	_put("master", true)
	check(_result("p/h") == "missed", "hold broken")
	check(_result("p/d") == "done", "a do step stays done")
	done()


func test_look() -> void:
	_begin([_phase("p", false, [["l", {"key": "rpm", "op": ">=", "value": 1000}, "look"]], _when("master", true))])
	_tick(2, ["rpm"])
	check(_result("p/l") == "pending", "wrong reading")
	check(_findings.any(func(f: Dictionary) -> bool: return f.type == "look_wrong"), "told so")
	_state.rpm = 1500.0
	_tick(5)
	check(_result("p/l") == "pending", "reading alone isn't looking")
	_tick(1, ["rpm"])
	check(_result("p/l") == "done", "looked at the right time")
	done()


func test_one_look_one_step() -> void:
	var rpm := {"key": "rpm", "op": "<", "value": 1000}
	_begin([_phase("p", true, [["l1", rpm, "look"], ["l2", rpm, "look"]], _when("master", true))])
	_tick(3, ["rpm"])
	check(_result("p/l1") == "done" and _result("p/l2") == "pending", "only one")
	_tick(3, ["rpm"])
	check(_result("p/l2") == "done", "second look")
	done()


func test_priming_still_counts() -> void:
	_begin([_phase("p", true, [["prime", {"key": "mixture", "op": ">=", "value": 0.95, "for_seconds": 1}],
			["cut", {"key": "mixture", "op": "<=", "value": 0.05}]], _when("master", true))])
	_state.mixture = 1.0
	_tick(125)
	_put("mixture", 0.0)
	check(_result("p/prime") == "done" and _result("p/cut") == "done", "both count")
	done()


func _miss_shutoff() -> void:
	_begin([_phase("p", false, [["h", _when("fuel_shutoff_in", true), "hold"]], _when("master", true)),
			_phase("q", false, [["x", _when("beacon", true)]], _when("strobe", true))])
	_put("master", true)
	check(_result("p/h") == "missed", "missed first")
	_referee.open_catch("p/h")


func test_catch_fixed_in_time() -> void:
	_miss_shutoff()
	_tick(9 * 120)
	_put("fuel_shutoff_in", true)
	check(_result("p/h") == "fixed", "fixed at 9 s")
	_miss_shutoff()
	_tick(11 * 120)
	_put("fuel_shutoff_in", true)
	check(_result("p/h") == "missed", "too late at 11 s")
	done()


func test_recheck_works_without_time() -> void:
	_miss_shutoff()
	var before := _referee.time
	_state.fuel_shutoff_in = true
	var found := _referee.recheck(_state, [])
	check(found.size() == 1 and found[0].type == "fixed", "fixed while paused")
	near(_referee.time, before, 0.0, "no time passed")
	done()


func test_no_catch_no_fix() -> void:
	_miss_shutoff()
	_referee.close_catch("p/h")
	_put("fuel_shutoff_in", true)
	check(_result("p/h") == "missed", "stays missed")
	done()


func test_starts_when_jumps_ahead() -> void:
	_begin([_phase("one", false, [["a", _when("beacon", true)]], _when("strobe", true)),
			_phase("two", false, [["b", _when("beacon", true)]], _when("strobe", true)),
			_phase("three", false, [["c", _when("nav_light", true)]], _when("strobe", true),
			{"starts_when": _when("on_ground", false)})])
	_put("on_ground", false)
	check(_result("one/a") == "missed" and _result("two/b") == "missed", "skipped phases missed")
	check(_referee.current_phase().id == "three", "jumped")
	done()


func test_skip_if_drops_a_phase() -> void:
	_begin([_phase("one", false, [["a", _when("beacon", true)]], _when("strobe", true)),
			_phase("two", false, [["b", _when("taxi_light", true)]], _when("nav_light", true),
			{"skip_if": _when("beacon", true)})])
	_put("beacon", true)
	_put("strobe", true)
	check(not _referee.results.has("two/b"), "dropped from results")
	check(_referee.current_phase() == null, "nothing left")
	done()


func test_finish_judges_then_misses() -> void:
	_begin([_phase("one", false, [["a", _when("beacon", true)], ["b", _when("strobe", true)]], _when("master", true)),
			_phase("two", false, [["c", _when("beacon", true)]], _when("nav_light", true))])
	_state.beacon = true
	_referee.finish(_state)
	check(_result("one/a") == "done", "judged once more")
	check(_result("one/b") == "missed" and _result("two/c") == "missed", "the rest missed")
	done()


func test_ends_when_complete() -> void:
	_begin([_phase("p", true, [["a", _when("beacon", true)]], _when("master", true), {"complete": true})])
	_put("beacon", true)
	check(_referee.current_phase() == null, "ended by completion")
	done()
