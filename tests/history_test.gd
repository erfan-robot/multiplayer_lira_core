extends SceneTree
const Modules = preload("res://generated/godot/regression/modules.gd")
const History = Modules.InputHistoryManager
var failures: int = 0
func check(actual: Variant, expected: Variant) -> void:
	if actual != expected:
		failures += 1
		printerr("Expected ", expected, " got ", actual)
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var h = History.new()
	check(h.batch_indices(), [])
	for i in range(1, 6):
		h.append_frame(i)
	h.acknowledge(3)
	h.acknowledge(2)
	check(h.pending, [4, 5])
	check(h.last_ack, 3)
	h.reset_values()
	for i in range(1, 242):
		h.append_frame(i)
	check(h.pending.size(), 240)
	check(h.dropped_history, 1)
	var selected: Array[int] = []
	for i in h.batch_indices():
		selected.append(h.pending[i])
	check(selected, [2, 120, 234, 235, 236, 237, 238, 239, 240, 241])
	print("Failures: ", failures)
	quit(1 if failures else 0)
