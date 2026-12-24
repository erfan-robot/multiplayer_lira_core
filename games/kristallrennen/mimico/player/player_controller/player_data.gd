class_name PlayerData
extends MimicoRuntimeResource


# ============================================================
# ENUMS
# ============================================================

enum PlayerCameraMode {
	INACTIVE,
	IDLE,
	INPUT_THIRD_PERSON,
	INPUT_TOP_DOWN,
	MIMICO_TOP_DOWN,
	STAYING,
	IN_MENU
}


# ============================================================
# CONSTANTS
# ============================================================

const CAMERA_STRING_MAP: Dictionary[PlayerCameraMode, String] = {
	PlayerCameraMode.INACTIVE: "inactive",
	PlayerCameraMode.IDLE: "idle",
	PlayerCameraMode.INPUT_THIRD_PERSON: "input_third_person",
	PlayerCameraMode.INPUT_TOP_DOWN: "input_top_down",
	PlayerCameraMode.MIMICO_TOP_DOWN: "mimico_top_down",
	PlayerCameraMode.STAYING: "staying",
	PlayerCameraMode.IN_MENU: "in_menu",
}

# ============================================================
# SIGNALS
# ============================================================

signal on_value_changed(prop: StringName, value: Variant)
signal state_changed(from: String, to: String)
signal team_changed(team: int)
signal is_spectator_changed(is_spectator: bool)
signal spirit_changed(current_spirit: float)
signal show_hud_changed(show_hud: bool)
signal is_flying_changed(is_flying: bool)
signal is_invisible_changed(is_invisible: bool)
signal is_transparent_changed(is_transparent: bool)
signal is_dashing_changed(is_dashing: bool)
signal is_talking_changed(is_talking: bool)
signal is_stunned_changed(is_stunned: bool)
signal is_punching_changed(is_punching: bool)
signal is_blocking_changed(is_blocking: bool)

const SYNC_PROPS: Array[StringName] = [
	&"state", &"team", &"is_spectator", &"current_spirit", &"show_hud",
	&"is_flying", &"is_invisible", &"is_transparent", &"is_dashing",
	&"is_stunned", &"is_punching", &"is_blocking", &"is_talking", &"flags"
]

signal on_gameplay_value_changed(prop: StringName, value: Variant)

signal on_state_changed(from: String, to: String)
signal on_camera_mode_changed(from: PlayerCameraMode, to: PlayerCameraMode)
signal on_camera_changed(from: String, to: String)

var sync_revision: int = 0

## Game-defined conditions such as &"can_punch" or &"silenced".
## Use set_flag so revision and network projection stay in sync.
var flags: Dictionary[StringName, bool] = {}

func set_flag(id: StringName, enabled: bool) -> void:
	if String(id).is_empty() or flags.get(id, false) == enabled:
		return
	if enabled:
		flags[id] = true
	else:
		flags.erase(id)
	_mark_sync_dirty()
	if not _suppress_gameplay_signals:
		if id == &"stunned" or id == &"punching":
			on_gameplay_value_changed.emit(StringName("is_" + String(id)), enabled)
		on_gameplay_value_changed.emit(&"flags", flags.duplicate())

func has_flag(id: StringName) -> bool:
	return flags.get(id, false)

func replace_flags(source: Dictionary) -> void:
	var next: Dictionary[StringName, bool] = {}
	for key: Variant in source:
		if (key is String or key is StringName) and source[key] is bool and source[key]:
			next[StringName(key)] = true
	if flags == next:
		return
	var was_stunned: bool = is_stunned
	var was_punching: bool = is_punching
	flags.assign(next)
	_mark_sync_dirty()
	if not _suppress_gameplay_signals:
		if was_stunned != is_stunned:
			on_gameplay_value_changed.emit(&"is_stunned", is_stunned)
		if was_punching != is_punching:
			on_gameplay_value_changed.emit(&"is_punching", is_punching)
		on_gameplay_value_changed.emit(&"flags", flags.duplicate())


# ============================================================
# CAMERA
# ============================================================

