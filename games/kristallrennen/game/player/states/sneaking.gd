extends MimicoSimulationMode

var movement: MimicoMovementModel = MimicoMovementModel.new()

func _init() -> void:
	action = &"sneak"
	button = 7
	fields = {&"sneak_ticks": 0}
	movement.speed = 2.0
	movement.dash_button = -1
	movement.block_button = -1

func wants_enter(_state: MimicoModeState, input: ControllerInput) -> bool:
	return input.is_button_pressed(button)

func finished(_state: MimicoModeState, input: ControllerInput) -> bool:
	return not input.is_button_pressed(button)

func step(state: MimicoModeState, input: ControllerInput, dt: float, world: MimicoMotionQuery) -> void:
	state.set_value(&"sneak_ticks", state.value(&"sneak_ticks") + 1)
	movement.step(state, input, dt, world)
