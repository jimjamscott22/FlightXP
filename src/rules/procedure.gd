class_name Procedure
extends RefCounted
## One checklist phase, loaded from data/procedures.

class Step extends RefCounted:
	var id := ""
	var text := ""
	var kind := "do"  ## do, hold, or look
	var critical := false
	var when: Condition
	var control := ""
	var catch_line := ""
	var why := ""


var id := ""
var title := ""
var ordered := false
var ends_when: Condition
var ends_when_complete := false
var next_text := ""  ## what to do once every step is done
var next_control := ""
var starts_when: Condition
var skip_if: Condition
var steps: Array[Step] = []
var targets: Array[Dictionary] = []
