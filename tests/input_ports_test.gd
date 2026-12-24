extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)

func _neutral() -> int:
	return 0

func _run() -> void:
	var client_type = load("res://adapters/godot/client_input_port.gd")
	var server_type = load("res://adapters/godot/server_input_port.gd")
	if client_type == null or server_type == null or not client_type.can_instantiate() or not server_type.can_instantiate():
		quit(1)
		return
	var history = client_type.new()
	for i in range(1, 242):
		_check(history.append(i, "p" + str(i)), "append failed")
	_check(history.needs_resync(0) and not history.needs_resync(1), "resync")
	var batch: Array[int] = []
	for c in history.batch():
		batch.append(c.sequence)
	_check(batch == [2,120,234,235,236,237,238,239,240,241], "batch")
	history.acknowledge(240)
	_check(history.pending()[0].payload == "p241", "payload")
	var queue = server_type.new(Callable(self, "_neutral"))
	queue.resume(7,70)
	queue.submit([{"sequence":8,"payload":80},null,{"sequence":8,"payload":999}])
	_check(queue.consume() == {"mode":0,"sequence":7,"sourceSequence":7,"payload":70}, "warmup 1")
	_check(queue.consume() == {"mode":0,"sequence":7,"sourceSequence":7,"payload":70}, "warmup 2")
	_check(queue.consume() == {"mode":1,"sequence":8,"sourceSequence":8,"payload":80}, "exact")
	_check(queue.consume() == {"mode":2,"sequence":9,"sourceSequence":8,"payload":80}, "hold")
	for i in range(5):
		queue.consume()
	_check(queue.consume() == {"mode":3,"sequence":14,"sourceSequence":8,"payload":0}, "neutral")
	_check(queue.core.duplicates == 1 and queue.core.rejected == 1, "counters")
	print("MIMICO_INPUT_PORT_COMPLETE failures=", failures)
	quit(1 if failures else 0)
