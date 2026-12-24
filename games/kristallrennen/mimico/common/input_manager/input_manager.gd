class_name InputManager extends ControlledScript
## Input owner != server. One long-lived ControllerInput per instance.
signal controller_input_host_changed(controller_input: ControllerInput)
signal controller_input_remote_changed(controller_input: ControllerInput)
signal controller_input_changed(controller_input: ControllerInput)
signal controller_input_data_changed(input_manager: InputManager, data: Dictionary)
signal toggle_menu(is_menu_open: bool)
signal input_process(delta: float)
signal button_just_pressed(input_manager: InputManager, button_index: int)
signal button_just_released(input_manager: InputManager, button_index: int)
signal tick_sampled(controller_input: ControllerInput)

@export var direction_actions: Array[String] = ["move_left", "move_right", "move_up", "move_down"]
@export var lookup_direction_actions: Array[String] = ["lookup_left", "lookup_right", "lookup_up", "lookup_down"]
@export var digital_direction_actions: Array[String] = ["d_left", "d_right", "d_up", "d_down"]
@export var button_actions: Array[String] = ["A", "B", "X", "Y", "LB", "RB", "option_button"]
@export var force_actions: Array[String] = ["force_left", "force_right"]
@export var menu_button_action: String = "start_button"

@export var player_id: int = 1
@export var is_host: bool = false
@export var is_remote: bool = false
@export var is_local: bool = false
@export var enable_lookup_direction: bool = false
@export var enable_digital_direction: bool = false
@export var enable_forces: bool = false
@export var has_input_process: bool = false
@export var active: bool = true
## Opt in only after checking owner authority and matching RPC paths on all peers.
@export var use_tick_batch_transport: bool = false
@export_range(1, 4) var input_send_every_ticks: int = 2

@export var controller_input: ControllerInput = ControllerInput.new()
@export var input_history: MimicoInputHistory = MimicoInputHistory.new()
@export var input_queue: MimicoInputQueue = MimicoInputQueue.new()
var lookup_direction_vector: Vector3 = Vector3.FORWARD

const HEARTBEAT_TICKS: int = 120
const MAX_LEGACY_QUEUE: int = 32
var _tick: int = 0
var _send_counter: int = 0
var _queue: Array[Array] = []
var _last_received_tick: int = -1
var _last_received_msec: int = -1
var _rate_tokens: float = 24.0
var _rate_time: int = 0

func _ready() -> void:
	process_physics_priority = -100
	if not controller_input.resource_local_to_scene:
		controller_input = controller_input.duplicate(true) as ControllerInput
	if not input_history.resource_local_to_scene:
		input_history = input_history.duplicate(true) as MimicoInputHistory
	if not input_queue.resource_local_to_scene:
		input_queue = input_queue.duplicate(true) as MimicoInputQueue
	_tick = controller_input.tick
	set_physics_process(false)
	if is_host:
		is_remote = false
		is_local = false
	if is_host or is_remote or is_local or is_active:
		if not is_active:
			activate_script()
		_configure_role()

## Local input owner on either a client or the simulation peer.
func make_owner() -> void:
	_change_role(true, false, false)

## Compatibility for earlier scenes.
func make_host() -> void:
	make_owner()

func make_local() -> void:
	_change_role(false, false, true)

func make_remote() -> void:
	_change_role(false, true, false)

func _change_role(owner: bool, remote: bool, local: bool) -> void:
	if is_host == owner and is_remote == remote and is_local == local and is_active:
		return
	is_host = owner
	is_remote = remote
	is_local = local
	if not is_node_ready():
		return
	if is_active:
		_configure_role()
	else:
		activate_script()

func on_activate_script() -> void:
	if is_node_ready():
		_configure_role()

func _configure_role() -> void:
	# In batch mode remote spectators receive a presentation look vector only.
	var consume_remote: bool = is_remote and (not use_tick_batch_transport or _owns_simulation())
	set_physics_process(is_host or is_local or consume_remote)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		active = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		active = false

func on_deactivate_script() -> void:
	set_physics_process(false)
	# Prevent local sticky input without replacing the Resource.
	controller_input.reset_values(_tick if is_host or is_local else controller_input.tick)

func deactivate() -> void:
	deactivate_script()
	is_host = false
	is_remote = false
	is_local = false
	_reset_buffers()
	controller_input.reset_values()
	_tick = 0

