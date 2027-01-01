extends TestCase
## Walks through the whole loop the way a player does, by pressing buttons.

const SAVE := "user://test_screens.json"

var _main: Main


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count := 3) -> void:
	for i in count:
		await _tree().process_frame


func _open() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await _reopen()


func _reopen() -> void:
	if _main != null:
		_main.queue_free()
		await _frames()
	_main = (load("res://src/ui/main.tscn") as PackedScene).instantiate()
	_main.save_path = SAVE
	_tree().root.size = Vector2i(1280, 720)
	_tree().root.add_child(_main)
	await _frames()


func _button(text: String) -> Button:
	for node: Node in _main.find_children("*", "Button", true, false):
		if (node as Button).text == text and (node as Button).is_visible_in_tree():
			return node
	return null


func _press(text: String) -> void:
	var button := _button(text)
	check(button != null and not button.disabled, "there is a '%s' button" % text)
	if button != null:
		button.pressed.emit()
	await _frames()


func _check_layout() -> void:
	check(_main.screen.size.is_equal_approx(_main.size), "the screen fills the window: %s" % _main.screen.size)
	var left := 9999.0
	for node: Node in _main.screen.find_children("*", "Button", true, false):
		var rect := (node as Button).get_global_rect()
		check(Rect2(Vector2.ZERO, _main.size).encloses(rect), "%s is on screen: %s" % [(node as Button).text, rect])
		left = minf(left, rect.position.x)
	check(left > 60, "content isn't jammed against the edge")


func _words() -> String:
	var all := ""
	for node: Node in _main.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree():
			all += (node as Label).text + "\n"
	return all


func test_the_title_screen() -> void:
	await _open()
	check(_main.screen is TitleScreen, "opens on the title")
	if _main.screen is TitleScreen:
		var title := _main.screen as TitleScreen
		check(_words().contains("FlightXP"), "named")
		check(_words().contains("not flight training"), "the notice is on the first screen")
		check(_words().contains("Esc"), "says how to pause")
		check(title.find_children("*", "Button", true, false).size() == 1, "one button")
		_check_layout()
		_check_airplane_beside(title)
		await _press("Play")
		check(_main.screen is Logbook, "Play goes to the logbook")
	_main.queue_free()
	await _frames()
	done()


## The airplane is the hero: all of it on screen, and none of it behind the words.
func _check_airplane_beside(title: TitleScreen) -> void:
	var card := title.card.get_global_rect()
	var seen := Rect2()
	var first := true
	for node: Node in title.airplane.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var bounds := part.mesh.get_aabb()
		for i in 8:
			var corner := part.global_transform * bounds.get_endpoint(i)
			check(not title.world.camera.is_position_behind(corner), "in front of the camera")
			var at := title.world.camera.unproject_position(corner)
			seen = Rect2(at, Vector2.ZERO) if first else seen.expand(at)
			first = false
	check(Rect2(Vector2.ZERO, _main.size).encloses(seen), "all of the airplane is on screen: %s" % seen)
	check(not seen.intersects(card), "and beside the words: %s and %s" % [seen, card])
	check(seen.size.x > _main.size.x * 0.35, "and large: %s" % seen.size)


## Only some controls have keys, and no key list is shown during a mission.
func test_the_briefing_says_which_controls_have_keys() -> void:
	await _open()
	await _press("Play")
	await _press("Wake Her Up")
	var words := _words()
	check(words.contains("Switches, the ignition key, the fuel selector, and Line Up need the mouse."),
			"says what is mouse only")
	for keys: String in ["Page Up / Down", "Home / End", "F / V", "T / G"]:
		check(words.contains(keys), "names " + keys)
	check(words.contains("The blue glow shows what's next."), "names the glow's colour")
	_check_layout()
	_main.queue_free()
	await _frames()
	done()


func test_the_whole_loop() -> void:
	await _open()
	await _press("Play")
	check(_words().contains("not flight training"), "the notice is in the logbook too")
	_check_layout()
	await _press("Wake Her Up")
	check(_words().contains("cold, dark, and parked"), "briefing")
	_check_layout()
	await _press("Start")
	check(_main.screen is Flight, "flying")
	ScriptedPilot.new().fly((_main.screen as Flight).runner)
	await _frames()
	check(_main.screen is Debrief, "debrief appears by itself")
	check(_words().contains("100"), "shows the grade")
	_check_layout()
	await _press("Retry")
	check(_main.screen is Flight, "retry is one click")
	check((_main.screen as Flight).runner.sim.time < 1.0, "and starts fresh")
	(_main.screen as Flight).runner.end_now()
	await _frames()
	check(_main.screen is Debrief, "second debrief")
	check(_words().contains("Points lost"), "explains the losses")
	await _press("Logbook")
	check(_words().contains("100"), "the best grade stands")
	await _reopen()
	await _press("Play")
	check(_words().contains("100"), "and survives closing the game")
	_main.queue_free()
	await _frames()
	done()


func test_leaving_early() -> void:
	await _open()
	await _press("Play")
	await _press("Wake Her Up")
	await _press("Start")
	(_main.screen as Flight).set_paused(true)
	await _press("Leave")
	check(_main.screen is Logbook, "back at the logbook")
	check(_main.progress.best("wake_her_up").grade == 0, "nothing recorded")
	_main.queue_free()
	await _frames()
	done()


func test_end_and_grade_once() -> void:
	await _open()
	await _press("Play")
	await _press("Wake Her Up")
	await _press("Start")
	(_main.screen as Flight).set_paused(true)
	await _press("End and grade")
	check(_main.screen is Debrief, "graded")
	_main.queue_free()
	await _frames()
	done()
