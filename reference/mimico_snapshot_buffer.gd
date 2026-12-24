class_name MimicoSnapshotBuffer
extends MimicoRuntimeResource
## Sorted once on packet arrival, not on each render frame.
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
var _arrival_msec: int = -1

func insert(tick: int, players: Dictionary, now_msec: int = -1) -> bool:
	if frames.has(tick) or (newest >= 0 and tick < newest - max_frames * 4):
		return false
	if now_msec < 0:
		now_msec = Time.get_ticks_msec()
	if tick > newest:
		if newest >= 0 and _arrival_msec >= 0:
			var elapsed: float = float(now_msec - _arrival_msec) * Engine.physics_ticks_per_second / 1000.0
			jitter_ticks = lerpf(jitter_ticks, minf(absf(elapsed - float(tick-newest)), maximum_delay), 0.1)
		newest = tick
		_arrival_msec = now_msec
	frames[tick] = players # decoded packet owns the dictionary; never mutate it.
	ticks.insert(ticks.bsearch(tick), tick)
	while ticks.size() > maxi(2, max_frames):
		frames.erase(ticks.pop_front())
	mark_dirty()
	return true

func advance(delta: float) -> void:
	if ticks.is_empty():
		return
	var desired: float = clampf(minimum_delay + jitter_ticks * 2.0, minimum_delay, maximum_delay)
	delay_ticks = lerpf(delay_ticks, desired, 1.0 - exp(-2.0*delta))
	var elapsed: float = float(Time.get_ticks_msec() - _arrival_msec) * Engine.physics_ticks_per_second / 1000.0
	var target: float = float(newest) + clampf(elapsed, 0.0, delay_ticks + max_extrapolation) - delay_ticks
	if render_tick < 0.0 or absf(target-render_tick) > maximum_delay*2.0:
		render_tick = maxf(0.0, target)
	else:
		var scale: float = clampf(1.0+(target-render_tick)*0.08, 0.85, 1.15)
		render_tick += delta * Engine.physics_ticks_per_second * scale
	render_tick = minf(render_tick, float(newest)+max_extrapolation)
	# Delay/render clock are diagnostics; no Resource.changed event for every rendered frame.

func bracket() -> Vector2i:
	if ticks.is_empty():
		return Vector2i(-1, -1)
	if render_tick <= ticks[0]:
		return Vector2i(ticks[0], ticks[0])
	if render_tick >= newest:
		return Vector2i(newest, newest)
	var index: int = ticks.bsearch(ceili(render_tick))
	index = clampi(index, 1, ticks.size()-1)
	if float(ticks[index]) == render_tick:
		return Vector2i(ticks[index], ticks[index])
	return Vector2i(ticks[index-1], ticks[index])

func reset_values() -> void:
	frames.clear()
	ticks.clear()
	newest = -1
	render_tick = -1.0
	delay_ticks = minimum_delay
	jitter_ticks = 0.0
	_arrival_msec = -1
	mark_dirty()
