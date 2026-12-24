class_name PlayerStateData
extends MimicoRuntimeResource
## Long-lived authoritative or presentation state. Never reuse this Resource as a historical frame.
const TELEPORT_DISTANCE: float = 5.0
const TURN_SPEED: float = 12.0
@export var position: Vector3 = Vector3.ZERO:
	set(value):
		if position != value:
			position = value
			_wire_dirty = true
			mark_dirty()
@export var velocity: Vector3 = Vector3.ZERO:
	set(value):
		if velocity != value:
			velocity = value
			_wire_dirty = true
			mark_dirty()
@export var yaw: float = 0.0:
	set(value):
		if yaw != value:
			yaw = value
			_wire_dirty = true
			mark_dirty()
@export var state: StringName = &"":
	set(value):
		if state != value:
			state = value
			_wire_dirty = true
			mark_dirty()
@export var input_ack: int = 0:
	set(value):
		if input_ack != value:
			input_ack = value
			_wire_dirty = true
			mark_dirty()
@export var lookup_direction: Vector3 = Vector3.FORWARD:
	set(value):
		if lookup_direction != value:
			lookup_direction = value
			_wire_dirty = true
			mark_dirty()
@export var generation: int = 0:
	set(value):
		if generation != value:
			generation = value
			_wire_dirty = true
			mark_dirty()
@export var teleport_id: int = 0:
	set(value):
		if teleport_id != value:
			teleport_id = value
			_wire_dirty = true
			mark_dirty()
@export var sync_revision: int = -1:
	set(value):
		if sync_revision != value:
			sync_revision = value
			_wire_dirty = true
			mark_dirty()
@export var valid: bool = false:
	set(value):
		if valid != value:
			valid = value
			_wire_dirty = true
			mark_dirty()

var _wire_dirty: bool = true
var _wire_cache: Dictionary = {}
var _sync_snapshot: Dictionary = {}
var _sync_source: PlayerData
var _sync_revision: int = -1

## Authority: read the completed physics tick, after all players have stepped.
func read_from(pc: PlayerController) -> void:
	begin_update()
	var next_position: Vector3 = pc.player_body.global_position
	if valid and position.distance_squared_to(next_position) > TELEPORT_DISTANCE * TELEPORT_DISTANCE:
		teleport_id += 1
	position = next_position
	velocity = pc.player_body.velocity
	yaw = pc.player_body.global_rotation.y
	state = StringName(pc.player_data.state)
	if is_instance_valid(pc.input_manager):
		input_ack = pc.input_manager.get_consumed_tick()
		lookup_direction = pc.input_manager.controller_input.lookup_direction_vector
	valid = true
	# Use the PlayerData's own cached projection; no get(property) loop per physics tick.
	var sync: PlayerData = pc.player_data
	if _sync_source != sync or _sync_revision != sync.sync_revision:
		_sync_source = sync
		_sync_revision = sync.sync_revision
		sync_revision = sync.sync_revision
		_sync_snapshot = sync.get_snapshot()
		_wire_dirty = true
		mark_dirty()
	end_update()

## Latest received authoritative frame on a client (in place).
func read_snapshot(frame: Dictionary) -> void:
	begin_update()
	var old_sync_version: Vector2i = Vector2i(generation, sync_revision)
	_assign_snapshot_fields(frame)
	if not frame.has("sr") or old_sync_version != Vector2i(generation, sync_revision) or _sync_snapshot.is_empty():
		var sync_values: Dictionary = {}
		for prop: StringName in PlayerData.SYNC_PROPS:
			var key: String = String(prop)
			if frame.has(key):
				sync_values[key] = frame[key]
		if _sync_snapshot != sync_values:
			sync_values.make_read_only()
			_sync_snapshot = sync_values
			_wire_dirty = true
			mark_dirty()
	valid = true
	end_update()

func _assign_snapshot_fields(frame: Dictionary) -> void:
	position = frame.get("pos", position)
	velocity = frame.get("vel", velocity)
	yaw = frame.get("yaw", yaw)
	_assign_discrete(frame)

