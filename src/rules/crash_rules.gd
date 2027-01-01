class_name CrashRules
extends RefCounted
## What counts as a crash. Returns the reason in plain words, or nothing.

const HARDEST_FPM := 700.0
const WORST_BANK := 15.0
const LOWEST_NOSE := -3.0
const FEET := 3.28084


static func check(state: AirplaneState, world: Dictionary, fields_allowed: bool) -> String:
	if state.broken_up:
		return "The airplane broke up. It was going far faster than it is built to."
	var struck := Scenery.hit(state, world)
	if struck != "":
		return struck
	for touchdown in state.touchdowns:
		if touchdown.fpm > HARDEST_FPM:
			return "Hit the ground at %d feet per minute. The wheels can't take that." % roundi(touchdown.fpm)
		var posture := _posture(touchdown.bank_deg, touchdown.pitch_deg)
		if posture != "":
			return posture
		if not _on_airport(touchdown, world) and not (fields_allowed and _in_field(touchdown, world)):
			return "Came down off the airport, where there's no room to stop."
	# Rolling over onto a wing counts. Dipping the nose while braking doesn't.
	if state.on_ground:
		var posture := _posture(state.bank_deg, 0.0)
		if posture != "":
			return posture
	# The wheels are the only thing that holds the airplane up.
	if state.position.z > -0.4:
		return "The airplane hit the ground."
	return ""


static func _posture(bank_deg: float, pitch_deg: float) -> String:
	if absf(bank_deg) > WORST_BANK:
		return "A wingtip hit the ground."
	if pitch_deg < LOWEST_NOSE:
		return "The nose hit the ground first."
	return ""


static func _on_airport(touchdown: Dictionary, world: Dictionary) -> bool:
	var side: float = world.runway.width_ft / 2.0 + world.grounds.side_ft
	var end: float = world.grounds.end_ft
	return (absf(touchdown.north_ft) <= side and touchdown.east_ft >= -end
			and touchdown.east_ft <= world.runway.length_ft + end)


static func _in_field(touchdown: Dictionary, world: Dictionary) -> bool:
	for field: Dictionary in world.fields:
		if (absf(touchdown.east_ft - field.east_m * FEET) <= field.length_m * FEET / 2.0
				and absf(touchdown.north_ft - field.north_m * FEET) <= field.width_m * FEET / 2.0):
			return true
	return false
