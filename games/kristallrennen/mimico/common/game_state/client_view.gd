class_name ClientView extends ControlledScript
## Rendering reads stable live presentation Resources. Remote snapshots are value history.
const KEYFRAME_HISTORY: int = 180
@export var snapshot_buffer: MimicoSnapshotBuffer = MimicoSnapshotBuffer.new()
var manager: GameStateManager
var player_states: Dictionary[String, PlayerStateData] = {}
## Leave empty until actual prediction adapter owns this actor.
var locally_predicted_id: String = ""
var _keys: Dictionary[int, Dictionary] = {}
var _epoch: int = -1
var _last_discrete_tick: Dictionary[String, int] = {}
var _last_sync_version: Dictionary[String, Vector2i] = {}
var _latest_authority_tick: Dictionary[String, int] = {}
var _local_drivers: Dictionary[String, MimicoReplayDriver] = {}
var _prediction_generations: Dictionary[String, int] = {}

## Optional local predictor, separate from the authoritative driver.
@export var host_predictor: MimicoReplayDriver
## On clients, use confirmed collision positions before local prediction.
@export var sync_player_bodies: bool = false

func _ready() -> void:
	set_process(is_active)
	set_physics_process(is_active)

func on_activate_script() -> void:
	_reset_timeline()
	for id: String in manager.player_controllers:
		add_player(id)
	set_process(true)
	set_physics_process(not manager.is_server() or is_instance_valid(host_predictor))

func on_deactivate_script() -> void:
	set_process(false)
	set_physics_process(false)
	for id: String in player_states.keys():
		remove_player(id)
	_reset_timeline()
	locally_predicted_id = ""

func _reset_timeline() -> void:
	for driver: MimicoReplayDriver in _local_drivers.values():
		if is_instance_valid(driver):
			driver.deactivate_script()
	_local_drivers.clear()
	_prediction_generations.clear()
	_keys.clear()
	_last_discrete_tick.clear()
	_last_sync_version.clear()
	_latest_authority_tick.clear()
	_epoch = -1
	snapshot_buffer.reset_values()

func add_player(id: String) -> void:
	if not is_active or player_states.has(id):
		return
	var pc: PlayerController = manager.player_controllers.get(id)
	if not is_instance_valid(pc):
		return
	player_states[id] = pc.presentation_state
	if not manager.is_server() and snapshot_buffer.newest >= 0:
		var latest: Dictionary = snapshot_buffer.frames.get(snapshot_buffer.newest, {})
		if latest.has(id):
			_update_authority(id, latest[id], snapshot_buffer.newest)

func remove_player(id: String) -> void:
	var driver: MimicoReplayDriver = _local_drivers.get(id)
	if is_instance_valid(driver):
		driver.deactivate_script()
	_local_drivers.erase(id)
	_prediction_generations.erase(id)
	if player_states.has(id):
		player_states[id].invalidate()
	player_states.erase(id)
	_last_discrete_tick.erase(id)
	_last_sync_version.erase(id)
	_latest_authority_tick.erase(id)

func _accept_epoch(epoch: int) -> bool:
	if epoch < _epoch:
		return false
	if epoch > _epoch:
		_reset_timeline()
		_epoch = epoch
		for id: String in player_states:
			player_states[id].invalidate()
			var pc: PlayerController = manager.player_controllers.get(id)
			if is_instance_valid(pc) and not manager.is_server():
				pc.authoritative_state.invalidate()
	return true

func receive_keyframe(key: Dictionary) -> bool:
	if not is_active or not _accept_epoch(int(key.get("e", 0))):
		return false
	var tick: int = key.t
	_keys[tick] = key.duplicate(true)
	_add_frame(tick, key.p)
	for old: int in _keys.keys():
		if old < snapshot_buffer.newest - KEYFRAME_HISTORY:
			_keys.erase(old)
	return true

func receive_full(frame: Dictionary) -> void:
	if not is_active or not _accept_epoch(int(frame.get("e", 0))):
		return
	_add_frame(int(frame.t), frame.p)

func receive_deltas(key_tick: int, deltas: Array) -> void:
	if not is_active or not _keys.has(key_tick):
		return
	for delta: Dictionary in deltas:
		if int(delta.get("e", 0)) != _epoch:
			continue
		_add_frame(int(delta.t), GameStateData.apply_delta(_keys[key_tick], delta))

func _add_frame(tick: int, players: Dictionary) -> void:
	if not snapshot_buffer.insert(tick, players):
		return
	for id: String in player_states:
		if players.has(id):
			_update_authority(id, players[id], tick)
		elif tick >= int(_latest_authority_tick.get(id, -1)) and not manager.is_server():
			var pc: PlayerController = manager.player_controllers.get(id)
			if is_instance_valid(pc):
				pc.authoritative_state.invalidate()
				_latest_authority_tick[id] = tick

func _update_authority(id: String, frame: Dictionary, tick: int) -> void:
	if manager.is_server() or tick <= int(_latest_authority_tick.get(id, -1)):
		return
	var pc: PlayerController = manager.player_controllers.get(id)
	if not is_instance_valid(pc):
		return
	_latest_authority_tick[id] = tick
	pc.authoritative_state.read_snapshot(frame)
	if is_instance_valid(pc.input_manager):
		var driver: MimicoReplayDriver = pc.replay_driver
		if not is_instance_valid(driver) or not driver.use_replay_model or not pc.has_prediction_body():
			pc.input_manager.acknowledge_input(int(frame.get("ack", 0)))

