extends TestCase

const PATH := "user://test_progress.json"
const M1 := "wake_her_up"


func _clean() -> void:
	for path: String in [PATH, PATH + ".bak", PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write(text: String) -> void:
	_clean()
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _load() -> Progress:
	var progress := Progress.new()
	progress.load_from(PATH)
	return progress


func test_round_trip() -> void:
	_clean()
	var progress := Progress.new()
	progress.record(M1, 82, 2)
	progress.settings["invert_pitch"] = true
	check(progress.save_to(PATH), "saved")
	check(progress.save_to(PATH), "and can be saved again over itself")
	var again := _load()
	check(again.best(M1).grade == 82 and again.best(M1).stars == 2, "best is back")
	check(again.settings.invert_pitch == true, "settings are back")
	check(again.notice == "", "nothing to report")
	_clean()
	done()


func test_worse_run_keeps_best() -> void:
	var progress := Progress.new()
	check(progress.record(M1, 90, 3), "a first run is a best")
	check(not progress.record(M1, 60, 1), "a worse one isn't")
	check(progress.best(M1).grade == 90 and progress.best(M1).stars == 3, "kept")
	progress.record(M1, 95, 2)
	check(progress.best(M1).grade == 95 and progress.best(M1).stars == 3, "each best stands alone")
	done()


func test_damaged_file() -> void:
	for text: String in ["not json at all {", "[]", '{"version":1,"missions":[]}',
			'{"version":1,"missions":{"wake_her_up":"lots"}}', '{"missions":{}}', ""]:
		_write(text)
		var progress := _load()
		check(progress.notice != "", "tells the player about: " + text)
		check(progress.best(M1).grade == 0, "starts fresh")
		check(FileAccess.get_file_as_string(PATH + ".bak") == text, "keeps a backup")
	_clean()
	done()


func test_newer_version() -> void:
	_write('{"version":99,"missions":{"wake_her_up":{"grade":100,"stars":3}}}')
	var progress := _load()
	check(progress.notice != "", "tells the player")
	check(progress.save_to(PATH), "saves")
	check(FileAccess.get_file_as_string(PATH + ".bak").contains("99"), "the newer file survives")
	_clean()
	done()


func test_missing_file() -> void:
	_clean()
	check(_load().notice == "", "a new player isn't a problem")
	done()


func test_unwritable_place() -> void:
	check(not Progress.new().save_to("res://no/such/folder/save.json"), "says it failed")
	done()


func test_unlocks() -> void:
	var progress := Progress.new()
	check(progress.is_unlocked(1), "mission 1 is always open")
	for number: int in [2, 3, 4, 5]:
		check(not progress.is_unlocked(number), "mission %d is locked" % number)
	progress.record(M1, 50, 0)
	check(not progress.is_unlocked(2), "needs a star")
	progress.record(M1, 60, 1)
	check(progress.is_unlocked(2), "one star opens mission 2")
	check(not progress.is_unlocked(3), "but not mission 3")
	done()
