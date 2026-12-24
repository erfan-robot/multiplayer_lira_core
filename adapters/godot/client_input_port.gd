extends RefCounted
## Payload ownership and native serialization only. Retention and batch
## selection are delegated to Lira. Payloads must be immutable after append.
const Modules = preload("res://generated/godot/mimico/modules.gd")
const Core = Modules.ClientInputHistory
var core = Core.new()
var _payloads: Dictionary = {}

func append(sequence: int, payload: Variant) -> bool:
	if core.append_sequence(sequence) != 1:
		return false
	_payloads[sequence] = payload
	_prune()
	return true

func acknowledge(ack: int) -> void:
	if ack < 0 or ack > 2147483647:
		push_error("Invalid ACK")
		return
	core.acknowledge(ack)
	_prune()

func needs_resync(ack: int) -> bool:
	return core.needs_resync(ack) == 1

func resume(sequence: int) -> void:
	if sequence < 0 or sequence > 2147483647:
		push_error("Invalid checkpoint")
		return
	core.resume_from_checkpoint(sequence)
	_payloads.clear()

func pending() -> Array:
	var result: Array = []
	for sequence in core.pending:
		result.append({"sequence": sequence, "payload": _payloads[sequence]})
	return result

func batch() -> Array:
	var result: Array = []
	for index in core.batch_indices():
		var sequence: int = core.pending[index]
		result.append({"sequence": sequence, "payload": _payloads[sequence]})
	return result

func _prune() -> void:
	for sequence in _payloads.keys():
		if not core.pending.has(sequence):
			_payloads.erase(sequence)
