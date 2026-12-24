class_name GameStateManager extends ControlledScript
## Existing transport owner; no parallel MultiplayerAPI or Session replacement.
enum Mode { SERVER, CLIENT, HOST }
@export var default_state: String = "not_active"
@export var simulation: ServerSimulation
@export var view: ClientView
@export var enable_baseline_ack: bool = true

var player_controllers: Dictionary[String, PlayerController] = {}
var mode: Mode:
	get:
		return _mode
var _mode: Mode = Mode.CLIENT
var transfer_generation: int = 0
var restoring_checkpoint: bool = false
var _key_tick: int = -1
var _key_epoch: int = -1
var _baseline_acks: Dictionary[int, int] = {}

## The lobby assigns this ID consistently on every peer before activation.
func set_simulation_authority(peer_id: int) -> bool:
	if peer_id <= 0 or is_active:
		return false
	set_multiplayer_authority(peer_id, false)
	return true

func set_mode(new_mode: Mode) -> void:
	if new_mode == _mode:
		return
	var was_active: bool = is_active
	deactivate_script()
	_mode = new_mode
	if was_active:
		activate_script()

func get_player_simulation(player_id: String) -> PlayerStateMachine:
	return simulation.state_machines.get(player_id)

func activate_with_mode(new_mode: Mode) -> void:
	if _has_network() and (new_mode != Mode.CLIENT) != is_multiplayer_authority():
		push_error("Simulation role does not match the assigned authority")
		return
	set_mode(new_mode)
	activate_script()

## Call after activate_with_mode and before registering the player.
func configure_player_input(input: InputManager, owner_id: int) -> void:
	input.set_multiplayer_authority(owner_id)
	input.set_simulation_peer(get_multiplayer_authority(), transfer_generation)
	if has_view() and owner_id == multiplayer.get_unique_id():
		input.make_owner()
	else:
		input.make_remote()

func is_server() -> bool:
	return mode != Mode.CLIENT

func has_view() -> bool:
	return mode != Mode.SERVER

func on_activate_script() -> void:
	simulation.manager = self
	view.manager = self
	GameManager.start_entities(self)
	if not GameManager.on_player_added.is_connected(_on_player_added):
		GameManager.on_player_added.connect(_on_player_added)
	if not GameManager.on_player_removed.is_connected(_on_player_removed):
		GameManager.on_player_removed.connect(_on_player_removed)
	for id: String in GameManager.player_controllers:
		_register(id, GameManager.player_controllers[id])
	if is_server():
		simulation.keyframe_ready.connect(_send_keyframe)
		simulation.deltas_ready.connect(_send_deltas)
		simulation.prediction_ready.connect(_send_prediction_state)
		simulation.activate_script()
		simulation.tick_completed.connect(_flush_entities)
		multiplayer.peer_connected.connect(_send_entities)
		if not restoring_checkpoint:
			for peer: int in multiplayer.get_peers():
				_send_entities(peer)
	if has_view():
		view.activate_script()

func on_deactivate_script() -> void:
	if simulation.tick_completed.is_connected(_flush_entities):
		simulation.tick_completed.disconnect(_flush_entities)
	if multiplayer.peer_connected.is_connected(_send_entities):
		multiplayer.peer_connected.disconnect(_send_entities)
	GameManager.stop_entities()
	if simulation.keyframe_ready.is_connected(_send_keyframe):
		simulation.keyframe_ready.disconnect(_send_keyframe)
	if simulation.deltas_ready.is_connected(_send_deltas):
		simulation.deltas_ready.disconnect(_send_deltas)
	if simulation.prediction_ready.is_connected(_send_prediction_state):
		simulation.prediction_ready.disconnect(_send_prediction_state)
	simulation.deactivate_script()
	view.deactivate_script()
	if GameManager.on_player_added.is_connected(_on_player_added):
		GameManager.on_player_added.disconnect(_on_player_added)
	if GameManager.on_player_removed.is_connected(_on_player_removed):
		GameManager.on_player_removed.disconnect(_on_player_removed)
	player_controllers.clear()
	_baseline_acks.clear()
	_key_tick = -1
	_key_epoch = -1

func change_player_state(id: String, state: String) -> void:
	if is_server():
		simulation.set_state(id, state)

func change_all_player_states(state: String) -> void:
	default_state = state
	if is_server():
		for id: String in player_controllers:
			simulation.set_state(id, state)

func _on_player_added(player_controller: PlayerController, all: Dictionary[String, PlayerController]) -> void:
	var key: Variant = all.find_key(player_controller)
	if key != null:
		_register(String(key), player_controller)

func _on_player_removed(player_controller: PlayerController, _all: Dictionary[String, PlayerController]) -> void:
	var key: Variant = player_controllers.find_key(player_controller)
	if key == null:
		return
	var id: String = key
	simulation.remove_player(id)
	view.remove_player(id)
	player_controllers.erase(id)

func _register(id: String, player_controller: PlayerController) -> void:
	if player_controllers.has(id) and player_controllers[id] != player_controller:
		simulation.remove_player(id)
		view.remove_player(id)
	if is_instance_valid(player_controller.input_manager):
		player_controller.input_manager.set_simulation_peer(get_multiplayer_authority(), transfer_generation)
	player_controllers[id] = player_controller
	simulation.add_player(id)
	view.add_player(id)

func _has_network() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

