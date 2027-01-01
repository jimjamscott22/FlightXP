class_name AirplaneState
extends RefCounted
## Every control position and reading in the airplane. Holds no rules.

const SWITCHES: Array[String] = [
	"master", "avionics", "fuel_pump", "beacon", "landing_light", "taxi_light",
	"nav_light", "strobe", "parking_brake", "wheel_brakes", "belts_fastened",
	"fuel_shutoff_in",
]
const POSITIONS: Dictionary[String, Array] = {
	"ignition": ["OFF", "R", "L", "BOTH", "START"],
	"fuel_selector": ["LEFT", "BOTH", "RIGHT"],
	"flaps_lever": [0, 10, 20, 30],
}
const RANGES: Dictionary[String, Vector2] = {
	"throttle": Vector2(0, 1),
	"mixture": Vector2(0, 1),
	"trim": Vector2(-1, 1),
	"pitch_input": Vector2(-1, 1),
	"roll_input": Vector2(-1, 1),
	"rudder_input": Vector2(-1, 1),
}
const CONTROLS: Array[String] = [
	"master", "avionics", "fuel_pump", "beacon", "landing_light", "taxi_light",
	"nav_light", "strobe", "parking_brake", "wheel_brakes", "belts_fastened",
	"fuel_shutoff_in", "ignition", "fuel_selector", "flaps_lever", "throttle",
	"mixture", "trim", "pitch_input", "roll_input", "rudder_input",
]
const READINGS: Array[String] = [
	"airspeed_kt", "altitude_ft", "vertical_speed_fpm", "heading_deg",
	"pitch_deg", "bank_deg", "turn_rate_dps", "slip", "east_ft", "north_ft",
	"on_ground", "stalled", "stall_horn", "rpm", "engine_running",
	"power_fraction", "fuel_flow_gph", "oil_pressure_psi", "oil_temp_f",
	"vacuum_inhg", "ammeter_a", "fuel_left_gal", "fuel_right_gal",
	"fuel_left_gauge", "fuel_right_gauge", "flaps_deg", "flaps_jammed",
	"lined_up", "cleared_runway", "touchdown_count", "broken_up",
]

# Controls
var master := false
var avionics := false
var fuel_pump := false
var beacon := false
var landing_light := false
var taxi_light := false
var nav_light := false
var strobe := false
var parking_brake := true
var wheel_brakes := false
var belts_fastened := false
var fuel_shutoff_in := false  ## true = pushed in = fuel can flow
var ignition := "OFF"
var fuel_selector := "RIGHT"
var flaps_lever := 0
var throttle := 0.0
var mixture := 0.0
var trim := 0.0  ## positive = nose up
var pitch_input := 0.0
var roll_input := 0.0
var rudder_input := 0.0

# Motion
var airspeed_kt := 0.0
var altitude_ft := 0.0
var vertical_speed_fpm := 0.0
var heading_deg := 90.0
var pitch_deg := 0.0
var bank_deg := 0.0
var turn_rate_dps := 0.0
var slip := 0.0
var east_ft := 0.0
var north_ft := 0.0
var on_ground := true
var stalled := false
var stall_horn := false

# Engine
var rpm := 0.0
var engine_running := false
var power_fraction := 0.0
var fuel_flow_gph := 0.0
var oil_pressure_psi := 0.0
var oil_temp_f := 60.0
var vacuum_inhg := 0.0
var ammeter_a := 0.0

# Fuel and flaps
var fuel_left_gal := 26.5
var fuel_right_gal := 26.5
var fuel_left_gauge := 0.0
var fuel_right_gauge := 0.0
var flaps_deg := 0.0
var flaps_jammed := false

# Events
var lined_up := false
var cleared_runway := false
var touchdown_count := 0
var broken_up := false

# Where it is and how it moves: x north, y east, z down, meters. Not for checklists.
var position := Vector3(0.0, 0.0, -1.13)
var velocity := Vector3.ZERO
var basis := Basis(Vector3(0, 0, 1), PI / 2.0)  ## body to world; starts facing east
var angular_velocity := Vector3.ZERO  ## body: roll, pitch, yaw, radians per second
var alpha_rad := 0.0
var sideslip_rad := 0.0
var touchdowns: Array[Dictionary] = []  ## each {fpm, east_ft, north_ft, airspeed_kt, bank_deg, pitch_deg}
var armed := false  ## flown high enough that the next contact is a touchdown

# Strain: not available to checklists
var flap_strain_s := 0.0
var overspeed_s := 0.0

# Engine internals: not available to checklists
var line_fuel := 40.0
var prime_s := 0.0
var flooded := false
var flood_clear_s := 0.0
var crank_s := 0.0
var lean_after_catch_s := -1.0  ## seconds since catching without fuel; -1 = settled
var windmill_s := 0.0


static func is_control(key: String) -> bool:
	return key in CONTROLS


static func has_key(key: String) -> bool:
	return key in CONTROLS or key in READINGS


func get_value(key: String) -> Variant:
	return get(key) if has_key(key) else null