func _reset_buffers() -> void:
	_handoff_inputs.clear()
	input_history.reset_values()
	input_queue.reset_values()
	_queue.clear()
	_last_received_tick = -1
	_last_received_msec = -1
	_rate_tokens = 24.0
	_send_counter = 0
	_rate_time = Time.get_ticks_msec()

func is_action_pressed(action: int) -> bool:
	return controller_input.is_button_pressed(action)

func is_action_just_pressed(action: int) -> bool:
	return controller_input.is_button_just_pressed(action)

func is_action_held(action: int) -> bool:
	return controller_input.is_button_pressed(action)

func is_action_holded(action: int) -> bool:
	return is_action_held(action)


var _simulation_peer: int = 1

var _transfer_generation: int = 0

func set_simulation_peer(peer_id: int, generation: int = 0) -> void:
	_transfer_generation = generation
	if peer_id == _simulation_peer:
		return
	_simulation_peer = peer_id
	if is_active and is_node_ready():
		_configure_role()

# The promoted owner already sampled these commands while it was a client.
var _handoff_inputs: Array[Array] = []

func resume_from_checkpoint(ack: int, command: Array) -> void:
	_handoff_inputs.clear()
	input_queue.resume_from_checkpoint(command)
	controller_input.apply_array(command)
	if is_host:
		input_history.acknowledge(ack)
		_tick = maxi(_tick, ack)
		if _owns_simulation():
			_handoff_inputs.assign(input_history.pending)

func _owns_simulation() -> bool:
	return multiplayer.get_unique_id() == _simulation_peer

func _has_network() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

func _physics_process(delta: float) -> void:
	if not is_active:
		return
	if not _handoff_inputs.is_empty():
		controller_input.apply_tick(_handoff_inputs.pop_front(), controller_input.pressed)
		return
	var before_revision: int = controller_input.revision
	var old_pressed: int = controller_input.pressed
	controller_input.begin_update()
	controller_input.previous_pressed = old_pressed
	if is_remote:
		_consume_remote()
	else:
		var waiting_for_ack: bool = use_tick_batch_transport and is_host and _has_network() and not _owns_simulation() and input_history.pending.size() >= MimicoInputFrames.MAX_PENDING
		# Do not grow the unacknowledged input window indefinitely.
		if not waiting_for_ack:
			_tick += 1
		if has_input_process:
			input_process.emit(delta)
		elif active:
			_read_devices()
		else:
			_release_all()
		controller_input.tick = _tick
	controller_input.end_update()
	var changed: bool = before_revision != controller_input.revision
	if changed:
		_emit_changes(old_pressed)
		if is_remote:
			controller_input_remote_changed.emit(controller_input)
		else:
			controller_input_host_changed.emit(controller_input)
	tick_sampled.emit(controller_input)
	if is_host and _has_network():
		_send_owned_input(changed, old_pressed != controller_input.pressed)

func _send_owned_input(changed: bool, button_edge: bool) -> void:
	if use_tick_batch_transport:
		if _owns_simulation() or not multiplayer.get_peers().has(_simulation_peer):
			return
		if input_history.pending.is_empty() or int(input_history.pending[-1][0]) < _tick:
			input_history.append_frame(controller_input.to_array())
		_send_counter += 1
		if button_edge or _send_counter % maxi(1, input_send_every_ticks) == 0:
			_receive_tick_batch.rpc_id(_simulation_peer, _transfer_generation, input_history.packed_batch())
	elif changed or _tick % HEARTBEAT_TICKS == 0:
		_receive_input.rpc(controller_input.to_array())

func _read_devices() -> void:
	controller_input.direction = Input.get_vector(direction_actions[0], direction_actions[1], direction_actions[2], direction_actions[3])
	var mask: int = 0
	for i: int in mini(button_actions.size(), 32):
		if Input.is_action_pressed(button_actions[i]):
			mask |= 1 << i
	controller_input.pressed = mask
	if enable_lookup_direction:
		controller_input.lookup_direction = Input.get_vector(lookup_direction_actions[0], lookup_direction_actions[1], lookup_direction_actions[2], lookup_direction_actions[3])
	# Always capture the camera-relative direction in the command, even without stick input.
	controller_input.lookup_direction_vector = lookup_direction_vector
	if enable_digital_direction:
		controller_input.digital_direction = Input.get_vector(digital_direction_actions[0], digital_direction_actions[1], digital_direction_actions[2], digital_direction_actions[3])
	if enable_forces:
		controller_input.force_left = Input.get_action_strength(force_actions[0])
		controller_input.force_right = Input.get_action_strength(force_actions[1])
	if Input.is_action_just_pressed(menu_button_action):
		controller_input.in_menu = not controller_input.in_menu
		toggle_menu.emit(controller_input.in_menu)