func _send_keyframe(key: Dictionary) -> void:
	_key_tick = int(key.t)
	_key_epoch = int(key.get("e", 0))
	_baseline_acks.clear()
	if _has_network() and is_multiplayer_authority():
		_receive_keyframe.rpc(key)
	if mode == Mode.HOST and is_instance_valid(view.host_predictor):
		view.receive_keyframe(key)
		_correct_host()

func _correct_host() -> void:
	for id: String in player_controllers:
		var pc: PlayerController = player_controllers[id]
		if pc.input_manager.is_host:
			var world: GameStateData = simulation.game_state
			view.receive_prediction_state(id, world.tick, world.epoch, pc.input_manager.get_consumed_tick(),
				pc.authoritative_state.generation, pc.replay_driver.model.schema(), pc.replay_driver.capture())

func _update_host_view(key_tick: int, deltas: Array[Dictionary]) -> void:
	if mode == Mode.HOST and is_instance_valid(view.host_predictor):
		view.receive_deltas(key_tick, deltas)
		_correct_host()

func _send_deltas(key_tick: int, deltas: Array[Dictionary]) -> void:
	_update_host_view(key_tick, deltas)
	if not _has_network() or not is_multiplayer_authority():
		return
	if not enable_baseline_ack:
		_receive_deltas.rpc(key_tick, deltas)
		return
	var full: Dictionary = {}
	# One shared full snapshot constructed on demand, even if several peers need it.
	for peer: int in multiplayer.get_peers():
		if int(_baseline_acks.get(peer, -1)) == key_tick:
			_receive_deltas.rpc_id(peer, key_tick, deltas)
		else:
			if full.is_empty():
				full = simulation.game_state.snapshot()
			_receive_full.rpc_id(peer, full)

@rpc("authority", "call_remote", "reliable", 2)
func _receive_keyframe(key: Dictionary) -> void:
	if not is_active or is_server():
		return
	if view.receive_keyframe(key) and enable_baseline_ack and _has_network():
		_ack_keyframe.rpc_id(get_multiplayer_authority(), int(key.t), int(key.get("e", 0)))

@rpc("any_peer", "call_remote", "reliable", 2)
func _ack_keyframe(tick: int, epoch: int) -> void:
	if not is_active or not is_server() or not is_multiplayer_authority():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(sender) and tick == _key_tick and epoch == _key_epoch:
		_baseline_acks[sender] = tick

@rpc("authority", "call_remote", "unreliable_ordered", 3)
func _receive_deltas(key_tick: int, deltas: Array) -> void:
	if is_active and not is_server():
		view.receive_deltas(key_tick, deltas)

@rpc("authority", "call_remote", "unreliable", 3)
func _receive_full(frame: Dictionary) -> void:
	if is_active and not is_server():
		view.receive_full(frame)

func _send_prediction_state(peer_id: int, id: String, tick: int, epoch: int, ack: int, generation: int, schema_id: StringName, payload: PackedByteArray) -> void:
	if _has_network() and is_multiplayer_authority():
		_receive_prediction_state.rpc_id(peer_id, id, tick, epoch, ack, generation, schema_id, payload)

@rpc("authority", "call_remote", "unreliable", 3)
func _receive_prediction_state(id: String, tick: int, epoch: int, ack: int, generation: int, schema_id: StringName, payload: PackedByteArray) -> void:
	if is_active and not is_server():
		view.receive_prediction_state(id, tick, epoch, ack, generation, schema_id, payload)

## Server-side measured ENet RTT; no trusted latency parameter from a client.
func get_peer_rtt_ms(peer_id: int) -> float:
	if not is_multiplayer_authority():
		return -1.0
	if peer_id == multiplayer.get_unique_id():
		return 0.0
	if not multiplayer.get_peers().has(peer_id):
		return -1.0
	if not multiplayer.is_server() and peer_id != 1:
		return -1.0
	var transport: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not is_instance_valid(transport):
		return -1.0
	var peer: ENetPacketPeer = transport.get_peer(peer_id)
	if not is_instance_valid(peer):
		return -1.0
	return peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)

# Both initial state and updates use the same reliable ordered channel.
func _send_entities(peer: int) -> void:
	if not GameManager.entities.is_empty() and is_multiplayer_authority():
		_receive_entities.rpc_id(peer, transfer_generation, _capture_entities(GameManager.entities))

func _capture_entities(source: Dictionary[StringName, MimicoEntity]) -> Dictionary[String, Dictionary]:
	var batch: Dictionary[String, Dictionary] = {}
	for id: StringName in source:
		batch[String(id)] = source[id].capture_state().duplicate(true)
	return batch

func _flush_entities(tick: int) -> void:
	if GameManager.dirty_entities.is_empty() or tick % maxi(1, simulation.send_every) != 0:
		return
	if is_multiplayer_authority() and not multiplayer.get_peers().is_empty():
		_receive_entities.rpc(transfer_generation, _capture_entities(GameManager.dirty_entities))
	GameManager.dirty_entities.clear()

@rpc("authority", "call_remote", "reliable", 1)
func _receive_entities(generation: int, batch: Dictionary) -> void:
	if generation != transfer_generation or not is_active or is_server():
		return
	for key: Variant in batch:
		if not key is String or not batch[key] is Dictionary:
			continue
		var entity: MimicoEntity = GameManager.get_entity(StringName(key))
		if is_instance_valid(entity):
			entity.apply_state(batch[key])
