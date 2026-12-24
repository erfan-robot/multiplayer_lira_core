class_name MimicoSimulationModel
extends Resource
## Explicit deterministic step boundary. Model is configuration/behavior, not player state.
## Do not query clocks, Input, Nodes, random numbers or emit game events here.
func schema() -> StringName:
	return &"mimico.base.v1"

func step(state: MimicoSimulationState, input: ControllerInput, dt: float, world: MimicoMotionQuery) -> void:
	state.step_index += 1
	state.pressed = input.pressed
	world.move(state, state.velocity * dt, dt)
