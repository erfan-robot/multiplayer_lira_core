class_name MimicoInputFrames
extends RefCounted
## Transport values, not mutable simulation Resources.
const MAX_BATCH: int = 10
const MAX_FUTURE: int = 120
const MAX_PENDING: int = 240

static func neutral(tick: int = 0) -> Array:
	return [tick, Vector2.ZERO, Vector2.ZERO, Vector3.FORWARD,
		Vector2.ZERO, 0.0, 0.0, 0, false]

static func validate(raw: Variant) -> Array:
	if not raw is Array or raw.size() != 9:
		return []
	if not raw[0] is int or raw[0] < 0 or raw[0] > 2147483647:
		return []
	if not raw[1] is Vector2 or not raw[2] is Vector2 or not raw[3] is Vector3 or not raw[4] is Vector2:
		return []
	if not raw[1].is_finite() or not raw[2].is_finite() or not raw[3].is_finite() or not raw[4].is_finite():
		return []
	if not (raw[5] is int or raw[5] is float) or not (raw[6] is int or raw[6] is float):
		return []
	if not is_finite(float(raw[5])) or not is_finite(float(raw[6])):
		return []
	if not raw[7] is int or raw[7] < 0 or raw[7] > 0xffffffff or not raw[8] is bool:
		return []
	var look: Vector3 = raw[3].clamp(-Vector3.ONE, Vector3.ONE)
	look = look.normalized() if look.length_squared() > 0.000001 else Vector3.FORWARD
	return [raw[0], _unit(raw[1]), _unit(raw[2]), look, _unit(raw[4]),
		clampf(float(raw[5]), 0.0, 1.0), clampf(float(raw[6]), 0.0, 1.0), raw[7], raw[8]]

static func _unit(value: Vector2) -> Vector2:
	return value.clamp(-Vector2.ONE, Vector2.ONE).limit_length(1.0)
