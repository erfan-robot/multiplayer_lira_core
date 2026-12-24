class_name MimicoInputCodec
extends RefCounted
## A command occupies exactly 29 bytes before ENet/RPC overhead.
## No Variant object deserialization. Quantized vectors/forces, full sequence and mask.
const FRAME_BYTES: int = 29
const AXIS_SCALE: float = 32767.0

static func encode_frame(frame: Array) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	var validated: Array = MimicoInputFrames.validate(frame)
	if validated.is_empty():
		return bytes
	bytes.resize(FRAME_BYTES)
	bytes.encode_u32(0, int(validated[0]))
	var move: Vector2 = validated[1]
	var look: Vector2 = validated[2]
	var forward: Vector3 = validated[3]
	var digital: Vector2 = validated[4]
	bytes.encode_s16(4, _quantize(move.x))
	bytes.encode_s16(6, _quantize(move.y))
	bytes.encode_s16(8, _quantize(look.x))
	bytes.encode_s16(10, _quantize(look.y))
	bytes.encode_s16(12, _quantize(forward.x))
	bytes.encode_s16(14, _quantize(forward.y))
	bytes.encode_s16(16, _quantize(forward.z))
	bytes.encode_s16(18, _quantize(digital.x))
	bytes.encode_s16(20, _quantize(digital.y))
	bytes.encode_u8(22, roundi(float(validated[5]) * 255.0))
	bytes.encode_u8(23, roundi(float(validated[6]) * 255.0))
	bytes.encode_u32(24, int(validated[7]))
	bytes.encode_u8(28, 1 if bool(validated[8]) else 0)
	return bytes

static func _quantize(value: float) -> int:
	return roundi(clampf(value, -1.0, 1.0) * AXIS_SCALE)

static func decode_frame(bytes: PackedByteArray, offset: int = 0) -> Array:
	if offset < 0 or offset + FRAME_BYTES > bytes.size():
		return []
	if bytes.decode_u8(offset + 28) > 1:
		return []
	var move: Vector2 = Vector2(bytes.decode_s16(offset+4), bytes.decode_s16(offset+6)) / AXIS_SCALE
	var look: Vector2 = Vector2(bytes.decode_s16(offset+8), bytes.decode_s16(offset+10)) / AXIS_SCALE
	var forward: Vector3 = Vector3(bytes.decode_s16(offset+12), bytes.decode_s16(offset+14), bytes.decode_s16(offset+16)) / AXIS_SCALE
	var digital: Vector2 = Vector2(bytes.decode_s16(offset+18), bytes.decode_s16(offset+20)) / AXIS_SCALE
	# Both receiver and local history normalize this decoded value exactly once.
	return [bytes.decode_u32(offset), move, look, forward, digital,
		float(bytes.decode_u8(offset+22))/255.0, float(bytes.decode_u8(offset+23))/255.0,
		bytes.decode_u32(offset+24), bytes.decode_u8(offset+28) == 1]

static func decode_batch(bytes: PackedByteArray) -> Array[Array]:
	var result: Array[Array] = []
	if bytes.is_empty() or bytes.size() % FRAME_BYTES != 0 or bytes.size() > FRAME_BYTES * MimicoInputFrames.MAX_BATCH:
		return result
	for offset: int in range(0, bytes.size(), FRAME_BYTES):
		var frame: Array = decode_frame(bytes, offset)
		if frame.is_empty():
			return []
		result.append(frame)
	return result
