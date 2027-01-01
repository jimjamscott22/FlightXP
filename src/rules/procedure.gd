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
	var only_if: Condition  ## when false, the step makes no sense right now
	var no_skip_to := false  ## it can become true by accident, so it never moves the cursor
	var needs_engine := false
	var takes_time := false  ## can't be fixed while the clock is stopped
	var needs: Array[Need] = []  ## what a look step wants first


## Something to put right before a look step can succeed.
class Need extends RefCounted:
	var when: Condition
	var text := ""
	var control := ""


var id := ""
var title := ""
var ordered := false
var needs_engine := false
var ends_when: Condition
var ends_when_complete := false
var next_text := ""  ## what to do once every step is done
var next_control := ""
var starts_when: Condition
var skip_if: Condition
var steps: Array[Step] = []
var targets: Array[Dictionary] = []
