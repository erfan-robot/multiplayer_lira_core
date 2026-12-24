# GENERATED - DO NOT EDIT
# Lira IR v1 | module: snapshot_clock
extends RefCounted

## Adaptive snapshot presentation clock from original MimicoSnapshotBuffer. Time and exponential blend are injected.
var newest: float = -1.0
var arrival_ms: float = -1.0
var jitter_ticks: float = 0.0
var render_tick: float = -1.0
var delay_ticks: float = 6.0
var minimum_delay: float = 6.0
var maximum_delay: float = 18.0
var max_extrapolation: float = 2.0

## Update latest snapshot tick and exponentially averaged arrival jitter; ignore stale ticks and backward arrival times.
func observe(tick: float, now_ms: float, tick_rate: float) -> float:
	if (tick <= self.newest):
		return 0.0
	if (now_ms < self.arrival_ms):
		return 0.0
	if (self.newest >= 0.0):
		var elapsed: float = (((now_ms - self.arrival_ms) * tick_rate) / 1000.0)
		var deviation: float = (elapsed - (tick - self.newest))
		if (deviation < 0.0):
			deviation = (0.0 - deviation)
		if (deviation > self.maximum_delay):
			deviation = self.maximum_delay
		self.jitter_ticks = (self.jitter_ticks + ((deviation - self.jitter_ticks) * 0.1))
	self.newest = tick
	self.arrival_ms = now_ms
	return 1.0

## Update adaptive delay and render clock using supplied monotonic time, delta, tick rate and blend = 1-exp(-2*delta). No direct engine clock access.
func advance(now_ms: float, delta_seconds: float, tick_rate: float, blend: float) -> float:
	if (self.newest < 0.0):
		return self.render_tick
	var desired: float = (self.minimum_delay + (self.jitter_ticks * 2.0))
	if (desired > self.maximum_delay):
		desired = self.maximum_delay
	if (desired < self.minimum_delay):
		desired = self.minimum_delay
	self.delay_ticks = (self.delay_ticks + ((desired - self.delay_ticks) * blend))
	var elapsed: float = (((now_ms - self.arrival_ms) * tick_rate) / 1000.0)
	if (elapsed < 0.0):
		elapsed = 0.0
	if (elapsed > (self.delay_ticks + self.max_extrapolation)):
		elapsed = (self.delay_ticks + self.max_extrapolation)
	var target: float = ((self.newest + elapsed) - self.delay_ticks)
	var error: float = (target - self.render_tick)
	var abs_error: float = error
	if (abs_error < 0.0):
		abs_error = (0.0 - abs_error)
	if (self.render_tick < 0.0):
		self.render_tick = target
		if (self.render_tick < 0.0):
			self.render_tick = 0.0
	else:
		if (abs_error > (self.maximum_delay * 2.0)):
			self.render_tick = target
			if (self.render_tick < 0.0):
				self.render_tick = 0.0
		else:
			var scale: float = (1.0 + (error * 0.08))
			if (scale < 0.85):
				scale = 0.85
			if (scale > 1.15):
				scale = 1.15
			self.render_tick = (self.render_tick + ((delta_seconds * tick_rate) * scale))
	if (self.render_tick > (self.newest + self.max_extrapolation)):
		self.render_tick = (self.newest + self.max_extrapolation)
	return self.render_tick
