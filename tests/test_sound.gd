extends TestCase
## Which sounds are playing, and when.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _board() -> SoundBoard:
	var board := SoundBoard.new()
	_tree().root.add_child(board)
	await _tree().process_frame
	return board


func test_sounds_follow_the_airplane() -> void:
	var board: SoundBoard = await _board()
	var state := AirplaneState.new()
	board.update(state, "")
	check(not board.is_sounding("engine"), "quiet when stopped")
	check(not board.is_sounding("horn"), "no horn")
	check(not board.is_sounding("click"), "nothing has been touched")
	state.rpm = 900.0
	board.update(state, "")
	check(board.is_sounding("engine"), "engine")
	var idle := board.pitch_of("engine")
	state.rpm = 2400.0
	board.update(state, "")
	check(board.pitch_of("engine") > idle * 2.0, "pitch follows rpm")
	state.stall_horn = true
	board.update(state, "")
	check(board.is_sounding("horn"), "stall horn")
	state.stall_horn = false
	board.update(state, "")
	check(not board.is_sounding("horn"), "horn stops")
	state.airspeed_kt = 90.0
	board.update(state, "")
	check(board.is_sounding("wind"), "wind")
	state.master = true
	board.update(state, "")
	check(board.is_sounding("click"), "switch click")
	state.ignition = "START"
	board.update(state, "")
	check(board.is_sounding("starter"), "starter while cranking")
	check(not board.is_sounding("chirp"), "no touchdown yet")
	state.touchdown_count = 1
	board.update(state, "")
	check(board.is_sounding("chirp"), "tires chirp")
	board.update(state, "Fuel shutoff, push it in.")
	check(board.is_sounding("chime"), "the instructor chimes")
	board.silence()
	for sound: String in ["engine", "wind", "starter", "chime"]:
		check(not board.is_sounding(sound), sound + " stops")
	board.queue_free()
	await _tree().process_frame
	done()
