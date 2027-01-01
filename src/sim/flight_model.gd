class_name FlightModel
extends RefCounted
## Turns power, controls, and air into motion. Knows nothing about switches.
## The numbers are from IMPLEMENTATION_PLAN.md, Task 9.
##
## The world is x north, y east, z down, in meters, from the runway 09
## threshold. The body is x forward, y right, z down.

const AIR := 1.225
const AREA := 16.2
const SPAN := 11.0
const CHORD := 1.49
const MASS := 1157.0
const GRAVITY := 9.81
const INERTIA := Vector3(1285.0, 1825.0, 2667.0)

const PARKED_HEIGHT := 1.13  ## of the center of mass, sitting on the wheels
const KNOTS := 1.94384  ## per meter per second
const FEET := 3.28084  ## per meter
const STILL_AIR := 3.0  ## below this speed the air angles mean nothing
const HORN_MARGIN := 0.115  ## radians before the stall

const PARKED_PITCH_DEG := 1.81  ## how the airplane sits on its wheels
const WHEELS: Array[Vector3] = [Vector3(1.2, 0.0, 1.2), Vector3(-0.25, -1.3, 1.2), Vector3(-0.25, 1.3, 1.2)]
const TAIL := Vector3(-4.5, 0.0, 0.22)  ## stops the nose near 13 degrees
const TAIL_DRAG := 0.3
const SPRING := 60000.0  ## newtons per meter of squash
const DAMPING := 6000.0  ## newtons per meter per second
const ROLLING := 0.03
const WHEEL_BRAKES := 0.35  ## main wheels only
const PARKING_BRAKE := 0.22  ## main wheels only
const GRIP := 0.7  ## sideways
const NOSE_WHEEL_DEG := 14.0
const STOPPED := 0.2  ## meters per second
const ARMED_HEIGHT := 3.0  ## meters up before a contact counts as a touchdown

const LIFT_SLOPE := 5.0
const FLAP_LIFT: Array[float] = [0.0, 0.30, 0.55, 0.75]
const FLAP_DRAG: Array[float] = [0.0, 0.010, 0.025, 0.045]
const FLAP_MAX_LIFT: Array[float] = [1.88, 2.22, 2.50, 2.70]


func step(state: AirplaneState, dt: float) -> void:
	var force := Vector3.ZERO  # body
	var moment := Vector3.ZERO  # body
	var air := state.basis.transposed() * state.velocity
	var speed := air.length()
	var alpha := atan2(air.z, air.x) if speed >= STILL_AIR else 0.0
	var beta := asin(clampf(air.y / speed, -1.0, 1.0)) if speed >= STILL_AIR else 0.0
	var rates := state.angular_velocity
	var per_speed := 1.0 / (2.0 * maxf(speed, STILL_AIR))
	var p_hat := rates.x * SPAN * per_speed
	var q_hat := rates.y * CHORD * per_speed
	var r_hat := rates.z * SPAN * per_speed

	var flap := clampf(state.flaps_deg / 10.0, 0.0, 3.0)
	var base := 0.40 + _table(FLAP_LIFT, flap)
	var max_lift := _table(FLAP_MAX_LIFT, flap)
	var stall_angle := (max_lift - base) / LIFT_SLOPE
	var past_stall := maxf(alpha - stall_angle, 0.0)
	var lift := maxf(base + LIFT_SLOPE * alpha, -1.0)
	if past_stall > 0.0:
		lift = maxf(max_lift - 3.0 * past_stall, 0.7)

	var induced := 1.0 / (PI * (SPAN * SPAN / AREA) * 0.75)
	var height := -state.position.z
	if height < SPAN:  # ground effect
		var g := clampf(height / SPAN, 0.1, 1.0)
		induced *= 16.0 * g * g / (1.0 + 16.0 * g * g)
	var drag := (0.035 + _table(FLAP_DRAG, flap) + induced * lift * lift
			+ 0.015 * (1.0 - clampf(state.power_fraction / 0.2, 0.0, 1.0))
			+ 0.8 * past_stall)
	var side := -0.31 * beta + 0.0524 * state.rudder_input

	var pitching := (0.05 + 0.20 * state.trim + 0.45 * state.pitch_input - 0.9 * alpha
			- 12.4 * q_hat - 0.6 * past_stall)
	var rolling := -0.089 * beta - 0.47 * p_hat + 0.096 * r_hat + 0.0534 * state.roll_input
	var yawing := (0.065 * beta - 0.03 * p_hat - 0.099 * r_hat + 0.0184 * state.rudder_input
			- 0.003 * state.roll_input)

	var pressure := 0.5 * AIR * speed * speed * AREA
	if speed > 0.001:
		force -= air / speed * pressure * drag
		var upward := Vector3(air.z, 0.0, -air.x)
		if upward.length_squared() > 0.000001:
			force += upward.normalized() * pressure * lift
		force.y += pressure * side
		moment += Vector3(SPAN * rolling, CHORD * pitching, SPAN * yawing) * pressure
	var aero_side := force.y
	force.x += _thrust(state.power_fraction, maxf(air.x, 0.0), speed * KNOTS)

	var world := state.basis * force + Vector3(0.0, 0.0, MASS * GRAVITY)
	var push := Vector2(world.x, world.y).length()  # what tries to move it along the ground
	var wheels := _wheels(state)
	world += wheels.force
	moment += wheels.moment
	if wheels.touching and state.armed:
		_touch_down(state)
	state.velocity += world / MASS * dt
	var spin := state.angular_velocity
	spin += (moment - spin.cross(INERTIA * spin)) / INERTIA * dt
	state.angular_velocity = spin
	# Wheels at rest don't start rolling until the push beats their grip.
	if wheels.touching and push < wheels.hold and Vector2(state.velocity.x, state.velocity.y).length() < STOPPED:
		state.velocity.x = 0.0
		state.velocity.y = 0.0
		state.angular_velocity.z = 0.0
		spin.z = 0.0
	state.position += state.velocity * dt
	if spin.length_squared() > 1e-12:
		state.basis = (state.basis * Basis(spin.normalized(), spin.length() * dt)).orthonormalized()

	state.on_ground = wheels.touching
	state.stalled = alpha > stall_angle and not state.on_ground
	state.stall_horn = alpha > stall_angle - HORN_MARGIN and not state.on_ground
	read(state, aero_side + (state.basis.transposed() * wheels.force).y)
	if not state.on_ground and -state.position.z - PARKED_HEIGHT > ARMED_HEIGHT:
		state.armed = true


