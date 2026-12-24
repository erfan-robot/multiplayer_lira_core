class_name MimicoInputHistory
extends MimicoRuntimeResource
## Canonical commands retained until authority ACK. Cache each packed frame once.
@export var last_ack: int = 0
@export var pending: Array[Array] = []
@export var dropped_history: int = 0
var _encoded: Array[PackedByteArray] = []

func append_frame(frame: Array) -> void:
	var bytes: PackedByteArray = MimicoInputCodec.encode_frame(frame)
	if bytes.is_empty():
		return
	var canonical: Array = MimicoInputFrames.validate(MimicoInputCodec.decode_frame(bytes))
	if canonical.is_empty():
		return
	if pending.size() >= MimicoInputFrames.MAX_PENDING:
		pending.pop_front()
		_encoded.pop_front()
		dropped_history += 1
	canonical.make_read_only()
	pending.append(canonical)
	_encoded.append(bytes)
	mark_dirty()

func acknowledge(sequence: int) -> void:
	if sequence <= last_ack:
		return
	last_ack = sequence
	while not pending.is_empty() and int(pending[0][0]) <= sequence:
		pending.pop_front()
		_encoded.pop_front()
	mark_dirty()

func _batch_indices() -> Array[int]:
	var indices: Array[int] = []
	if pending.is_empty():
		return indices
	indices.append(0)
	if pending.size() > MimicoInputFrames.MAX_FUTURE:
		for i: int in range(1, pending.size()):
			if int(pending[i][0]) == last_ack + MimicoInputFrames.MAX_FUTURE:
				indices.append(i)
				break
	var start: int = maxi(1, pending.size() - (MimicoInputFrames.MAX_BATCH - indices.size()))
	for i: int in range(start, pending.size()):
		if not indices.has(i):
			indices.append(i)
	return indices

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
	last_ack = 0
	pending.clear()
	_encoded.clear()
	dropped_history = 0
	mark_dirty()
