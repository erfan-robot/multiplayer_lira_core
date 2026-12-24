class_name ServerSimulation extends ControlledScript
## One authority simulation. Stable live world; historical frames are value snapshots.
signal keyframe_ready(key: Dictionary)
signal deltas_ready(key_tick: int, deltas: Array[Dictionary])
signal tick_completed(tick: int)
signal prediction_ready(peer_id: int, player_id: String, tick: int, epoch: int, ack: int, generation: int, schema_id: StringName, payload: PackedByteArray)

@export var player_body_state_machine_scene: PackedScene
@export_range(1, 12) var send_every: int = 3
@export_range(15, 300) var keyframe_every: int = 60
@export_range(0, 500) var max_rewind_ms: int = 200
@export var game_state: GameStateData = GameStateData.new()
@export var rewind_history: MimicoRewindHistory = MimicoRewindHistory.new()

var manager: GameStateManager
var recorder: InputRecorder = null
var state_machines: Dictionary[String, PlayerStateMachine] = {}
var _drivers: Dictionary[String, MimicoReplayDriver] = {}
var _ordered_ids: Array[String] = []
var _waiting: Dictionary[String, PlayerController] = {}
var _key: Dictionary = {}
var _generation: int = 0

func _ready() -> void:
	set_physics_process(is_active)
	process_physics_priority = 0

func on_activate_script() -> void:
	game_state.epoch += 1
	game_state.clear_players()
	_key = {}
	rewind_history.capacity = maxi(4, ceili(float(max_rewind_ms)*Engine.physics_ticks_per_second/1000.0)+4)
	rewind_history.reset_values()
	for id: String in manager.player_controllers:
		add_player(id)
	set_physics_process(true)

func on_deactivate_script() -> void:
	set_physics_process(false)
	for id: String in _waiting.keys():
		_unwait(id)
	for id: String in _ordered_ids.duplicate():
		remove_player(id)
	game_state.clear_players()
	rewind_history.reset_values()
	_key = {}

func _physics_process(delta: float) -> void:
	if is_active:
		step(delta)

func add_player(id: String) -> void:
	if not is_active or game_state.players.has(id) or _waiting.has(id):
		return
	var pc: PlayerController = manager.player_controllers.get(id)
	if not is_instance_valid(pc):
		return
	if not pc.is_node_ready() or not is_instance_valid(pc.input_manager):
		_waiting[id] = pc
		pc.ready_to_use.connect(_on_player_ready.bind(id), CONNECT_ONE_SHOT)
		return
	_add_player(id, pc)

func _on_player_ready(pc: PlayerController, id: String) -> void:
	_waiting.erase(id)
	if is_active and manager.player_controllers.get(id) == pc and is_instance_valid(pc.input_manager):
		_add_player(id, pc)

func _unwait(id: String) -> void:
	var pc: PlayerController = _waiting.get(id)
	_waiting.erase(id)
	if is_instance_valid(pc) and pc.ready_to_use.is_connected(_on_player_ready.bind(id)):
		pc.ready_to_use.disconnect(_on_player_ready.bind(id))

func _add_player(id: String, pc: PlayerController) -> void:
	if game_state.players.has(id):
		return
	var driver: MimicoReplayDriver = pc.replay_driver
	var use_driver: bool = is_instance_valid(driver) and driver.use_replay_model
	var machine: PlayerStateMachine
	if use_driver:
		if not is_instance_valid(pc.player_body):
			push_error("Server simulation requires a CharacterBody3D")
			return
	else:
		if player_body_state_machine_scene == null:
			push_error("Assign the existing PlayerStateMachine scene in ServerSimulation")
			return
		var candidate: Node = player_body_state_machine_scene.instantiate()
		machine = candidate as PlayerStateMachine
		if not is_instance_valid(machine):
			candidate.free()
			push_error("Invalid Mimico PlayerStateMachine scene")
			return
		machine.name = "StateMachine_" + id
		machine.player_controller = pc
	_ordered_ids = _ordered_ids.duplicate()
	_ordered_ids.insert(_ordered_ids.bsearch(id), id)
	_generation += 1
	pc.authoritative_state.invalidate()
	pc.authoritative_state.generation = _generation
	pc.authoritative_state.teleport_id = 0
	game_state.attach_player(id, pc.authoritative_state)
	if use_driver:
		driver.configure(pc.player_body)
		driver.activate_script()
		driver.initialize_authority()
		_drivers[id] = driver
	else:
		add_child(machine)
		machine.mode = manager.mode
		state_machines[id] = machine
		machine.activate_script()
		if manager.default_state != "not_active":
			machine.set_state(manager.default_state)
	pc.authoritative_state.read_from(pc)

func remove_player(id: String) -> void:
	if _waiting.has(id):
		_unwait(id)
	var machine: PlayerStateMachine = state_machines.get(id)
	if is_instance_valid(machine):
		machine.set_state("not_active")
		machine.deactivate_script()
		machine.queue_free()
	state_machines.erase(id)
	var driver: MimicoReplayDriver = _drivers.get(id)
	if is_instance_valid(driver):
		driver.deactivate_script()
	_drivers.erase(id)
	_ordered_ids = _ordered_ids.duplicate()
	_ordered_ids.erase(id)
	var data: PlayerStateData = game_state.players.get(id)
	if is_instance_valid(data):
		data.invalidate()
	game_state.remove_player(id)

func set_state(id: String, state: String) -> void:
	if state_machines.has(id):
		state_machines[id].set_state(state)