func _assign_discrete(frame: Dictionary) -> void:
	state = StringName(frame.get("state", state))
	input_ack = int(frame.get("ack", input_ack))
	lookup_direction = frame.get("look", lookup_direction)
	generation = int(frame.get("generation", generation))
	teleport_id = int(frame.get("teleport", teleport_id))
	sync_revision = int(frame.get("sr", sync_revision))

func invalidate() -> void:
	begin_update()
	valid = false
	_sync_source = null
	_sync_revision = -1
	sync_revision = -1
	_sync_snapshot = {}
	_wire_dirty = true
	mark_dirty()
	end_update()

## Explicit teleport for small discontinuities which distance detection can't see.
func mark_teleport() -> void:
	teleport_id += 1

func get_wire_snapshot() -> Dictionary:
	if _wire_dirty:
		var frame: Dictionary = _sync_snapshot.duplicate()
		frame.merge({"pos": position, "vel": velocity, "yaw": yaw, "state": String(state),
			"ack": input_ack, "look": lookup_direction, "generation": generation, "teleport": teleport_id, "sr": sync_revision}, true)
		frame.make_read_only()
		_wire_cache = frame
		_wire_dirty = false
	return _wire_cache

## Legacy method returns an editable copy, not the cached snapshot.
func to_dict() -> Dictionary:
	return get_wire_snapshot().duplicate(true)

func interpolate(from: Dictionary, to: Dictionary, weight: float, step_seconds: float) -> void:
	begin_update()
	var p0: Vector3 = from.pos
	var p1: Vector3 = to.pos
	var teleport: bool = from.get("generation", 0) != to.get("generation", 0) \
		or from.get("teleport", 0) != to.get("teleport", 0) or p0.distance_squared_to(p1) > TELEPORT_DISTANCE * TELEPORT_DISTANCE
	var discrete: Dictionary = to if weight >= 1.0 else from
	_assign_discrete(discrete)
	if teleport:
		position = discrete.pos
		velocity = discrete.vel
		yaw = discrete.yaw
	else:
		var t: float = clampf(weight, 0.0, 1.0)
		var t2: float = t * t
		var t3: float = t2 * t
		var v0: Vector3 = from.vel
		var v1: Vector3 = to.vel
		var linear: Vector3 = p0.lerp(p1, t)
		var hermite: Vector3 = (2.0*t3-3.0*t2+1.0)*p0 + (t3-2.0*t2+t)*step_seconds*v0 \
			+ (-2.0*t3+3.0*t2)*p1 + (t3-t2)*step_seconds*v1
		position = linear + (hermite-linear).limit_length(maxf(0.05, p0.distance_to(p1)*0.25))
		velocity = v0.lerp(v1, t)
		yaw = lerp_angle(float(from.yaw), float(to.yaw), t)
	valid = true
	end_update()

func extrapolate(frame: Dictionary, seconds: float) -> void:
	begin_update()
	_assign_discrete(frame)
	position = Vector3(frame.pos) + Vector3(frame.vel) * seconds
	velocity = frame.vel
	yaw = frame.yaw
	valid = true
	end_update()

func copy_transform_from(source: PlayerStateData) -> void:
	begin_update()
	position = source.position
	velocity = source.velocity
	yaw = source.yaw
	state = source.state
	input_ack = source.input_ack
	lookup_direction = source.lookup_direction
	generation = source.generation
	teleport_id = source.teleport_id
	sync_revision = source.sync_revision
	valid = source.valid
	end_update()

func apply_to_actor(pc: PlayerController) -> void:
	if not valid or not is_instance_valid(pc.player_actor):
		return
	if pc.player_actor.global_position != position:
		pc.player_actor.global_position = position
	# Yaw has already been interpolated; do not introduce a second filter/teleport smear.
	if not is_equal_approx(pc.player_actor.global_rotation.y, yaw):
		pc.player_actor.global_rotation.y = yaw
