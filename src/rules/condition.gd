class_name Condition
extends RefCounted
## A yes/no question about the airplane, written in JSON.

const OPERATORS: Array[String] = ["==", "!=", "<", "<=", ">", ">="]

var _key := ""
var _op := ""
var _value: Variant
var _low := 0.0
var _high := 0.0
var _group := ""
var _parts: Array[Condition] = []
var _for_seconds := 0.0
var _held := 0.0


static func parse(data: Dictionary, errors: Array[String], where: String) -> Condition:
	var condition := Condition.new()
	condition._for_seconds = float(data.get("for_seconds", 0.0))
	for group: String in ["all", "any"]:
		if data.has(group):
			condition._group = group
			if not data[group] is Array or (data[group] as Array).is_empty():
				errors.append("%s: '%s' needs a list" % [where, group])
				return null
			for part: Variant in data[group]:
				if not part is Dictionary:
					errors.append("%s: '%s' has something that isn't a condition" % [where, group])
					return null
				condition._parts.append(parse(part, errors, where))
			return condition
	condition._key = str(data.get("key", ""))
	if not AirplaneState.has_key(condition._key):
		errors.append("%s: unknown key '%s'" % [where, condition._key])
		return null
	var sample: Variant = AirplaneState.new().get_value(condition._key)
	if data.has("between"):
		var limits: Variant = data.between
		if not limits is Array or (limits as Array).size() != 2 or not _is_number(sample):
			errors.append("%s: '%s' has a bad 'between'" % [where, condition._key])
			return null
		condition._op = "between"
		condition._low = float(limits[0])
		condition._high = float(limits[1])
		return condition
	condition._op = str(data.get("op", ""))
	condition._value = data.get("value")
	if condition._op not in OPERATORS:
		errors.append("%s: '%s' has unknown op '%s'" % [where, condition._key, condition._op])
		return null
	var numbers := _is_number(sample) and _is_number(condition._value)
	if not numbers and (typeof(sample) != typeof(condition._value) or condition._op not in ["==", "!="]):
		errors.append("%s: '%s' can't be compared with '%s'" % [where, condition._key, condition._value])
		return null
	if sample is String and condition._value not in AirplaneState.POSITIONS[condition._key]:
		errors.append("%s: '%s' has no position '%s'" % [where, condition._key, condition._value])
		return null
	return condition


## Call once per tick. dt feeds for_seconds.
func update(state: AirplaneState, dt: float) -> bool:
	var now := _test(state, dt)
	if _for_seconds <= 0.0:
		return now
	_held = _held + dt if now else 0.0
	return _held >= _for_seconds - 0.0001


func reset() -> void:
	_held = 0.0
	for part in _parts:
		part.reset()


func _test(state: AirplaneState, dt: float) -> bool:
	if _group != "":
		# Update every part, so timers inside a group keep running.
		var hits := 0
		for part in _parts:
			if part.update(state, dt):
				hits += 1
		return hits == _parts.size() if _group == "all" else hits > 0
	var actual: Variant = state.get_value(_key)
	match _op:
		"between": return actual >= _low and actual <= _high
		"==": return actual == _value
		"!=": return actual != _value
		"<": return actual < _value
		"<=": return actual <= _value
		">": return actual > _value
		">=": return actual >= _value
	return false


static func _is_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]
