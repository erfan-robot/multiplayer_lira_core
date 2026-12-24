extends MimicoSimulationMode
## Low hover keeps the capsule within reach of the crystal.
const DURATION: float = 3.0
const COOLDOWN: float = 5.0
const HEIGHT: float = 0.85
var movement: MimicoMovementModel = MimicoMovementModel.new()

func _init() -> void:
	action = &"fly"
	button = 6
	timers = [&"flight", &"cooldown"]
	expires_in_menu = true
	movement.speed = 9.0
	movement.gravity = 0.0

func wants_enter(state: MimicoModeState, input: ControllerInput) -> bool:
	return input.is_button_pressed(button) and (state.pressed & (1 << button)) == 0

func can_enter(state: MimicoModeState) -> bool:
	return state.value(&"cooldown") == 0

func enter(state: MimicoModeState, dt: float) -> void:
	state.set_value(&"flight", maxi(1, roundi(DURATION / dt)))

func finished(state: MimicoModeState, _input: ControllerInput) -> bool:
	return state.value(&"flight") == 0

func exit(state: MimicoModeState, dt: float) -> void:
	state.set_value(&"cooldown", roundi(COOLDOWN / dt))

func step(state: MimicoModeState, input: ControllerInput, dt: float, world: MimicoMotionQuery) -> void:
	state.grounded = false
	state.velocity.y = clampf((HEIGHT - state.position.y) / dt, -3.0, 3.0)
	movement.step(state, input, dt, world)
