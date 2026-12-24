class_name ControllerInput
extends MimicoRuntimeResource
## One long-lived input Resource per input owner / simulated player.
## tick is the command sequence; revision is the semantic input change counter.

const RELEASED: float = 0.0
const JUST_PRESSED: float = 1.0
const HELD: float = 0.7

@export var tick: int = 0:
	set(value):
		if tick == value:
			return
		tick = value
		_payload_valid = false # tick alone is not a semantic change
@export var direction: Vector2 = Vector2.ZERO:
	set(value):
		if direction != value:
			direction = value
			_move_valid = false
			_input_dirty()
@export var lookup_direction: Vector2 = Vector2.ZERO:
	set(value):
		if lookup_direction != value:
			lookup_direction = value
			_input_dirty()
@export var lookup_direction_vector: Vector3 = Vector3.FORWARD:
	set(value):
		if lookup_direction_vector != value:
			lookup_direction_vector = value
			_basis_valid = false
			_move_valid = false
			_input_dirty()
@export var digital_direction: Vector2 = Vector2.ZERO:
	set(value):
		if digital_direction != value:
			digital_direction = value
			_input_dirty()
@export var force_left: float = 0.0:
	set(value):
		if force_left != value:
			force_left = value
			_input_dirty()
@export var force_right: float = 0.0:
	set(value):
		if force_right != value:
			force_right = value
			_input_dirty()
@export var pressed: int = 0:
	set(value):
		value &= 0xffffffff
		if pressed != value:
			pressed = value
			_buttons_valid = false
			_input_dirty()
@export var in_menu: bool = false:
	set(value):
		if in_menu != value:
			in_menu = value
			_input_dirty()

var previous_pressed: int = 0:
	set(value):
		value &= 0xffffffff
		if previous_pressed != value:
			var changed_held_bits: int = pressed & (previous_pressed ^ value)
			previous_pressed = value
			if changed_held_bits != 0:
				_buttons_valid = false
				_input_dirty()

var buttons: Dictionary:
	get:
		_ensure_buttons()
		return _buttons

var movement_forward: Vector3:
	get:
		_ensure_basis()
		return _forward

var movement_right: Vector3:
	get:
		_ensure_basis()
		return _right

var _buttons: Dictionary = {}
var _buttons_valid: bool = false
var _basis_valid: bool = false
var _payload_valid: bool = false
var _payload: Dictionary = {}
var _forward: Vector3 = Vector3.FORWARD
var _right: Vector3 = Vector3.RIGHT
var _move_valid: bool = false
var _cached_move: Vector3 = Vector3.ZERO

func _input_dirty() -> void:
	_payload_valid = false
	mark_dirty()

func _ensure_buttons() -> void:
	if _buttons_valid:
		return
	# A fresh immutable value is needed only when button representation changes.
	var result: Dictionary = {}
	var just_mask: int = pressed & ~previous_pressed
	for i: int in 32:
		var bit: int = 1 << i
		if pressed & bit:
			result[i] = JUST_PRESSED if just_mask & bit else HELD
	result.make_read_only()
	_buttons = result
	_buttons_valid = true

func _ensure_basis() -> void:
	if _basis_valid:
		return
	var flat: Vector3 = lookup_direction_vector
	flat.y = 0.0
	_forward = flat.normalized() if flat.length_squared() > 0.000001 else Vector3.FORWARD
	_right = _forward.cross(Vector3.UP)
	_basis_valid = true

func get_move_direction() -> Vector3:
	if not _move_valid:
		_ensure_basis()
		_cached_move = (_right * -direction.x + _forward * direction.y).normalized()
		_move_valid = true
	return _cached_move

## The action is a bit index (0..31), shared by every peer.
func set_button(action: int, value: bool) -> void:
	if action < 0 or action >= 32:
		push_error("Button index must be between 0 and 31")
		return
	var bit: int = 1 << action
	pressed = (pressed | bit) if value else (pressed & ~bit)

func is_button_pressed(action: int) -> bool:
	return action >= 0 and action < 32 and (pressed & (1 << action)) != 0

func is_button_just_pressed(action: int) -> bool:
	return action >= 0 and action < 32 and (pressed & ~previous_pressed & (1 << action)) != 0

func is_button_long_pressed(action: int) -> bool:
	return action >= 0 and action < 32 and (pressed & previous_pressed & (1 << action)) != 0

## Independent command value; the history must never reference the mutable Resource.
func to_array() -> Array:
	return [tick, direction, lookup_direction, lookup_direction_vector, digital_direction,
		force_left, force_right, pressed, in_menu]

func apply_array(data: Array) -> void:
	begin_update()
	tick = data[0]
	direction = data[1]
	lookup_direction = data[2]
	lookup_direction_vector = data[3]
	digital_direction = data[4]
	force_left = data[5]
	force_right = data[6]
	pressed = data[7]
	in_menu = data[8]
	end_update()

## Exact previous simulated mask is needed for edge reconstruction.
func apply_tick(data: Array, previous_mask: int) -> void:
	begin_update()
	previous_pressed = previous_mask
	apply_array(data)
	end_update()

func reset_values(sequence: int = 0) -> void:
	apply_tick(MimicoInputFrames.neutral(sequence), 0)

func get_data() -> Dictionary:
	if not _payload_valid:
		_payload = {"tick": tick, "direction": direction, "lookup_direction": lookup_direction,
			"lookup_direction_vector": lookup_direction_vector, "digital_direction": digital_direction,
			"force_left": force_left, "force_right": force_right, "buttons": buttons, "in_menu": in_menu}
		_payload.make_read_only()
		_payload_valid = true
	return _payload

static func to_dictionary(input: ControllerInput) -> Dictionary:
	## Borrowed read-only cached representation. Use duplicate(true) if editing.
	return input.get_data()
