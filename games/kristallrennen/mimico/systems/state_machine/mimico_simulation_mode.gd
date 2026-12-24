class_name MimicoSimulationMode extends Resource
## Shared rules only. Store mutable player data on the supplied state.
var fields: Dictionary[StringName, int] = {}
var timers: Array[StringName] = []
var action: StringName = &""
var button: int = -1
var expires_in_menu: bool = false
var _index: int = -1

func id() -> int:
	return _index

func allows_action(_action: StringName) -> bool:
	return false

func can_enter(_state: MimicoModeState) -> bool:
	return true

func wants_enter(_state: MimicoModeState, _input: ControllerInput) -> bool:
	return false

func enter(_state: MimicoModeState, _dt: float) -> void:
	pass

func finished(_state: MimicoModeState, _input: ControllerInput) -> bool:
	return false

func exit(_state: MimicoModeState, _dt: float) -> void:
	pass

func step(_state: MimicoModeState, _input: ControllerInput, _dt: float, _world: MimicoMotionQuery) -> void:
	pass
