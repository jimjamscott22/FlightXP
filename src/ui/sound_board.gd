class_name SoundBoard
extends Node
## Every sound in the game, made from arithmetic when the board is built.

const RATE := 22050
const IDLE_PITCH_RPM := 1200.0  ## the engine loop plays at its own pitch here

var _players: Dictionary[String, AudioStreamPlayer] = {}
var _switches: Array = []
var _touchdowns := 0
var _caption := ""


func _init() -> void:
	var noise := RandomNumberGenerator.new()
	noise.seed = 172
	var hiss := {"low": 0.0}
	_add("engine", _wave(1.0, true, func(t: float) -> float:
		var tone := sin(TAU * 40.0 * t) + 0.6 * sin(TAU * 80.0 * t) + 0.35 * sin(TAU * 120.0 * t + 1.0)
		return 0.28 * tone + 0.06 * noise.randf_range(-1.0, 1.0)))
	_add("wind", _wave(2.0, true, func(_t: float) -> float:
		hiss.low = lerpf(hiss.low, noise.randf_range(-1.0, 1.0), 0.18)
		return 0.7 * hiss.low))
	_add("starter", _wave(0.5, true, func(t: float) -> float:
		return (0.25 * sin(TAU * 220.0 * t) + 0.15 * sin(TAU * 332.0 * t)) * (0.6 + 0.4 * sin(TAU * 12.0 * t))))
	_add("horn", _wave(0.5, true, func(t: float) -> float:
		return 0.22 * signf(sin(TAU * 420.0 * t)) + 0.1 * sin(TAU * 844.0 * t)))
	_add("click", _wave(0.03, false, func(t: float) -> float:
		return 0.5 * noise.randf_range(-1.0, 1.0) * exp(-t * 180.0)))
	_add("chirp", _wave(0.25, false, func(t: float) -> float:
		return (0.3 * noise.randf_range(-1.0, 1.0) + 0.3 * sin(TAU * (900.0 - 1200.0 * t) * t)) * exp(-t * 12.0)))
	_add("chime", _wave(0.7, false, func(t: float) -> float:
		return 0.25 * (sin(TAU * 660.0 * t) + 0.5 * sin(TAU * 990.0 * t)) * exp(-t * 6.0)))


## Call once per frame with what is on the screen right now.
func update(state: AirplaneState, caption: String) -> void:
	var turning := state.rpm > 30.0
	_loop("engine", turning, maxf(state.rpm, 100.0) / IDLE_PITCH_RPM,
			-14.0 + 8.0 * state.power_fraction + minf(state.rpm / 400.0, 1.0) * 4.0)
	_loop("wind", state.airspeed_kt > 15.0, 0.8 + state.airspeed_kt / 200.0,
			linear_to_db(clampf(state.airspeed_kt / 220.0, 0.02, 0.7)))
	_loop("starter", state.ignition == "START" and state.master and not state.engine_running, 1.0, -8.0)
	_loop("horn", state.stall_horn, 1.0, -8.0)

	var now := [state.master, state.avionics, state.fuel_pump, state.beacon, state.landing_light,
			state.taxi_light, state.nav_light, state.strobe, state.parking_brake, state.belts_fastened,
			state.fuel_shutoff_in, state.ignition, state.fuel_selector, state.flaps_lever]
	if not _switches.is_empty() and now != _switches:
		_players.click.play()
	_switches = now
	if state.touchdown_count > _touchdowns:
		_players.chirp.play()
	_touchdowns = state.touchdown_count
	if caption != "" and caption != _caption:
		_players.chime.play()
	_caption = caption


## Stops everything, and forgets what was last seen.
func silence() -> void:
	for player: AudioStreamPlayer in _players.values():
		player.stop()
	_switches = []
	_touchdowns = 0
	_caption = ""


func set_paused(on: bool) -> void:
	for player: AudioStreamPlayer in _players.values():
		player.stream_paused = on


func is_sounding(sound: String) -> bool:
	return _players[sound].playing


func pitch_of(sound: String) -> float:
	return _players[sound].pitch_scale


func _add(sound: String, stream: AudioStreamWAV) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	_players[sound] = player


func _loop(sound: String, on: bool, pitch: float, volume_db: float) -> void:
	var player := _players[sound]
	if on:
		player.pitch_scale = pitch
		player.volume_db = volume_db
		if not player.playing:
			player.play()
	elif player.playing:
		player.stop()


func _wave(seconds: float, looping: bool, sample: Callable) -> AudioStreamWAV:
	var count := roundi(seconds * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, roundi(clampf(sample.call(float(i) / RATE), -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
