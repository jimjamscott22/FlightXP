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
				if (finding.step as Procedure.Step).critical and referee.open_catch(finding.key):
					_open.append(finding)
					notice = ""
			"fixed":
				notice = ""
				_open = _open.filter(func(f: Dictionary) -> bool: return f.key != finding.key)
			"look_wrong":
				var need := referee.unmet_need(finding.key)
				var first := need.text if need != null else (finding.step as Procedure.Step).text
				_say_aside("Not there yet. %s." % first, referee, NOTICE_SECONDS)
	if referee.time > _notice_until:
		notice = ""
	_open = _open.filter(func(f: Dictionary) -> bool:
		var step: Procedure.Step = f.step
		return (help == Help.COACH and not step.takes_time) or referee.time <= f.time + CAPTION_SECONDS)
	_choose_words(referee)


## Mentions something that just happened.
func announce(text: String, referee: Referee) -> void:
	if help != Help.QUIET:
		_say_aside(text, referee, CAPTION_SECONDS)


func continue_anyway(referee: Referee) -> void:
	if _open.is_empty():
		return
	var current := _current_catch(referee)
	referee.close_catch(current.key)
	_open.erase(current)
	notice = ""
	_choose_words(referee)


func _say_aside(text: String, referee: Referee, seconds: float) -> void:
	notice = text
	_notice_until = referee.time + seconds


## The miss to talk about: the first one that can be fixed right now.
func _current_catch(referee: Referee) -> Dictionary:
	for finding in _open:
		if _is_fixable(finding, referee):
			return finding
	return _open[0]


func _is_fixable(finding: Dictionary, referee: Referee) -> bool:
	return not (finding.step as Procedure.Step).takes_time or referee.is_ready(finding.key)


func _choose_words(referee: Referee) -> void:
	caption = ""
	reason = ""
	highlight = ""
	needs_look = false
	wants_pause = false
	if not _open.is_empty():
		var current := _current_catch(referee)
		var step: Procedure.Step = current.step
		caption = step.catch_line
		if help == Help.COACH:
			wants_pause = _is_fixable(current, referee)
			reason = step.why
			_point_at(step, current.key, referee)
		return
	var phase := referee.current_phase()
	if help != Help.COACH or phase == null:
		return
	var next := referee.expected_step()
	var state := referee.last_state
	var wants_engine := phase.needs_engine or (next != null and next.needs_engine)
	if wants_engine and (not state.engine_running or state.lean_after_catch_s >= 0.0):
		var advice := RestartGuide.advise(state)
		caption = advice.text
		reason = advice.why
		highlight = advice.control
	elif next != null:
		caption = next.text
		reason = next.why
		var need := _point_at(next, Referee.key_of(phase, next), referee)
		if need != null:
			caption = need.text
	else:
		caption = phase.next_text
		highlight = phase.next_control


## Highlights the step, or whatever has to be put right first.
func _point_at(step: Procedure.Step, key: String, referee: Referee) -> Procedure.Need:
	var need := referee.unmet_need(key) if step.kind == "look" else null
	highlight = need.control if need != null else step.control
	needs_look = step.kind == "look" and need == null
	return need
