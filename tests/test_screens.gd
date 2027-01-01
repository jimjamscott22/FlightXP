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


func test_the_whole_loop() -> void:
	await _open()
	check(_words().contains("not flight training"), "the notice is on the first screen")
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
	check(_words().contains("100"), "and survives closing the game")
	_main.queue_free()
	await _frames()
	done()


func test_leaving_early() -> void:
	await _open()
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
	await _press("Wake Her Up")
	await _press("Start")
	(_main.screen as Flight).set_paused(true)
	await _press("End and grade")
	check(_main.screen is Debrief, "graded")
	_main.queue_free()
	await _frames()
	done()
