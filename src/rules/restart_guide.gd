class_name RestartGuide
extends RefCounted
## Works out the next thing to do when the engine should be running and isn't.


## Returns {"text", "why", "control"} for the next move toward a running engine.
static func advise(state: AirplaneState) -> Dictionary:
	if state.engine_running:
		return _say("Mixture: rich, quickly", "She caught, but she'll quit without a real fuel supply.", "mixture")
	if not state.master:
		return _say("Master switch: on", "The starter and the fuel pump both need electricity.", "master")
	if not state.fuel_shutoff_in:
		return _say("Fuel shutoff: push in", "The engine used up the fuel in the lines. This lets more through.", "fuel_shutoff_in")
	if state.flooded:
		var left := ceili(Systems.FLOOD_CLEAR - state.flood_clear_s)
		return _say("Flooded. Mixture to cut-off for %d seconds" % left,
				"Too much priming fuel. With the mixture off, it clears by itself.", "mixture")
	if state.throttle < 0.03 or state.throttle > 0.15:
		return _say("Throttle: open slightly", "Just enough air to start on.", "throttle")
	if state.prime_s < Systems.PRIMED_AT:
		if not state.fuel_pump:
			return _say("Fuel pump: on", "Starting uses up the priming fuel, so she needs priming again.", "fuel_pump")
		return _say("Mixture: rich for 3 seconds", "Priming. Watch the fuel flow, and don't go past ten seconds.", "mixture")
	if state.mixture > Systems.CUT_OFF:
		return _say("Mixture: back to cut-off", "She's primed. Any more and she floods.", "mixture")
	if state.fuel_pump:
		return _say("Fuel pump: off", "It has done its job.", "fuel_pump")
	return _say("Key: hold at Start until she catches", "It takes about a second. Then let go and bring the mixture to rich.", "ignition")


static func _say(text: String, why: String, control: String) -> Dictionary:
	return {"text": text, "why": why, "control": control}
