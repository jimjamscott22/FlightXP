extends TestCase


func _phase(critical: Array[bool]) -> Procedure:
	var phase := Procedure.new()
	phase.id = "p"
	for i in critical.size():
		var step := Procedure.Step.new()
		step.id = str(i)
		step.critical = critical[i]
		phase.steps.append(step)
	return phase


func _score(critical: Array[bool], results: Array[String]) -> float:
	var table: Dictionary[String, String] = {}
	for i in results.size():
		table["p/%d" % i] = results[i]
	return Scorekeeper.new().procedure_score(table, [_phase(critical)])


func test_weights() -> void:
	near(_score([true, false], ["done", "missed"]), 75.0, 0.001, "critical counts triple")
	near(_score([false, false], ["late", "fixed"]), 50.0, 0.001, "half credit")
	near(_score([true], ["missed"]), 0.0, 0.001, "nothing")
	done()


func test_star_cutoffs() -> void:
	var expected := {59: 0, 60: 1, 74: 1, 75: 2, 89: 2, 90: 3, 100: 3}
	for grade: int in expected:
		check(Scorekeeper.stars(grade, false, 3) == expected[grade], "%d points" % grade)
	check(Scorekeeper.stars(100, true, 3) == 0, "a crash earns nothing")
	check(Scorekeeper.stars(100, false, 2) == 2, "capped")
	done()


func test_grade_rounds_down() -> void:
	var keeper := Scorekeeper.new()
	check(keeper.grade({"procedure": 89.99}, {"procedure": 100}) == 89, "no gifts")
	check(keeper.grade({"procedure": 100.0}, {"procedure": 100}) == 100, "but no thefts")
	check(keeper.grade({"procedure": 50.0, "flying": 100.0}, {"procedure": 40, "flying": 60}) == 80, "weighted")
	done()
