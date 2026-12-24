class_name MimicoSimulationState
extends MimicoRuntimeResource
## Complete model state for the reference locomotion model.
## Extend capture/restore with additional fields for a different game model.
const BYTE_SIZE: int = 45

@export var position: Vector3 = Vector3.ZERO:
	set(value):
		if position != value:
			position = value
			mark_dirty()
@export var velocity: Vector3 = Vector3.ZERO:
	set(value):
		if velocity != value:
			velocity = value
			mark_dirty()
@export var yaw: float = 0.0:
	set(value):
		if yaw != value:
			yaw = value
			mark_dirty()
@export var grounded: bool = false:
	set(value):
		if grounded != value:
			grounded = value
			mark_dirty()
@export var pressed: int = 0:
	set(value):
		if pressed != value:
			pressed = value
			mark_dirty()
@export var step_index: int = 0:
	set(value):
		if step_index != value:
			step_index = value
			mark_dirty()
@export var dash_remaining: int = 0:
	set(value):
		if dash_remaining != value:
			dash_remaining = value
			mark_dirty()
@export var cooldown_remaining: int = 0:
	set(value):
		if cooldown_remaining != value:
			cooldown_remaining = value
			mark_dirty()
@export var blocking: bool = false:
	set(value):
		if blocking != value:
			blocking = value
			mark_dirty()

## Shared by the server snapshot and the predicted local HUD.
func presentation_name() -> String:
	return "walk" if Vector2(velocity.x, velocity.z).length_squared() > 0.001 else "idle"

## Fixed layout, no object serialization; independent from live fields.
## pos/vel/yaw float32, step and mask uint32, remaining timers uint32, flag byte.
func snapshot_size() -> int:
	return BYTE_SIZE

func capture() -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(BYTE_SIZE)
	bytes.encode_float(0, position.x)
	bytes.encode_float(4, position.y)
	bytes.encode_float(8, position.z)
	bytes.encode_float(12, velocity.x)
	bytes.encode_float(16, velocity.y)
	bytes.encode_float(20, velocity.z)
	bytes.encode_float(24, yaw)
	bytes.encode_u32(28, step_index)
	bytes.encode_u32(32, pressed)
	bytes.encode_u32(36, dash_remaining)
	bytes.encode_u32(40, cooldown_remaining)
	bytes.encode_u8(44, (1 if grounded else 0) | (2 if blocking else 0))
	return bytes

func can_restore(bytes: PackedByteArray) -> bool:
	if bytes.size() != snapshot_size():
		return false
	for offset: int in range(0, 28, 4):
		if not is_finite(bytes.decode_float(offset)):
			return false
	return bytes.decode_u8(44) <= 3

func restore(bytes: PackedByteArray) -> bool:
	if not can_restore(bytes):
		return false
	var next_position: Vector3 = Vector3(bytes.decode_float(0), bytes.decode_float(4), bytes.decode_float(8))
	var next_velocity: Vector3 = Vector3(bytes.decode_float(12), bytes.decode_float(16), bytes.decode_float(20))
	var next_yaw: float = bytes.decode_float(24)
	var flags: int = bytes.decode_u8(44)
	if not next_position.is_finite() or not next_velocity.is_finite() or not is_finite(next_yaw) or flags > 3:
		return false
	begin_update()
	position = next_position
	velocity = next_velocity
	yaw = next_yaw
	step_index = bytes.decode_u32(28)
	pressed = bytes.decode_u32(32)
	dash_remaining = bytes.decode_u32(36)
	cooldown_remaining = bytes.decode_u32(40)
	grounded = (flags & 1) != 0
	blocking = (flags & 2) != 0
	end_update()
	return true

func reset_at(spawn_position: Vector3, spawn_yaw: float) -> void:
	begin_update()
	position = spawn_position
	velocity = Vector3.ZERO
	yaw = spawn_yaw
	grounded = false
	pressed = 0
	step_index = 0
	dash_remaining = 0
	cooldown_remaining = 0
	blocking = false
	end_update()
