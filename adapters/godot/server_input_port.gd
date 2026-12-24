extends RefCounted
## Native wrapper around the Lira jitter buffer. Call consume once per server
## tick. Each payload has already been validated and must be immutable.
const Modules = preload("res://generated/godot/mimico/modules.gd")
const Core = Modules.ServerInputQueue
var core = Core.new()
var _payloads: Dictionary = {}
var _neutral: Callable
var _last: Variant

func _init(neutral: Callable) -> void:
	_neutral = neutral
	_last = _neutral.call()

## Batch entries are {"sequence": int, "payload": Variant}, or null for a
## failed native validation. The core returns accepted batch indices.
func submit(batch: Array) -> int:
	var ids: Array[int] = []
	for command in batch:
		if command is Dictionary and command.has("sequence") and command.has("payload") and command.sequence is int:
			ids.append(command.sequence)
		else:
			ids.append(-1)
	var accepted: Array[int] = core.submit_batch(ids)
	for index in accepted:
		var command: Dictionary = batch[index]
		_payloads[command.sequence] = command.payload
	return accepted.size()

func resume(sequence: int, payload: Variant) -> void:
	if sequence < 0 or sequence > 2147483647:
		push_error("Invalid checkpoint")
		return
	core.resume_from_checkpoint(sequence)
	_last = payload
	_payloads.clear()

## Mode 0 warmup, 1 exact, 2 held, 3 neutral. The envelope sequence is
## authoritative; don't use an old sequence stored in the input payload.
func consume() -> Dictionary:
	var decision: Array[int] = core.consume()
	var mode: int = decision[0]
	var sequence: int = decision[1]
	var source_sequence: int = decision[2]
	if mode == 1:
		_last = _payloads[source_sequence]
	for old in _payloads.keys():
		if not core.pending.has(old):
			_payloads.erase(old)
	return {"mode": mode, "sequence": sequence, "sourceSequence": source_sequence, "payload": _neutral.call() if mode == 3 else _last}
