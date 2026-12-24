class_name MimicoReplayDriver
extends ControlledScript
## Owns one stable simulation state. No RPC, no automatic physics ticking.
## Authority calls step_authority; prediction calls predict through the existing manager.
const Core = preload("res://mimico/portable/generated/modules.gd")

@export var use_replay_model: bool = false
@export var model: MimicoSimulationModel = MimicoMovementModel.new()
@export var state: MimicoSimulationState = MimicoSimulationState.new()
@export var correction_speed: float = 15.0
@export var hard_snap_distance: float = 4.0
@export var last_ack: int = 0
@export var last_predicted: int = 0
@export var replayed_frames: int = 0
@export var error_distance: float = 0.0

var _world: MimicoMotionQuery
var _command: ControllerInput = ControllerInput.new()
var last_replay_count: int = 0
var correction_count: int = 0
var _pending_payload: PackedByteArray = PackedByteArray()
var _pending_tick: int = -1
var _pending_ack: int = 0
var _core = Core.ReplayCoordinator.new()
var _reported_history_gap: bool = false
var _initialized: bool = false
var _render_step: Vector3 = Vector3.ZERO
var _visual_offset: Vector3 = Vector3.ZERO
var _body: CharacterBody3D

func _ready() -> void:
	if not state.resource_local_to_scene:
		state = state.duplicate(true) as MimicoSimulationState

## Pass the body for this role. The optional second argument supports older callers.
func configure(body: CharacterBody3D, motion_body: CharacterBody3D = null) -> void:
	_body = motion_body if is_instance_valid(motion_body) else body
	var physics: MimicoCharacterBodyMotionQuery = MimicoCharacterBodyMotionQuery.new()
	physics.body = _body
	_world = physics

func on_activate_script() -> void:
	if not is_instance_valid(_world):
		push_error("Configure the replay driver before activation")
		deactivate_script()
		return
	_render_step = Vector3.ZERO
	_initialized = false
	_pending_payload.clear()
	_pending_tick = -1
	_core.reset_values()
	_reported_history_gap = false
	last_ack = 0
	last_predicted = 0
	last_replay_count = 0
	correction_count = 0
	error_distance = 0.0
	replayed_frames = 0
	_pending_ack = 0
	_visual_offset = Vector3.ZERO

func on_deactivate_script() -> void:
	_render_step = Vector3.ZERO
	_initialized = false
	_pending_payload.clear()
	_pending_tick = -1
	_visual_offset = Vector3.ZERO

func initialize_authority() -> void:
	if not is_instance_valid(_body):
		return
	state.reset_at(_body.global_position, _body.global_rotation.y)
	_initialized = true

func step_authority(input: ControllerInput, dt: float) -> void:
	if not is_active or not _initialized:
		return
	_step(input, dt)

func _step(input: ControllerInput, dt: float) -> void:
	state.begin_update()
	model.step(state, input, dt, _world)
	state.end_update()

func queue_authority(tick: int, ack: int, schema_id: StringName, payload: PackedByteArray) -> bool:
	if not is_active or schema_id != model.schema() or _core.can_accept_snapshot(tick, ack) == 0 or tick <= _pending_tick or ack < _pending_ack or not state.can_restore(payload):
		return false
	_pending_tick = tick
	_pending_ack = ack
	_pending_payload = payload
	return true

## Called in physics, never from an RPC callback.
## Replay only unacknowledged commands; new inputs are applied exactly once.
func predict(history: MimicoInputHistory, dt: float) -> void:
	if not is_active:
		return
	var had_state: bool = _initialized
	var matched_position: Vector3 = state.position
	var old_position: Vector3 = state.position
	var correcting: bool = false
	state.begin_update()
	_command.begin_update()
	replayed_frames = 0
	if _pending_tick >= 0:
		# If history was evicted, a server snapshot alone cannot reconstruct it.
		# Keep the current prediction until a later snapshot covers the dropped IDs.
		var gap: bool = history.needs_resync(_pending_ack)
		if gap and not _reported_history_gap:
			push_warning("Mimico: replay paused until authority ACK covers evicted input history")
			_reported_history_gap = true
		var accepted: bool = not gap and state.restore(_pending_payload)
		if accepted and _core.commit_snapshot(_pending_tick, _pending_ack) == 1:
			_reported_history_gap = false
			correcting = true
			_initialized = true
			last_ack = _core.last_ack
			last_predicted = _core.last_predicted
			matched_position = state.position
		_pending_payload.clear()
		_pending_tick = -1
	if _initialized and not _reported_history_gap:
		# The generated planner returns IDs. Godot retains the input payload and
		# performs every move_and_slide through the existing native model/query.
		var plan: Array[int] = _core.plan_steps(history.pending_sequences())
		var plan_index: int = 0
		for frame: Array in history.pending:
			if plan_index >= plan.size():
				break
			var sequence: int = int(frame[0])
			if sequence != plan[plan_index]:
				continue
			_command.apply_tick(frame, state.pressed)
			model.step(state, _command, dt, _world)
			_core.complete_step(sequence)
			plan_index += 1
			last_predicted = _core.last_predicted
			if correcting and _core.is_replay(sequence) == 1:
				matched_position = state.position
			if correcting:
				replayed_frames += 1
	_command.end_update()
	state.end_update()
	# Interpolate only the new movement, excluding rollback displacement.
	_render_step = state.position - (matched_position if correcting else old_position) if had_state else Vector3.ZERO
	if _render_step.length_squared() > hard_snap_distance * hard_snap_distance:
		_render_step = Vector3.ZERO
	if correcting:
		# Only smooth the correction at the previous prediction frontier.
		# Newly sampled movement must remain visible immediately.
		last_replay_count = replayed_frames
		correction_count += 1
		var correction: Vector3 = old_position - matched_position if had_state else Vector3.ZERO
		error_distance = correction.length()
		_visual_offset = _visual_offset + correction if error_distance <= hard_snap_distance else Vector3.ZERO
		if _visual_offset.length() > hard_snap_distance:
			_visual_offset = Vector3.ZERO

func has_state() -> bool:
	return is_active and _initialized

func visual_position(delta: float) -> Vector3:
	_visual_offset *= exp(-correction_speed * maxf(0.0, delta))
	return state.position + _visual_offset

func interpolated_position(delta: float) -> Vector3:
	return visual_position(delta) - _render_step * (1.0 - Engine.get_physics_interpolation_fraction())

func capture() -> PackedByteArray:
	return state.capture()