func _release_all() -> void:
	controller_input.direction = Vector2.ZERO
	controller_input.lookup_direction = Vector2.ZERO
	controller_input.digital_direction = Vector2.ZERO
	controller_input.force_left = 0.0
	controller_input.force_right = 0.0
	controller_input.pressed = 0

func _permit_packet() -> bool:
	var now: int = Time.get_ticks_msec()
	var elapsed: int = maxi(0, now - _rate_time)
	_rate_time = now
	_rate_tokens = minf(24.0, _rate_tokens + float(elapsed) * Engine.physics_ticks_per_second * 2.0 / 1000.0)
	if _rate_tokens < 1:
		return false
	_rate_tokens -= 1
	return true

@rpc("authority", "call_remote", "reliable")
func _receive_input(data: Array) -> void:
	if not is_active or not is_remote or use_tick_batch_transport or not _permit_packet():
		return
	var validated: Array = MimicoInputFrames.validate(data)
	if validated.is_empty() or int(validated[0]) <= _last_received_tick:
		return
	_last_received_tick = validated[0]
	_last_received_msec = Time.get_ticks_msec()
	if _queue.size() >= MAX_LEGACY_QUEUE:
		_queue.pop_front()
	_queue.append(validated)

@rpc("authority", "call_remote", "unreliable", 1)
func _receive_tick_batch(generation: int, payload: PackedByteArray) -> void:
	if generation != _transfer_generation:
		return
	if not is_active or not is_remote or not use_tick_batch_transport or not _owns_simulation():
		return
	if multiplayer.get_remote_sender_id() != get_multiplayer_authority() or not _permit_packet():
		return
	var batch: Array[Array] = MimicoInputCodec.decode_batch(payload)
	if not batch.is_empty():
		input_queue.submit(batch)

func _consume_remote() -> void:
	if use_tick_batch_transport:
		if _owns_simulation():
			controller_input.apply_array(input_queue.consume())
	else:
		if not _queue.is_empty():
			controller_input.apply_array(_queue.pop_front()) # one stand per physics tick
		elif _last_received_msec >= 0 and Time.get_ticks_msec() - _last_received_msec > 3000:
			_release_all()
	lookup_direction_vector = controller_input.lookup_direction_vector

## Only the authority's consumed sequence is acknowledged, never a merely received packet.
func get_consumed_tick() -> int:
	return input_queue.ack if use_tick_batch_transport and is_remote else controller_input.tick

func acknowledge_input(sequence: int) -> void:
	if not use_tick_batch_transport or not is_host or _owns_simulation():
		return
	input_history.acknowledge(sequence)
	_tick = maxi(_tick, sequence)

func get_replay_frames() -> Array:
	return input_history.pending.duplicate(true)

## Remote visual look only. Does not generate gameplay button events.
func apply_remote_view(direction: Vector3) -> void:
	if not is_active or not is_remote or not use_tick_batch_transport or _owns_simulation():
		return
	var before: int = controller_input.revision
	controller_input.lookup_direction_vector = direction
	lookup_direction_vector = direction
	if before != controller_input.revision:
		controller_input_changed.emit(controller_input)
		controller_input_remote_changed.emit(controller_input)

func _emit_changes(old_pressed: int) -> void:
	var changed_bits: int = old_pressed ^ controller_input.pressed
	if changed_bits != 0:
		for i: int in mini(button_actions.size(), 32):
			if (changed_bits & (1 << i)) == 0:
				continue
			if controller_input.is_button_pressed(i):
				button_just_pressed.emit(self, i)
			else:
				button_just_released.emit(self, i)
	if controller_input_data_changed.has_connections():
		controller_input_data_changed.emit(self, controller_input.get_data())
	controller_input_changed.emit(controller_input)

@rpc("authority", "call_remote", "reliable")
func reset() -> void:
	# Session/ownership reset must be coordinated on all peers.
	_tick = 0
	_reset_buffers()
	controller_input.reset_values()
	controller_input_remote_changed.emit(controller_input)
	controller_input_changed.emit(controller_input)
