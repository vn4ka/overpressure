extends Node
## Headless unit-test runner. Discovers res://tests/test_*.gd and runs every method
## whose name starts with "test_" on a fresh instance of the script (extend RefCounted).
##
## A test passes when it returns true, null, or [true, ""]. It fails when it returns
## false or [false, "message"]. Tests may be coroutines (`await`).
##
## Run:  godot --headless --path . res://tests/test_runner.tscn
##       (or tools/kit/check.sh)

const TEST_DIR := "res://tests"

var _passed := 0
var _failed := 0
var _failures: Array[String] = []


func _ready() -> void:
	# Let every autoload finish _ready() before tests run.
	await get_tree().process_frame
	await get_tree().process_frame
	await _run_all()
	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	for f in _failures:
		print("  FAILED: ", f)
	get_tree().quit(0 if _failed == 0 else 1)


func _run_all() -> void:
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		_failed += 1
		_failures.append("cannot open " + TEST_DIR)
		return
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		await _run_file(TEST_DIR.path_join(f))


func _run_file(path: String) -> void:
	var script: GDScript = load(path)
	if script == null or not script.can_instantiate():
		_failed += 1
		_failures.append(path + " (failed to load - see parse errors above)")
		print("  FAIL  ", path.get_file(), " (failed to load)")
		return
	var obj: Object = script.new()
	if obj == null:
		_failed += 1
		_failures.append(path + " (failed to instantiate)")
		return
	var names: Array[String] = []
	for m: Dictionary in obj.get_method_list():
		var n: String = str(m.get("name", ""))
		if n.begins_with("test_") and not names.has(n):
			names.append(n)
	names.sort()
	for n in names:
		await _run_one(obj, "%s::%s" % [path.get_file(), n], n)
	if obj is Node:
		(obj as Node).queue_free()


func _run_one(obj: Object, label: String, method: String) -> void:
	var result: Variant = await obj.call(method)
	if result is Array and result.size() == 2 and result[0] is bool:
		if result[0]:
			_passed += 1
			print("  ok    ", label)
		else:
			_failed += 1
			_failures.append("%s: %s" % [label, str(result[1])])
			print("  FAIL  ", label, ": ", str(result[1]))
	elif result is bool and not result:
		_failed += 1
		_failures.append(label)
		print("  FAIL  ", label)
	else:
		_passed += 1
		print("  ok    ", label)