func receive_prediction_state(id: String, tick: int, epoch: int, ack: int, generation: int, schema_id: StringName, payload: PackedByteArray) -> void:
	if not is_active or (manager.is_server() and not is_instance_valid(host_predictor)) or not _accept_epoch(epoch):
		return
	var pc: PlayerController = manager.player_controllers.get(id)
	if not is_instance_valid(pc) or not is_instance_valid(pc.input_manager):
		return
	var input: InputManager = pc.input_manager
	var driver: MimicoReplayDriver = host_predictor if manager.is_server() else pc.replay_driver
	if not input.is_host or not input.use_tick_batch_transport or not is_instance_valid(driver) or not driver.use_replay_model:
		return
	if not pc.has_prediction_body():
		return
	if generation < int(_prediction_generations.get(id, -1)):
		return
	if generation != int(_prediction_generations.get(id, -1)):
		driver.deactivate_script()
		_prediction_generations[id] = generation
		_local_drivers[id] = driver
		driver.configure(pc.prediction_body)
		driver.activate_script()
	if driver.queue_authority(tick, ack, schema_id, payload):
		if manager.is_server():
			input.input_history.acknowledge(ack)
		else:
			input.acknowledge_input(ack)

func _physics_process(_delta: float) -> void:
	if not is_active or (manager.is_server() and not is_instance_valid(host_predictor)):
		return
	if sync_player_bodies and not manager.is_server():
		for id: String in manager.player_controllers:
			var pc: PlayerController = manager.player_controllers[id]
			if pc.authoritative_state.valid and is_instance_valid(pc.player_body):
				pc.player_body.global_position = pc.authoritative_state.position
				pc.player_body.global_rotation.y = pc.authoritative_state.yaw
				pc.player_body.force_update_transform()
				if is_instance_valid(pc.player_contact):
					pc.player_contact.force_update_transform()
	for id: String in _local_drivers:
		var driver: MimicoReplayDriver = _local_drivers[id]
		var pc: PlayerController = manager.player_controllers.get(id)
		if not is_instance_valid(pc) or not is_instance_valid(pc.input_manager):
			continue
		if pc.input_manager.is_host:
			driver.predict(pc.input_manager.input_history, 1.0 / float(Engine.physics_ticks_per_second))

func _process(delta: float) -> void:
	play(delta)

func play(delta: float) -> void:
	if not is_active:
		return
	# Legacy hosts without a predictor retain direct rendering.
	if manager.is_server() and not is_instance_valid(host_predictor):
		for id: String in player_states:
			var pc: PlayerController = manager.player_controllers.get(id)
			if is_instance_valid(pc) and pc.authoritative_state.valid:
				pc.presentation_state.copy_transform_from(pc.authoritative_state)
				pc.presentation_state.apply_to_actor(pc)
		return
	if snapshot_buffer.ticks.is_empty():
		return
	snapshot_buffer.advance(delta)
	var pair: Vector2i = snapshot_buffer.bracket()
	var from_frame: Dictionary = snapshot_buffer.frames[pair.x]
	var to_frame: Dictionary = snapshot_buffer.frames[pair.y]
	var seconds: float = float(pair.y - pair.x) / Engine.physics_ticks_per_second
	var weight: float = clampf((snapshot_buffer.render_tick-pair.x)/float(pair.y-pair.x), 0.0, 1.0) if pair.y != pair.x else 0.0
	for id: String in player_states:
		if id == locally_predicted_id:
			continue
		var pc: PlayerController = manager.player_controllers.get(id)
		if not is_instance_valid(pc):
			continue
		var driver: MimicoReplayDriver = _local_drivers.get(id)
		if is_instance_valid(driver) and driver.has_state() and is_instance_valid(pc.input_manager) and pc.input_manager.is_host:
			var visual: PlayerStateData = pc.presentation_state
			visual.begin_update()
			visual.position = driver.interpolated_position(delta)
			visual.velocity = driver.state.velocity
			visual.yaw = driver.state.yaw
			visual.valid = true
			visual.end_update()
			visual.apply_to_actor(pc)
			# Gameplay/HUD data still use server-authoritative snapshots.
			if not manager.is_server() and pc.authoritative_state.valid:
				var version: Vector2i = Vector2i(pc.authoritative_state.generation, pc.authoritative_state.sync_revision)
				if _last_sync_version.get(id, Vector2i(-1, -1)) != version:
					_last_sync_version[id] = version
					pc.player_data.read_from(pc.authoritative_state.get_wire_snapshot())
			continue
		if not from_frame.has(id):
			if player_states[id].valid:
				player_states[id].invalidate()
			continue
		var frame: Dictionary = from_frame[id]
		var data: PlayerStateData = player_states[id]
		if pc.presentation_state != data:
			data = pc.presentation_state
			player_states[id] = data
		if pair.x == pair.y and snapshot_buffer.render_tick > pair.x:
			var extra: float = minf(snapshot_buffer.render_tick-pair.x, snapshot_buffer.max_extrapolation)/Engine.physics_ticks_per_second
			data.extrapolate(frame, extra)
		else:
			data.interpolate(frame, to_frame.get(id, frame), weight, seconds)
		data.apply_to_actor(pc)
		# Discrete signals only when the rendered snapshot changes, not on every frame.
		if not manager.is_server() and int(_last_discrete_tick.get(id, -1)) != pair.x:
			_last_discrete_tick[id] = pair.x
			var version: Vector2i = Vector2i(int(frame.get("generation", 0)), int(frame.get("sr", pair.x)))
			if _last_sync_version.get(id, Vector2i(-1, -1)) != version:
				_last_sync_version[id] = version
				pc.player_data.read_from(frame)
			if is_instance_valid(pc.input_manager) and frame.has("look"):
				pc.input_manager.apply_remote_view(frame.look)
