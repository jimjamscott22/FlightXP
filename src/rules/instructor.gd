class_name Instructor
extends RefCounted
## Decides what to say, when to point, and when to stop the clock.
## Judges nothing itself: it only repeats what the referee found.

enum Help { COACH, SPEAK, QUIET }

const CAPTION_SECONDS := Referee.CATCH_WINDOW
const NOTICE_SECONDS := 4.0

var help := Help.COACH
var caption := ""
var reason := ""
var highlight := ""  ## the control or gauge to point at, or empty
var notice := ""  ## a short aside, such as "not yet"
var wants_pause := false
var needs_look := false  ## the fix is to check something, not move it

var _open: Array[Dictionary] = []  ## critical misses still worth mentioning
var _notice_until := 0.0


func react(findings: Array[Dictionary], referee: Referee) -> void:
	if help == Help.QUIET:
		return
	for finding in findings:
		match finding.type:
			"missed":
				if (finding.step as Procedure.Step).critical:
					referee.open_catch(finding.key)
					_open.append(finding)
			"fixed":
				_open = _open.filter(func(f: Dictionary) -> bool: return f.key != finding.key)
			"look_wrong":
				notice = "Not there yet. " + (finding.step as Procedure.Step).text + "."
				_notice_until = referee.time + NOTICE_SECONDS
	if referee.time > _notice_until:
		notice = ""
	if help == Help.SPEAK:
		_open = _open.filter(func(f: Dictionary) -> bool:
			return referee.time <= f.time + CAPTION_SECONDS)
	_choose_words(referee)


func continue_anyway(referee: Referee) -> void:
	if _open.is_empty():
		return
	referee.close_catch(_open.pop_front().key)
	_choose_words(referee)


func _choose_words(referee: Referee) -> void:
	caption = ""
	reason = ""
	highlight = ""
	needs_look = false
	wants_pause = help == Help.COACH and not _open.is_empty()
	if not _open.is_empty():
		var step: Procedure.Step = _open[0].step
		caption = step.catch_line
		if wants_pause:
			reason = step.why
			highlight = step.control
			needs_look = step.kind == "look"
		return
	if help != Help.COACH or referee.current_phase() == null:
		return
	var next := referee.expected_step()
	if next != null:
		caption = next.text
		reason = next.why
		highlight = next.control
		needs_look = next.kind == "look"
	else:
		caption = referee.current_phase().next_text
		highlight = referee.current_phase().next_control