## Springs, brakes, and steering: everything the ground does to the airplane.
func _wheels(state: AirplaneState) -> Dictionary:
	var total := Vector3.ZERO
	var moment := Vector3.ZERO
	var hold := 0.0
	var touching := false
	var forward := Vector3(state.basis.x.x, state.basis.x.y, 0.0).normalized()
	var steer := state.rudder_input * deg_to_rad(NOSE_WHEEL_DEG) \
			* lerpf(1.0, 0.1, clampf(state.airspeed_kt / 54.0, 0.0, 1.0))
	var contacts := WHEELS + ([TAIL] as Array[Vector3])
	for i in contacts.size():
		var arm := contacts[i]
		var depth := state.position.z + (state.basis * arm).z
		if depth <= 0.0:
			continue
		var moving := state.velocity + state.basis * state.angular_velocity.cross(arm)
		var load_force := maxf(SPRING * depth + DAMPING * moving.z, 0.0)
		var main := i == 1 or i == 2
		var friction := TAIL_DRAG if arm == TAIL else ROLLING
		if main and state.wheel_brakes:
			friction += WHEEL_BRAKES
		if main and state.parking_brake:
			friction += PARKING_BRAKE
		var ahead := forward.rotated(Vector3(0, 0, 1), steer) if i == 0 else forward
		var sideways := Vector3(-ahead.y, ahead.x, 0.0)
		var force := Vector3(0.0, 0.0, -load_force)
		force -= ahead * friction * load_force * clampf(moving.dot(ahead) / STOPPED, -1.0, 1.0)
		force -= sideways * GRIP * load_force * clampf(moving.dot(sideways) / 0.5, -1.0, 1.0)
		total += force
		moment += arm.cross(state.basis.transposed() * force)
		hold += friction * load_force
		touching = touching or arm != TAIL  # a dragging tail isn't "on the ground"
	return {"force": total, "moment": moment, "hold": hold, "touching": touching}


## The first contact after a flight. Recorded before the ground has slowed anything.
func _touch_down(state: AirplaneState) -> void:
	state.armed = false
	state.touchdowns.append({
		"fpm": maxf(state.velocity.z * FEET * 60.0, 0.0),
		"east_ft": state.position.y * FEET, "north_ft": state.position.x * FEET,
		"airspeed_kt": state.airspeed_kt, "bank_deg": state.bank_deg, "pitch_deg": state.pitch_deg,
	})
	state.touchdown_count += 1


## Fills in what the instruments show from where the airplane is and how it moves.
func read(state: AirplaneState, side_force := 0.0) -> void:
	var air := state.basis.transposed() * state.velocity
	var speed := air.length()
	var forward := state.basis.x
	var pitch := asin(clampf(-forward.z, -1.0, 1.0))
	var bank := atan2(state.basis.y.z, state.basis.z.z)
	state.alpha_rad = atan2(air.z, air.x) if speed >= STILL_AIR else 0.0
	state.sideslip_rad = asin(clampf(air.y / speed, -1.0, 1.0)) if speed >= STILL_AIR else 0.0
	state.airspeed_kt = speed * KNOTS
	state.altitude_ft = (-state.position.z - PARKED_HEIGHT) * FEET
	state.vertical_speed_fpm = -state.velocity.z * FEET * 60.0
	state.heading_deg = fposmod(rad_to_deg(atan2(forward.y, forward.x)), 360.0)
	state.pitch_deg = rad_to_deg(pitch)
	state.bank_deg = rad_to_deg(bank)
	state.turn_rate_dps = rad_to_deg((state.angular_velocity.y * sin(bank)
			+ state.angular_velocity.z * cos(bank)) / maxf(cos(pitch), 0.1))
	# The ball swings away from whatever pushes sideways on the airplane.
	state.slip = clampf(-side_force / (MASS * GRAVITY) * 8.0, -1.0, 1.0)
	state.east_ft = state.position.y * FEET
	state.north_ft = state.position.x * FEET


static func attitude(heading_deg: float, pitch_deg: float, bank_deg := 0.0) -> Basis:
	return (Basis(Vector3(0, 0, 1), deg_to_rad(heading_deg))
			* Basis(Vector3(0, 1, 0), deg_to_rad(pitch_deg))
			* Basis(Vector3(1, 0, 0), deg_to_rad(bank_deg)))


func _thrust(power: float, forward_speed: float, knots: float) -> float:
	if forward_speed <= 15.0:
		return 2800.0 * power * (1.0 - 0.01 * forward_speed)
	var efficiency := 0.60 * knots / 74.0 if knots < 74.0 \
			else minf(0.60 + (knots - 74.0) * 0.18 / 46.0, 0.78)
	return minf(2800.0 * power, 134226.0 * power * efficiency / forward_speed)


func _table(values: Array[float], at: float) -> float:
	var low := mini(int(at), values.size() - 2)
	return lerpf(values[low], values[low + 1], clampf(at - low, 0.0, 1.0))
