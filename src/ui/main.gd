class_name Main
extends Control
## Loads everything, then moves between screens.

const MISSIONS := "res://data/missions/"
const PROCEDURES := "res://data/procedures/"

var save_path := "user://save.json"
var progress := Progress.new()
var screen: Control

var _missions: Array[Dictionary] = []


func _ready() -> void:
	progress.load_from(save_path)
	var loader := DataLoader.new()
	for file: String in ResourceLoader.list_directory(PROCEDURES):
		loader.load_procedure(PROCEDURES + file)
	for file: String in ResourceLoader.list_directory(MISSIONS):
		var mission := loader.load_mission(MISSIONS + file)
		if not mission.is_empty():
			_missions.append(mission)
	if not loader.errors.is_empty():
		_show_errors(loader.errors)
		return
	show_title()


func show_title() -> void:
	var title := TitleScreen.new()
	title.started.connect(func() -> void: show_logbook(progress.notice))
	_swap(title)


func show_logbook(notice := "") -> void:
	var logbook := Logbook.new()
	logbook.chosen.connect(show_briefing)
	logbook.free_chosen.connect(fly_free)
	_swap(logbook)
	logbook.setup(_missions, progress, notice)


func show_briefing(mission: Dictionary) -> void:
	var briefing := Briefing.new()
	briefing.started.connect(fly.bind(mission))
	briefing.left.connect(show_logbook)
	_swap(briefing)
	briefing.setup(mission)


func fly(mission: Dictionary) -> void:
	var flight := _new_flight()
	flight.finished.connect(_on_finished.bind(mission))
	flight.begin(mission, Instructor.Help.COACH)


func fly_free() -> void:
	_new_flight().begin_free()


func _new_flight() -> Flight:
	var flight: Flight = (load("res://src/ui/flight.tscn") as PackedScene).instantiate()
	flight.settings = progress.settings
	flight.settings_changed.connect(func() -> void: progress.save_to(save_path))
	flight.left.connect(show_logbook)
	_swap(flight)
	return flight


func _on_finished(outcome: Dictionary, mission: Dictionary) -> void:
	var is_best := progress.record(mission.id, outcome.grade, outcome.stars)
	var saved := progress.save_to(save_path)
	var debrief := Debrief.new()
	debrief.retried.connect(fly.bind(mission))
	debrief.left.connect(show_logbook.bind("" if saved
			else "Your progress couldn't be saved. Check that your disk isn't full."))
	_swap(debrief)
	debrief.setup(mission, outcome, is_best)


func _swap(next: Control) -> void:
	if screen != null:
		screen.queue_free()
	screen = next
	add_child(next)


func _show_errors(errors: Array[String]) -> void:
	for error in errors:
		push_error(error)
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var column := Screen.frame(screen, 900)
	column.add_child(Look.label("FlightXP can't start", 34, Look.RED))
	column.add_child(Screen.paragraph("These game files have mistakes in them:", 18))
	for error in errors.slice(0, 12):
		column.add_child(Screen.paragraph(error, 16, Look.MUTED))
