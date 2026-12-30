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


## Starts the engine by the book.
func start_engine(sim: Simulation) -> void:
	sim.command("fuel_shutoff_in", true)
	sim.command("fuel_selector", "BOTH")
	sim.command("master", true)
	sim.command("throttle", 0.1)
	sim.command("fuel_pump", true)
	sim.command("mixture", 1.0)
	sim.run_for(4.0)
	sim.command("mixture", 0.0)
	sim.command("fuel_pump", false)
	sim.command("ignition", "START")
	sim.run_for(1.5)
	sim.command("mixture", 1.0)
	sim.command("ignition", "BOTH")
	sim.run_for(2.0)
