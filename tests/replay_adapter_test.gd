extends SceneTree

class TestPort extends RefCounted:
	var calls: Array[String] = []
	var fail_step: bool = false
	var fail_restore: bool = false

	func restore(snapshot: String) -> bool:
		if fail_restore:
			return false
		calls.append("restore:" + snapshot)
		return true

	func simulate_tick(input: String, _dt_seconds: float, replaying: bool) -> bool:
		if fail_step:
			return false
		calls.append(("replay:" if replaying else "step:") + input)
		return true

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)

func _run() -> void:
	if not ResourceLoader.exists("res://generated/godot/mimico/modules.gd"):
		printerr("Generate replay_coordinator.gd first")
		quit(1)
		return
	var session_type = load("res://adapters/godot/replay_session.gd")
	if session_type == null or not session_type.can_instantiate():
		quit(1)
		return
	var port = TestPort.new()
	var session = session_type.new(port)
	var pending: Array = []
	for i in range(1, 6):
		pending.append({"sequence": i, "payload": str(i)})
	var dt: float = 1.0 / 60.0
	_check(session.advance(pending, dt) == 0, "prediction before snapshot")
	_check(session.accept(10, 2, "A"), "snapshot A")
	_check(session.advance(pending, dt) == 3, "initial prediction")
	_check(not session.accept(9, 3, "old"), "stale snapshot")
	port.fail_restore = true
	_check(not session.accept(11, 3, "broken"), "failed restore")
	_check(session.core.last_authority_tick == 10 and session.core.last_predicted == 5, "failed restore changed core")
	port.fail_restore = false
	_check(session.accept(11, 3, "B"), "snapshot B")
	port.fail_step = true
	_check(session.advance(pending, dt) == 0 and session.core.last_predicted == 3, "failed step changed frontier")
	port.fail_step = false
	pending.append({"sequence": 6, "payload": "6"})
	_check(session.advance(pending, dt) == 3, "replay and new step")
	_check(session.advance(pending, dt) == 0, "duplicate step")
	_check(",".join(port.calls) == "restore:A,step:3,step:4,step:5,restore:B,replay:4,replay:5,step:6", "call order")
	print("MIMICO_ADAPTER_COMPLETE failures=", failures)
	quit(1 if failures else 0)
