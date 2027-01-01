class_name WorldData
extends RefCounted
## The airport and what's around it, from data/world.json. East is along the
## runway and north is to its left, in meters from the runway 09 threshold.

const PATH := "res://data/world.json"

static var _world: Dictionary = {}


static func load_world() -> Dictionary:
	if _world.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		assert(parsed is Dictionary, "world.json is missing or broken")
		_world = parsed
	return _world