@export var camera_mode: PlayerCameraMode = PlayerCameraMode.IDLE:
	set(value):
		if camera_mode == value:
			return

		var previous: PlayerCameraMode = camera_mode
		camera_mode = value
		mark_dirty()

		on_camera_mode_changed.emit(previous, value)
		on_camera_changed.emit(
			CAMERA_STRING_MAP[previous],
			CAMERA_STRING_MAP[value]
		)


func get_camera_mode_string() -> String:
	return CAMERA_STRING_MAP[camera_mode]


# ============================================================
# MOVEMENT
# ============================================================

@export var velocity: Vector3 = Vector3.ZERO:
	set(value):
		if velocity != value:
			velocity = value
			mark_dirty()
@export var velocity_y: float = 0.0:
	set(value):
		if velocity_y != value:
			velocity_y = value
			mark_dirty()
@export var is_on_floor: bool = true:
	set(value):
		if is_on_floor != value:
			is_on_floor = value
			mark_dirty()


# ============================================================
# ACTIONS
# ============================================================

@export var is_dashing: bool = false:
	set(value):
		if is_dashing != value:
			is_dashing = value
			_mark_sync_dirty()
			if not _suppress_gameplay_signals:
				on_gameplay_value_changed.emit(&"is_dashing", value)
var is_punching: bool:
	get:
		return has_flag(&"punching")
	set(value):
		set_flag(&"punching", value)

@export var is_blocking: bool = false:
	set(value):
		if is_blocking != value:
			is_blocking = value
			_mark_sync_dirty()
			if not _suppress_gameplay_signals:
				on_gameplay_value_changed.emit(&"is_blocking", value)
var is_stunned: bool:
	get:
		return has_flag(&"stunned")
	set(value):
		set_flag(&"stunned", value)

@export var is_flying: bool = false:
	set(value):
		if is_flying != value:
			is_flying = value
			_mark_sync_dirty()
			if not _suppress_gameplay_signals:
				on_gameplay_value_changed.emit(&"is_flying", value)


# ============================================================
# CHARACTER STATE
# ============================================================

@export_enum(
	"idle", "walk", "run", "punching", "stunned",
	"taunt", "hide", "flying", "jump", "fall"
)
var state: String = "idle":
	set(value):
		if state == value:
			return

		var previous: String = state
		begin_update()
		pre_state = previous
		state = value
		_mark_sync_dirty()
		end_update()
		if not _suppress_gameplay_signals:
			on_state_changed.emit(previous, value)
			on_gameplay_value_changed.emit(&"state", value)


@export_enum(
	"idle", "walk", "run", "punching", "stunned",
	"taunt", "hide", "flying", "jump", "fall"
)
var pre_state: String = "idle":
	set(value):
		if pre_state != value:
			pre_state = value
			mark_dirty()

@export_enum("move", "in_air")
var selector: String = "move":
	set(value):
		if selector != value:
			selector = value
			mark_dirty()


# ============================================================
# ACTION VELOCITIES
# ============================================================

@export var punch_velocity: Vector3 = Vector3.ZERO:
	set(value):
		if punch_velocity != value:
			punch_velocity = value
			mark_dirty()
@export var stun_velocity: Vector3 = Vector3.ZERO:
	set(value):
		if stun_velocity != value:
			stun_velocity = value
			mark_dirty()


# ============================================================
# HELPERS
# ============================================================

func is_state(check: String) -> bool:
	return state == check


func is_camera_mode(check: PlayerCameraMode) -> bool:
	return camera_mode == check


func reset_velocities() -> void:
	begin_update()
	velocity = Vector3.ZERO
	velocity_y = 0.0
	punch_velocity = Vector3.ZERO
	stun_velocity = Vector3.ZERO
	end_update()


func reset_actions() -> void:
	begin_update()
	is_dashing = false
	is_punching = false
	is_blocking = false
	is_stunned = false
	is_flying = false
	end_update()


