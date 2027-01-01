class_name FlightInput
extends RefCounted
## Turns held keys into smooth commands. Knows keys, not rules.

const EASE_IN := 0.6  ## seconds to full deflection
const EASE_OUT := 0.3  ## seconds to center again
const LEVER_RATE := 0.5  ## throttle and mixture travel per second
const TRIM_RATE := 0.25
const ASSIST := 3.0  ## rudder per radian of sideslip
const FLAP_NOTCHES: Array[int] = [0, 10, 20, 30]

## Every key that flies the airplane. Looking, checklist, and pause belong to the screen.
const KEYS: Array[Key] = [
	KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Z, KEY_X, KEY_PAGEUP, KEY_PAGEDOWN,
	KEY_HOME, KEY_END, KEY_F, KEY_V, KEY_T, KEY_G, KEY_B,
]

var invert_pitch := false
var turn_assist := true

var _pitch := 0.0
var _roll := 0.0
var _rudder := 0.0
var _assisting := false
var _braking := false
var _flap_keys := 0


## held maps each held keycode to true. Returns only the controls that should move,
## so that the mouse keeps whatever the keyboard isn't using.
func update(held: Dictionary, state: AirplaneState, dt: float) -> Dictionary:
	var commands := {}
	var pitch_want := _pull(held, KEY_UP, KEY_DOWN) * (-1.0 if invert_pitch else 1.0)
	if pitch_want != 0.0 or _pitch != 0.0:
		_pitch = _ease(_pitch, pitch_want, dt)
		commands.pitch_input = _pitch
	var roll_want := _pull(held, KEY_LEFT, KEY_RIGHT)
	if roll_want != 0.0 or _roll != 0.0:
		_roll = _ease(_roll, roll_want, dt)
		commands.roll_input = _roll
	_steer(held, state, dt, commands)

	var power := _pull(held, KEY_PAGEDOWN, KEY_PAGEUP)
	if power != 0.0:
		commands.throttle = clampf(state.throttle + power * LEVER_RATE * dt, 0.0, 1.0)
	var richness := _pull(held, KEY_END, KEY_HOME)
	if richness != 0.0:
		commands.mixture = clampf(state.mixture + richness * LEVER_RATE * dt, 0.0, 1.0)
	var trim := _pull(held, KEY_T, KEY_G)
	if trim != 0.0:
		commands.trim = clampf(state.trim + trim * TRIM_RATE * dt, -1.0, 1.0)

	var flaps := int(_pull(held, KEY_F, KEY_V))
	if flaps != _flap_keys and flaps != 0:
		var notch := clampi(FLAP_NOTCHES.find(state.flaps_lever) + flaps, 0, FLAP_NOTCHES.size() - 1)
		commands.flaps_lever = FLAP_NOTCHES[notch]
	_flap_keys = flaps

	var braking := held.has(KEY_B)
	if braking != _braking:
		_braking = braking
		commands.wheel_brakes = braking
	return commands


## Lets go of the yoke, rudder, and brakes. Used when keys can't be trusted to come up.
func release_all() -> Dictionary:
	_pitch = 0.0
	_roll = 0.0
	_rudder = 0.0
	_assisting = false
	_braking = false
	_flap_keys = 0
	return {"pitch_input": 0.0, "roll_input": 0.0, "rudder_input": 0.0, "wheel_brakes": false}


func _steer(held: Dictionary, state: AirplaneState, dt: float, commands: Dictionary) -> void:
	var want := _pull(held, KEY_Z, KEY_X)
	var helping := want == 0.0 and turn_assist and not state.on_ground
	if helping:
		_assisting = true
		_rudder = 0.0
		commands.rudder_input = clampf(ASSIST * state.sideslip_rad, -1.0, 1.0)
		return
	if want != 0.0 or _rudder != 0.0:
		_rudder = _ease(_rudder, want, dt)
		commands.rudder_input = _rudder
	elif _assisting:
		commands.rudder_input = 0.0
	_assisting = false


func _pull(held: Dictionary, negative: Key, positive: Key) -> float:
	return float(held.has(positive)) - float(held.has(negative))


func _ease(from: float, to: float, dt: float) -> float:
	var returning := to == 0.0 or from * to < 0.0
	return move_toward(from, 0.0 if returning else to, dt / (EASE_OUT if returning else EASE_IN))
