extends SceneTree
## Runs every test_* method in tests/test_*.gd. Exit code 1 if anything fails.

const FOLDER := "res://tests/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var filter: String = args[0] if args.size() > 0 else ""
	var passed := 0
	var failed := 0
	for file: String in DirAccess.get_files_at(FOLDER):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		if filter != "" and not file.contains(filter):
			continue
		var script := load(FOLDER + file) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s does not load" % file)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			var case: TestCase = script.new()
			await case.call(test_name)
			if not case.finished:
				case.failures.append("stopped before done(); see the error above")
			if case.checks == 0:
				case.failures.append("checked nothing")
			if case.failures.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAIL  %s  %s" % [file, test_name])
				for failure: String in case.failures:
					print("        ", failure)
	if passed + failed == 0:
		print("FAIL  no tests matched '%s'" % filter)
		failed = 1
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
