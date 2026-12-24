extends MimicoSimulationMode
var movement: MimicoMovementModel = MimicoMovementModel.new()

func step(state: MimicoModeState, input: ControllerInput, dt: float, world: MimicoMotionQuery) -> void:
	movement.step(state, input, dt, world)
