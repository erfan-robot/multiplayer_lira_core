class_name MimicoMovementModel
extends MimicoSimulationModel
## Reference locomotion: gravity, directional movement, dash and block.
## No FSM enter/exit, no effects, no input sampling, no networking.
@export var speed: float = 6.0
@export var dash_multiplier: float = 2.0
@export var block_multiplier: float = 0.5
@export var gravity: float = 9.8
@export var dash_duration_ticks: int = 12
@export var cooldown_ticks: int = 48
@export var dash_button: int = 5
@export var block_button: int = 1

func schema() -> StringName:
	return &"mimico.movement.v1"

func step(state: MimicoSimulationState, input: ControllerInput, dt: float, world: MimicoMotionQuery) -> void:
	# State.pressed, not the live device, defines the prior simulated edge.
	var dash_edge: bool = input.is_button_pressed(dash_button) and (state.pressed & (1 << dash_button)) == 0
	if state.dash_remaining > 0:
		state.dash_remaining -= 1
	elif state.cooldown_remaining > 0:
		state.cooldown_remaining -= 1
	if dash_edge and state.dash_remaining == 0 and state.cooldown_remaining == 0 and not input.in_menu:
		state.dash_remaining = maxi(1, dash_duration_ticks)
		state.cooldown_remaining = maxi(0, cooldown_ticks)
	state.blocking = input.is_button_pressed(block_button) and not input.in_menu
	var multiplier: float = dash_multiplier if state.dash_remaining > 0 else 1.0
	if state.blocking:
		multiplier = block_multiplier
	var direction: Vector3 = input.get_move_direction() if not input.in_menu else Vector3.ZERO
	var vertical: float = state.velocity.y - gravity * dt
	if state.grounded:
		vertical = minf(vertical, 0.0)
	state.velocity = Vector3(direction.x * speed * multiplier, vertical, direction.z * speed * multiplier)
	if direction.length_squared() > 0.000001:
		state.yaw = atan2(direction.x, direction.z)
	world.move(state, state.velocity * dt, dt)
	state.pressed = input.pressed
	state.step_index += 1
