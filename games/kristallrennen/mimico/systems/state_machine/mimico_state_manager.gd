class_name MimicoStateManager extends MimicoSimulationModel
## Stateless dispatch shared by server and prediction. Games supply the rules.
## Games may override this guard to allow direct transitions between special modes.
func allows_transition(state: MimicoModeState, next: int) -> bool:
	return next == 0 or state.active_state == 0

func request(state: MimicoSimulationState, next: int, dt: float = 0.0) -> bool:
	var data: MimicoModeState = state as MimicoModeState
	if data == null or next < 0 or next >= data.rules.size() or data.active_state == next:
		return false
	var seconds: float = dt if dt > 0.0 else 1.0 / Engine.physics_ticks_per_second
	if data.active_state == data.menu_index:
		if next != data.previous_state:
			return false
	elif next == data.menu_index:
		data.previous_state = data.active_state
	else:
		if not allows_transition(data, next) or (next != 0 and not data.rules[next].can_enter(data)):
			return false
		data.rules[data.active_state].exit(data, seconds)
		data.rules[next].enter(data, seconds)
	data.active_state = next
	data.mark_dirty()
	return true

func _transition(data: MimicoModeState, input: ControllerInput, dt: float) -> void:
	data.tick_timers()
	if data.menu_index >= 0 and input.in_menu:
		request(data, data.menu_index, dt)
		var suspended: MimicoSimulationMode = data.rules[data.previous_state]
		if suspended.expires_in_menu and suspended.finished(data, input):
			suspended.exit(data, dt)
			data.previous_state = 0
			data.mark_dirty()
		return
	if data.active_state == data.menu_index:
		request(data, data.previous_state, dt)
	if data.rules[data.active_state].finished(data, input):
		request(data, 0, dt)
	if data.active_state == 0:
		for index: int in range(1, data.rules.size()):
			if index != data.menu_index and data.rules[index].wants_enter(data, input) and request(data, index, dt):
				break

func can_use(state: MimicoSimulationState, action: StringName) -> bool:
	var data: MimicoModeState = state as MimicoModeState
	return data != null and data.active_state >= 0 and data.active_state < data.rules.size() and data.rules[data.active_state].allows_action(action)

func step(state: MimicoSimulationState, input: ControllerInput, dt: float, world: MimicoMotionQuery) -> void:
	var data: MimicoModeState = state as MimicoModeState
	if data == null or data.rules.is_empty():
		push_error("Expected a configured MimicoModeState")
		return
	_transition(data, input, dt)
	_before_move(data, input)
	data.rules[data.active_state].step(data, input, dt, world)

func _before_move(_state: MimicoModeState, _input: ControllerInput) -> void:
	pass
