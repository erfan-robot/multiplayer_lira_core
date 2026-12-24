class_name MimicoInputHistory
extends MimicoRuntimeResource
## Native command/codec adapter. Lira owns sequence admission, retention and batching.
const Core = preload("res://mimico/portable/generated/modules.gd")

@export var last_ack: int = 0
@export var pending: Array[Array] = []
@export var dropped_history: int = 0
var _encoded: Array[PackedByteArray] = []
var _core = Core.ClientInputHistory.new()

func append_frame(frame: Array) -> void:
	var bytes: PackedByteArray = MimicoInputCodec.encode_frame(frame)
	if bytes.is_empty():
		return
	var canonical: Array = MimicoInputFrames.validate(MimicoInputCodec.decode_frame(bytes))
	if canonical.is_empty() or _core.append_sequence(int(canonical[0])) == 0:
		return
	canonical.make_read_only()
	pending.append(canonical)
	_encoded.append(bytes)
	_prune_payloads()
	mark_dirty()

func acknowledge(sequence: int) -> void:
	if sequence <= _core.last_ack:
		return
	_core.acknowledge(sequence)
	_prune_payloads()
	mark_dirty()

## Mirrors the core's retained suffix; never decide which IDs to evict here.
func _prune_payloads() -> void:
	while pending.size() > _core.pending.size():
		pending.pop_front()
		_encoded.pop_front()
	last_ack = _core.last_ack
	dropped_history = _core.dropped_history

func pending_sequences() -> Array[int]:
	return _core.pending.duplicate()

func needs_resync(ack: int) -> bool:
	return _core.needs_resync(ack) == 1

func _batch_indices() -> Array[int]:
	return _core.batch_indices()

func batch() -> Array:
	var result: Array = []
	for index: int in _batch_indices():
		result.append(pending[index])
	return result

func packed_batch() -> PackedByteArray:
	var result: PackedByteArray = PackedByteArray()
	for index: int in _batch_indices():
		result.append_array(_encoded[index])
	return result

func reset_values() -> void:
	_core.resume_from_checkpoint(0)
	pending.clear()
	_encoded.clear()
	_prune_payloads()
	mark_dirty()