func step(delta: float) -> void:
	game_state.tick += 1
	# Borrow the current order; registry changes replace this internal index.
	# No sorting/list allocation in the usual tick.
	var ids: Array[String] = _ordered_ids
	for id: String in ids:
		var driver: MimicoReplayDriver = _drivers.get(id)
		if is_instance_valid(driver):
			var pc: PlayerController = manager.player_controllers.get(id)
			if not is_instance_valid(pc) or not is_instance_valid(pc.input_manager):
				continue
			driver.step_authority(pc.input_manager.controller_input, 1.0 / float(Engine.physics_ticks_per_second))
			# Jolt may still query a moving CharacterBody at its previous position.
			if is_instance_valid(pc.player_contact):
				pc.player_contact.force_update_transform()
			_project_driver_state(pc, driver.state)
		else:
			var machine: PlayerStateMachine = state_machines.get(id)
			if is_instance_valid(machine):
				machine.on_tick.emit(delta)
	for id: String in ids:
		var pc: PlayerController = manager.player_controllers.get(id)
		if not is_instance_valid(pc) or not game_state.players.has(id):
			continue
		game_state.players[id].read_from(pc)
		if recorder and is_instance_valid(pc.input_manager):
			recorder.record_input(game_state.tick, id, pc.input_manager.controller_input)
	if max_rewind_ms > 0:
		rewind_history.record(game_state)
	tick_completed.emit(game_state.tick)
	if not is_active:
		return
	if _key.is_empty() or game_state.tick - int(_key.t) >= maxi(1, keyframe_every):
		_key = game_state.snapshot()
		if recorder:
			recorder.record_keyframe(_key)
		keyframe_ready.emit(_key)
		if is_active:
			_send_prediction_states()
	elif game_state.tick % maxi(1, send_every) == 0:
		var deltas: Array[Dictionary] = [game_state.delta_from(_key)]
		deltas_ready.emit(int(_key.t), deltas)
		if is_active:
			_send_prediction_states()

func _project_driver_state(pc: PlayerController, simulation_state: MimicoSimulationState) -> void:
	var data: PlayerData = pc.player_data
	data.begin_update()
	data.velocity = simulation_state.velocity
	data.velocity_y = simulation_state.velocity.y
	data.is_on_floor = simulation_state.grounded
	data.is_dashing = simulation_state.dash_remaining > 0
	data.is_blocking = simulation_state.blocking
	data.state = simulation_state.presentation_name()
	data.end_update()

func _send_prediction_states() -> void:
	if not manager.is_multiplayer_authority():
		return
	for id: String in _drivers:
		var pc: PlayerController = manager.player_controllers.get(id)
		if not is_instance_valid(pc) or not is_instance_valid(pc.input_manager):
			continue
		var input: InputManager = pc.input_manager
		if not input.is_remote or not input.use_tick_batch_transport:
			continue
		var peer_id: int = input.get_multiplayer_authority()
		if peer_id == multiplayer.get_unique_id() or not multiplayer.get_peers().has(peer_id):
			continue
		var driver: MimicoReplayDriver = _drivers[id]
		prediction_ready.emit(peer_id, id, game_state.tick, game_state.epoch, input.get_consumed_tick(),
			pc.authoritative_state.generation, driver.model.schema(), driver.capture())

## Call only after authority validated a gameplay action, never exposed as client RPC.
func historical_transforms_for_peer(peer_id: int) -> Dictionary:
	if not is_active or not manager.is_server() or not manager.is_multiplayer_authority():
		return {}
	var rtt: float = manager.get_peer_rtt_ms(peer_id)
	if rtt < 0:
		return {}
	var delay: float = 0.0
	if peer_id != multiplayer.get_unique_id():
		delay = rtt * Engine.physics_ticks_per_second / 1000.0 + manager.view.snapshot_buffer.minimum_delay
	var limit: float = float(max_rewind_ms)*Engine.physics_ticks_per_second/1000.0
	return rewind_history.sample(float(game_state.tick)-clampf(delay, 0.0, limit), game_state)

## Validate the action first; apply damage or knockback only after this query.
func historical_sphere_hit_for_peer(peer_id: int, attacker_id: String, origin: Vector3, direction: Vector3, reach: float, radius: float) -> String:
	if not is_active or not manager.is_server() or not manager.is_multiplayer_authority() or not game_state.players.has(attacker_id):
		return ""
	var attacker: PlayerController = manager.player_controllers.get(attacker_id)
	if not is_instance_valid(attacker) or not is_instance_valid(attacker.input_manager) or attacker.input_manager.get_multiplayer_authority() != peer_id:
		return ""
	var rtt: float = manager.get_peer_rtt_ms(peer_id)
	if rtt < 0.0:
		return ""
	var delay: float = 0.0
	if peer_id != multiplayer.get_unique_id():
		delay = rtt * Engine.physics_ticks_per_second / 1000.0 + manager.view.snapshot_buffer.minimum_delay
	var limit: float = float(max_rewind_ms) * Engine.physics_ticks_per_second / 1000.0
	var tick: float = float(game_state.tick) - clampf(delay, 0.0, limit)
	var frame: Dictionary = rewind_history.sample(tick, game_state)
	if not frame.has(attacker_id) or origin.distance_to(frame[attacker_id]["pos"]) > 2.5:
		return ""
	return rewind_history.first_sphere_hit(tick, game_state, origin, direction, reach, radius, attacker_id)
