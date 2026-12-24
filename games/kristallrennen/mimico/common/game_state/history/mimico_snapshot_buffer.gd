class_name MimicoSnapshotBuffer
extends MimicoRuntimeResource
## Native decoded snapshots; Lira owns the ordered index and adaptive clock.
const Core = preload("res://mimico/portable/generated/modules.gd")

@export var frames: Dictionary[int, Dictionary] = {}
@export var ticks: Array[int] = []
@export var newest: int = -1
@export var render_tick: float = -1.0
@export var delay_ticks: float = 6.0
@export var minimum_delay: float = 6.0
@export var maximum_delay: float = 18.0
@export var jitter_ticks: float = 0.0
@export var max_frames: int = 90
@export var max_extrapolation: float = 2.0
var _timeline = Core.SnapshotTimeline.new()
var _clock = Core.AdaptiveSnapshotClock.new()

func _sync_settings() -> void:
	_timeline.capacity = max_frames
	_clock.minimum_delay = minimum_delay
	_clock.maximum_delay = maximum_delay
	_clock.max_extrapolation = max_extrapolation

func _sync_clock() -> void:
	newest = int(_clock.newest)
	render_tick = _clock.render_tick
	delay_ticks = _clock.delay_ticks
	jitter_ticks = _clock.jitter_ticks

func insert(tick: int, players: Dictionary, now_msec: int = -1) -> bool:
	# Session-specific stale-window check remains native in this version.
	if newest >= 0 and tick < newest - max_frames * 4:
		return false
	if now_msec < 0:
		now_msec = Time.get_ticks_msec()
	if tick > newest and now_msec < _clock.arrival_ms:
		return false
	_sync_settings()
	if _timeline.insert_tick(tick) == 0:
		return false
	_clock.observe(float(tick), float(now_msec), float(Engine.physics_ticks_per_second))
	_sync_clock()
	frames[tick] = players # decoded packet owns the dictionary; never mutate it.
	ticks.assign(_timeline.ticks)
	for stored_tick: int in frames.keys():
		if not _timeline.ticks.has(stored_tick):
			frames.erase(stored_tick)
	mark_dirty()
	return true

func advance(delta: float) -> void:
	if ticks.is_empty():
		return
	_sync_settings()
	_clock.advance(float(Time.get_ticks_msec()), delta, float(Engine.physics_ticks_per_second), 1.0 - exp(-2.0 * delta))
	_sync_clock()
	# Delay/render clock are diagnostics; no Resource.changed event for every rendered frame.

func bracket() -> Vector2i:
	# The generated API returns only tick IDs. Encode whether the original
	# timestamp is exact or between ticks without rounding it to a boundary.
	var whole: int = floori(render_tick)
	var request_milli: int = whole * 1000 + (0 if render_tick == float(whole) else 500)
	var pair: Array[int] = _timeline.bracket(request_milli)
	return Vector2i(-1, -1) if pair.is_empty() else Vector2i(pair[0], pair[1])

func reset_values() -> void:
	frames.clear()
	ticks.clear()
	_timeline = Core.SnapshotTimeline.new()
	_clock = Core.AdaptiveSnapshotClock.new()
	_sync_settings()
	_clock.delay_ticks = minimum_delay
	_sync_clock()
	mark_dirty()
