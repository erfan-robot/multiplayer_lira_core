extends RefCounted
## Native bridge: the supplied port must expose restore(snapshot) -> bool and
## simulate_tick(input, dt_seconds, replaying) -> bool. False means no mutation.
## Feed only validated snapshots and strictly ascending, immutable commands
## from a physics tick. Never perform a replay directly inside an RPC callback.
const Modules = preload("res://generated/godot/mimico/modules.gd")
const Coordinator = Modules.ReplayCoordinator
var core = Coordinator.new()
var _physics: Object

func _init(physics: Object) -> void:
	_physics = physics

func accept(tick: int, ack: int, snapshot: Variant) -> bool:
	if core.can_accept_snapshot(tick, ack) != 1:
		return false
	if not _physics.call("restore", snapshot):
		return false
	return core.commit_snapshot(tick, ack) == 1

## Commands contain {"sequence": int, "payload": Variant}.
## The engine performs actual physics and owns its snapshot data.
func advance(pending: Array, dt_seconds: float) -> int:
	if not is_finite(dt_seconds) or dt_seconds <= 0.0:
		push_error("Invalid fixed timestep")
		return 0
	var sequences: Array[int] = []
	var payloads: Dictionary = {}
	var previous: int = -1
	for command in pending:
		if not command.sequence is int or command.sequence <= previous:
			push_error("Expected strictly ascending unique input sequence")
			return 0
		previous = command.sequence
		sequences.append(command.sequence)
		payloads[command.sequence] = command.payload
	var count: int = 0
	for sequence in core.plan_steps(sequences):
		if not _physics.call("simulate_tick", payloads[sequence], dt_seconds, core.is_replay(sequence) == 1):
			break
		if core.complete_step(sequence) != 1:
			push_error("Replay frontier changed during native simulation")
			return count
		count += 1
	return count
