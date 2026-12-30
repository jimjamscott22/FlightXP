class_name TestCase
extends RefCounted
## Base class for tests. Every test must end with done(): GDScript abandons a
## function on a runtime error without failing, so reaching the end is proof.

var failures: Array[String] = []
var checks := 0
var finished := false


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func near(actual: float, expected: float, tolerance: float, message: String) -> void:
	check(absf(actual - expected) <= tolerance,
			"%s: got %s, wanted %s ± %s" % [message, actual, expected, tolerance])


func done() -> void:
	finished = true
