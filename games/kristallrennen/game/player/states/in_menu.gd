extends MimicoSimulationMode
## Keep gravity and collisions active while local controls are suspended.
var movement: MimicoMovementModel = MimicoMovementModel.new()

func step(state: MimicoModeState, input: ControllerInput, dt: float, world: MimicoMotionQuery) -> void:
	state.velocity.y = minf(state.velocity.y, 0.0)
	movement.step(state, input, dt, world)
