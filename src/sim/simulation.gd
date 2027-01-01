class_name Simulation
extends RefCounted
## The airplane. Changes only through commands and fixed ticks.

const TICK := 1.0 / 120.0
const MAX_CATCH_UP := 0.25

var state := AirplaneState.new()
var time := 0.0

var _systems := Systems.new()
var _flight := FlightModel.new()
var _backlog := 0.0
var _looks: Array[String] = []


func _init() -> void:
	_set_down(WorldData.load_world().pad)


## Starts over from the given control positions and readings.
func reset(start: Dictionary) -> void:
	state = AirplaneState.new()
	time = 0.0
	_backlog = 0.0
	_looks = []
	_set_down(WorldData.load_world().pad)
	for key: String in start:
		if AirplaneState.has_key(key) and not command(key, start[key]):
			state.set(key, start[key])


## Moves the airplane onto the runway. Only works on the ground with the engine running.
func line_up() -> bool:
	if not state.on_ground or not state.engine_running or state.lined_up:
		return false
	_set_down(WorldData.load_world().line_up)
	state.lined_up = true
	return true


## Moves the airplane back to the pad. Only once it has landed and stopped.
func clear_runway() -> bool:
	if (state.cleared_runway or state.touchdown_count == 0 or not state.on_ground
			or state.velocity.length() > 0.5):
		return false
	_set_down(WorldData.load_world().pad)
	state.cleared_runway = true
	return true


## Puts the airplane somewhere in the air, wings level, moving along its heading.
func place(east_m: float, north_m: float, height_m: float, heading_deg: float,
		airspeed_kt: float, pitch_deg: float) -> void:
	state.position = Vector3(north_m, east_m, -height_m)
	state.basis = FlightModel.attitude(heading_deg, pitch_deg)
	state.velocity = Vector3(cos(deg_to_rad(heading_deg)), sin(deg_to_rad(heading_deg)), 0.0) \
			* (airspeed_kt / FlightModel.KNOTS)
	state.angular_velocity = Vector3.ZERO
	state.on_ground = false
	state.armed = height_m - FlightModel.PARKED_HEIGHT > FlightModel.ARMED_HEIGHT
	_flight.read(state)


## Stands the airplane still on its wheels.
func _set_down(spot: Dictionary) -> void:
	state.position = Vector3(spot.north_m, spot.east_m, -FlightModel.PARKED_HEIGHT)
	state.basis = FlightModel.attitude(spot.heading_deg, FlightModel.PARKED_PITCH_DEG)
	state.velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO
	state.on_ground = true
	state.armed = false
	_flight.read(state)


## Moves a control. Returns false if the key or value makes no sense.
func command(key: String, value: Variant) -> bool:
	if key in AirplaneState.SWITCHES:
		if typeof(value) != TYPE_BOOL:
			return false
		state.set(key, value)
		return true
	if AirplaneState.POSITIONS.has(key):
		var options: Array = AirplaneState.POSITIONS[key]
		for option: Variant in options:
			if _same(option, value):
				state.set(key, option)
				return true
		return false
	if AirplaneState.RANGES.has(key):
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)):
			return false
		var limits: Vector2 = AirplaneState.RANGES[key]
		state.set(key, clampf(float(value), limits.x, limits.y))
		return true
	return false


## The player checked a gauge or control.
func look(key: String) -> void:
	_looks.append(key)


func take_looks() -> Array[String]:
	var taken := _looks
	_looks = []
	return taken


func tick() -> void:
	time += TICK
	_systems.step(state, TICK)
	_flight.step(state, TICK)


func run_for(seconds: float) -> void:
	for i in roundi(seconds / TICK):
		tick()


## Runs as many ticks as fit in delta. Long hitches are dropped, not replayed.
func advance(delta: float) -> int:
	var ticks := ticks_due(delta)
	for i in ticks:
		tick()
	return ticks


func ticks_due(delta: float) -> int:
	_backlog = minf(_backlog + delta, MAX_CATCH_UP)
	var ticks := int(_backlog / TICK + 0.0001)
	_backlog = maxf(_backlog - ticks * TICK, 0.0)
	return ticks


func _same(option: Variant, value: Variant) -> bool:
	if option is String:
		return value is String and option == value
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and float(option) == float(value)
