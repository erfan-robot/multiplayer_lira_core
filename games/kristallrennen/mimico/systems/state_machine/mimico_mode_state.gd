class_name MimicoModeState extends MimicoSimulationState
## One state per simulation role. The field order is fixed before the first tick.
var active_state: int = 0
var previous_state: int = 0
var _names: Array[StringName] = []
var _defaults: Dictionary[StringName, int] = {}
var _values: Dictionary[StringName, int] = {}
var _timers: Array[StringName] = []
var _layout: String = ""

var rules: Array[MimicoSimulationMode] = []
var menu_index: int = -1

## Slot zero is the default mode. A menu is optional.
func setup(definitions: Array[MimicoSimulationMode], menu: int = -1, reserved_buttons: int = 0) -> void:
	if not rules.is_empty() or definitions.is_empty() or definitions.size() > 256 or menu == 0 or menu < -1 or menu >= definitions.size():
		push_error("Invalid mode configuration")
		return
	menu_index = menu
	_layout = "menu=" + str(menu)
	if not _validate_modes(definitions, reserved_buttons):
		return
	for rule: MimicoSimulationMode in definitions:
		var script: Script = rule.get_script() as Script
		var key: StringName = StringName(script.resource_path.get_file().get_basename())
		rule._index = rules.size()
		rules.append(rule)
		register_mode(key, rule.fields, rule.timers)
		_layout += "@" + str(rule.button)

func _validate_modes(definitions: Array[MimicoSimulationMode], reserved_buttons: int) -> bool:
	var used: int = reserved_buttons
	var names: Array[StringName] = []
	var keys: Array[StringName] = []
	for rule: MimicoSimulationMode in definitions:
		if rule == null:
			push_error("Missing mode definition")
			return false
		var script: Script = rule.get_script() as Script
		var key: StringName = StringName(script.resource_path.get_file().get_basename())
		if key == &"" or names.has(key):
			push_error("Invalid or duplicate mode: " + String(key))
			return false
		names.append(key)
		for field: StringName in rule.fields:
			if field == &"" or keys.has(field) or rule.fields[field] < -2147483648 or rule.fields[field] > 2147483647:
				push_error("Invalid or duplicate mode field: " + String(field))
				return false
			keys.append(field)
		for timer: StringName in rule.timers:
			if timer == &"" or keys.has(timer):
				push_error("Invalid or duplicate mode timer: " + String(timer))
				return false
			keys.append(timer)
		if rule.action != &"":
			if rule.button < 0 or rule.button >= 32 or (used & (1 << rule.button)) != 0:
				push_error("Choose a free input bit for " + String(rule.action))
				return false
			used |= 1 << rule.button
	return true

func register_mode(key: StringName, fields: Dictionary[StringName, int], timers: Array[StringName]) -> void:
	if key == &"" or _names.has(key) or _names.size() >= 256:
		push_error("Invalid or duplicate mode: " + String(key))
		return
	_names.append(key)
	_layout += "/" + String(key)
	for field: StringName in fields:
		_register_field(field, fields[field], false)
	for timer: StringName in timers:
		_register_field(timer, 0, true)

func _register_field(field: StringName, initial: int, timer: bool) -> void:
	if field == &"" or _defaults.has(field) or initial < -2147483648 or initial > 2147483647:
		push_error("Invalid or duplicate mode field: " + String(field))
		return
	_defaults[field] = initial
	_values[field] = initial
	_layout += ("#" if timer else ":") + String(field) + "=" + str(initial)
	if timer:
		_timers.append(field)

func layout_id() -> StringName:
	return StringName(str(_layout.hash()))

func mode() -> String:
	return String(_names[active_state])

func presentation_name() -> String:
	return mode() if active_state != 0 else super.presentation_name()

func value(key: StringName) -> int:
	return _values[key]

func set_value(key: StringName, amount: int) -> void:
	if not _defaults.has(key) or amount < -2147483648 or amount > 2147483647 or (amount < 0 and _timers.has(key)):
		push_error("Invalid mode value: " + String(key))
		return
	if _values[key] != amount:
		_values[key] = amount
		mark_dirty()

func tick_timers() -> void:
	for key: StringName in _timers:
		if _values[key] > 0:
			_values[key] -= 1
			mark_dirty()

func snapshot_size() -> int:
	return BYTE_SIZE + 2 + 4 * _defaults.size()

func capture() -> PackedByteArray:
	var data: PackedByteArray = super.capture()
	data.resize(snapshot_size())
	data[BYTE_SIZE] = active_state
	data[BYTE_SIZE + 1] = previous_state
	var offset: int = BYTE_SIZE + 2
	for key: StringName in _defaults:
		data.encode_s32(offset, _values[key])
		offset += 4
	return data

func can_restore(data: PackedByteArray) -> bool:
	if not super.can_restore(data) or data[BYTE_SIZE] >= _names.size() or data[BYTE_SIZE + 1] >= _names.size() or data[BYTE_SIZE + 1] == menu_index:
		return false
	var offset: int = BYTE_SIZE + 2
	for key: StringName in _defaults:
		if _timers.has(key) and data.decode_s32(offset) < 0:
			return false
		offset += 4
	return true

func restore(data: PackedByteArray) -> bool:
	begin_update()
	var ok: bool = super.restore(data)
	if ok:
		active_state = data[BYTE_SIZE]
		previous_state = data[BYTE_SIZE + 1]
		var offset: int = BYTE_SIZE + 2
		for key: StringName in _defaults:
			_values[key] = data.decode_s32(offset)
			offset += 4
		mark_dirty()
	end_update()
	return ok

func reset_at(spawn_position: Vector3, spawn_yaw: float) -> void:
	begin_update()
	super.reset_at(spawn_position, spawn_yaw)
	active_state = 0
	previous_state = 0
	for key: StringName in _defaults:
		_values[key] = _defaults[key]
	mark_dirty()
	end_update()
