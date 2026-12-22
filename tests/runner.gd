extends SceneTree
## Headless test runner. Exits 1 if any check fails or a test errors out, else 0.
## Run: godot --headless --path . --script res://tests/runner.gd
## Optional filter: ... --script res://tests/runner.gd -- unit (a folder) or -- test_weapons (a file)

const ROOTS := ["res://tests/unit", "res://tests/integration"]

var _failed := 0
var _passed := 0
var _baseline: Array[Node] = []   # autoloads etc. present before any test

func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var files: Array[String] = []
	for dir_path: String in ROOTS:
		if filter == "" or dir_path.ends_with(filter):
			_collect(dir_path, files)
	if files.is_empty() and filter != "":   # a file name (or part of one)
		var all: Array[String] = []
		for dir_path: String in ROOTS:
			_collect(dir_path, all)
		files.assign(all.filter(func(f: String) -> bool: return f.get_file().contains(filter)))
	files.sort()
	_baseline.assign(root.get_children())
	await process_frame   # the root enters the tree with the first frame; a file run on its own needs it
	for path in files:
		await _run_file(path)
	print("\nResults: %d passed, %d failed (%d files)" % [_passed, _failed, files.size()])
	quit(1 if _failed > 0 or files.is_empty() else 0)

func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path.path_join(f))

func _run_file(path: String) -> void:
	var script: GDScript = load(path)
	if script == null or not script.can_instantiate():
		_failed += 1
		push_error("FAIL %s: script does not load" % path)
		return
	for m in script.get_script_method_list():
		var method: String = m["name"]
		if not method.begins_with("test_"):
			continue
		var t: TestCase = script.new()
		t.tree = self
		var finished: Variant = await t.call(method)
		var name := "%s::%s" % [path.get_file(), method]
		# A runtime error aborts the method and returns null; tests return true when done.
		if finished != true:
			t.failures.append("did not finish (runtime error, or missing `return true`)")
		if t.failures.is_empty():
			_passed += 1
			print("PASS ", name, " (", t.checks, " checks)")
		else:
			_failed += 1
			for f in t.failures:
				push_error("FAIL %s: %s" % [name, f])
			print("FAIL ", name)
		_cleanup()

func _cleanup() -> void:
	for child in root.get_children():
		if child not in _baseline:
			child.queue_free()