# Camera mode stays presentation-local and is deliberately excluded from rollback.
const SIMULATION_FIELDS: Array[StringName] = [
	&"velocity", &"velocity_y", &"is_on_floor", &"is_dashing", &"is_punching",
	&"is_blocking", &"is_stunned", &"is_flying", &"state", &"pre_state", &"selector",
	&"punch_velocity", &"stun_velocity", &"flags"
]
var _suppress_gameplay_signals: bool = false

func capture_simulation_state() -> Dictionary:
	var result: Dictionary = {}
	for field: StringName in SIMULATION_FIELDS:
		result[field] = flags.duplicate() if field == &"flags" else get(field)
	return result

func restore_simulation_state(source: Dictionary, notify_gameplay: bool = false) -> void:
	var previous_suppression: bool = _suppress_gameplay_signals
	_suppress_gameplay_signals = not notify_gameplay
	begin_update()
	for field: StringName in SIMULATION_FIELDS:
		if source.has(field):
			if field == &"flags" and source[field] is Dictionary:
				replace_flags(source[field])
			elif field != &"flags":
				set(field, source[field])
	end_update()
	_suppress_gameplay_signals = previous_suppression


# Network fields and cached snapshots
func _init() -> void:
	super._init()
	on_state_changed.connect(state_changed.emit)
	on_gameplay_value_changed.connect(_notify_change)

func _notify_change(prop: StringName, value: Variant) -> void:
	match prop:
		&"is_dashing": is_dashing_changed.emit(bool(value))
		&"is_punching": is_punching_changed.emit(bool(value))
		&"is_blocking": is_blocking_changed.emit(bool(value))
		&"is_stunned": is_stunned_changed.emit(bool(value))
		&"is_flying": is_flying_changed.emit(bool(value))
	on_value_changed.emit(prop, value)

@export var team: int = 1:
	set(value):
		if team != value:
			team = value
			_publish(&"team", value, team_changed)

@export var is_spectator: bool = false:
	set(value):
		if is_spectator != value:
			is_spectator = value
			_publish(&"is_spectator", value, is_spectator_changed)

@export var current_spirit: float = 0.0:
	set(value):
		if current_spirit != value:
			current_spirit = value
			_publish(&"current_spirit", value, spirit_changed)

@export var show_hud: bool = false:
	set(value):
		if show_hud != value:
			show_hud = value
			_publish(&"show_hud", value, show_hud_changed)

@export var is_invisible: bool = true:
	set(value):
		if is_invisible != value:
			is_invisible = value
			_publish(&"is_invisible", value, is_invisible_changed)

@export var is_transparent: bool = false:
	set(value):
		if is_transparent != value:
			is_transparent = value
			_publish(&"is_transparent", value, is_transparent_changed)

@export var is_talking: bool = false:
	set(value):
		if is_talking != value:
			is_talking = value
			_publish(&"is_talking", value, is_talking_changed)


var _cache_valid: bool = false
var _snapshot_cache: Dictionary = {}

func _mark_sync_dirty() -> void:
	sync_revision += 1
	_cache_valid = false
	mark_dirty()

func _publish(prop: StringName, value: Variant, changed_signal: Signal) -> void:
	_mark_sync_dirty()
	changed_signal.emit(value)
	on_value_changed.emit(prop, value)

func get_snapshot() -> Dictionary:
	if not _cache_valid:
		var result: Dictionary = {}
		for prop: StringName in SYNC_PROPS:
			result[String(prop)] = flags.duplicate() if prop == &"flags" else get(prop)
		result.flags.make_read_only()
		result.make_read_only()
		_snapshot_cache = result
		_cache_valid = true
	return _snapshot_cache

func write_to(target: Dictionary) -> void:
	target.merge(get_snapshot(), true)

func read_from(source: Dictionary) -> void:
	begin_update()
	for prop: StringName in SYNC_PROPS:
		if not source.has(String(prop)):
			continue
		if prop == &"flags":
			if source[String(prop)] is Dictionary:
				replace_flags(source[String(prop)])
		else:
			set(prop, source[String(prop)])
	end_update()
