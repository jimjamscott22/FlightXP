class_name Progress
extends RefCounted
## Best results and settings, kept in one small file.

const VERSION := 1
const MISSIONS: Array[String] = [
	"wake_her_up", "up_we_go", "back_to_earth", "once_around", "its_gotten_quiet",
]
const ENGINE_FAILURE_STARS := 8

var settings: Dictionary = {}
var notice := ""  ## something the player should know, or empty

var _best: Dictionary = {}


func load_from(path: String) -> void:
	_best = {}
	settings = {}
	notice = ""
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	var parsed := json.parse(FileAccess.get_file_as_string(path)) == OK
	if parsed and _is_sound(json.data):
		_best = json.data.missions
		settings = json.data.get("settings", {})
		return
	var backup := path + ".bak"
	var copied := DirAccess.copy_absolute(path, backup) == OK
	notice = "Your saved progress couldn't be read, so this is a fresh start."
	if copied:
		notice += " The old file is kept as %s." % backup.get_file()


## Writes a new file, then swaps it in, so a crash can't leave half a save.
func save_to(path: String) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var wrote := file.store_string(JSON.stringify(
			{"version": VERSION, "missions": _best, "settings": settings}, "\t"))
	file.close()
	return wrote and DirAccess.rename_absolute(path + ".tmp", path) == OK


## Keeps the best grade and the best stars. Returns true for a new best grade.
func record(mission_id: String, grade: int, stars: int) -> bool:
	var before := best(mission_id)
	var is_best: bool = not _best.has(mission_id) or grade > before.grade
	_best[mission_id] = {"grade": maxi(grade, before.grade), "stars": maxi(stars, before.stars)}
	return is_best


func has_flown(mission_id: String) -> bool:
	return _best.has(mission_id)


func best(mission_id: String) -> Dictionary:
	var found: Dictionary = _best.get(mission_id, {})
	return {"grade": int(found.get("grade", 0)), "stars": int(found.get("stars", 0))}


func is_unlocked(number: int) -> bool:
	if number <= 1:
		return true
	if number == 5:
		return total_stars() >= ENGINE_FAILURE_STARS
	return best(MISSIONS[number - 2]).stars >= 1


## From missions 1 to 4. The engine failure doesn't count toward ranks.
func total_stars() -> int:
	var total := 0
	for id in MISSIONS.slice(0, 4):
		total += best(id).stars
	return total


func _is_sound(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != float(VERSION):
		return false
	if not data.get("missions") is Dictionary or not data.get("settings", {}) is Dictionary:
		return false
	for entry: Variant in data.missions.values():
		if not entry is Dictionary or not entry.get("grade") is float or not entry.get("stars") is float:
			return false
	return true
