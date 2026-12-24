extends SceneTree

func _initialize() -> void:
	# Leave initialization before running tests and requesting engine shutdown.
	call_deferred("_run")

func _equal(actual: Variant, expected: Variant) -> bool:
	if (actual is int or actual is float) and (expected is int or expected is float):
		return absf(float(actual) - float(expected)) <= 0.000000001
	if actual is Array and expected is Array:
		if actual.size() != expected.size():
			return false
		for i in range(actual.size()):
			if not _equal(actual[i], expected[i]):
				return false
		return true
	return actual == expected

func _run() -> void:
	var config = JSON.parse_string(FileAccess.get_file_as_string("res://portable.config.json"))
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
	var cases = JSON.parse_string(FileAccess.get_file_as_string("res://tests/cases.json"))
	if not config is Dictionary or not cases is Dictionary or not manifest is Dictionary:
		printerr("Invalid test configuration")
		quit(1)
		return
	var modules_by_name: Dictionary = {}
	for entry in manifest.modules:
		modules_by_name[entry.name] = entry
	var failures: int = 0
	var count: int = 0
	for module in config.modules:
		var entry = modules_by_name.get(module.name, {})
		if entry.get("status", {}).get("gdscript") != "generated":
			printerr("Missing generated module: ", module.name)
			failures += 1
			continue
		var path: String = "res://" + entry.paths.gdscript
		if not ResourceLoader.exists(path):
			printerr("Missing: ", path)
			failures += 1
			continue
		var script = load(path)
		if script == null or not script.can_instantiate():
			failures += 1
			continue
		var instance = script.new()
		for c in cases[module.name]:
			count += 1
			if not instance.has_method(c.method):
				printerr("Missing method: ", module.name, ".", c.method)
				failures += 1
				continue
			var args: Array = []
			for a in c.args:
				if a is Array:
					var integers: Array[int] = []
					for item in a:
						integers.append(int(item))
					args.append(integers)
				elif module.numberMode == "float":
					args.append(float(a))
				else:
					args.append(int(a))
			var actual = instance.callv(c.method, args)
			if not _equal(actual, c.expected):
				printerr(module.name, ".", c.method, ": ", actual, " != ", c.expected)
				failures += 1
			for key in c.get("properties", {}):
				if not _equal(instance.get(key), c.properties[key]):
					printerr(module.name, ".", c.method, " incorrect property ", key)
					failures += 1
		instance = null
	print("MIMICO_TEST_COMPLETE cases=", count, " failures=", failures)
	print("Failures: ", failures)
	quit(1 if failures else 0)
