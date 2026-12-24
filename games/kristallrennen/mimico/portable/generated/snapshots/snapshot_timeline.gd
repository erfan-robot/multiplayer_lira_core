# GENERATED - DO NOT EDIT
# Lira IR v2 | module: snapshot_timeline
extends RefCounted

## Sorted bounded snapshot tick index; native payload stores prune to the retained ticks.
var ticks: Array[int] = []
var capacity: int = 90

## Insert a unique nonnegative tick in sorted order and retain at most capacity entries (minimum two).
func insert_tick(tick: int) -> int:
	if (tick < 0):
		return 0
	if self.ticks.has(tick):
		return 0
	var next_ticks: Array[int] = []
	var inserted: int = 0
	var i: int = 0
	while (i < self.ticks.size()):
		if (inserted == 0):
			if (tick < self.ticks[i]):
				next_ticks.append(tick)
				inserted = 1
		next_ticks.append(self.ticks[i])
		i = (i + 1)
	if (inserted == 0):
		next_ticks.append(tick)
	var limit: int = self.capacity
	if (limit < 2):
		limit = 2
	if (next_ticks.size() > limit):
		next_ticks = next_ticks.slice((next_ticks.size() - limit))
	self.ticks = next_ticks
	return 1

## Find the lower/upper ticks around a render time in thousandths of one tick. Clamp to available endpoints.
func bracket(render_tick_milli: int) -> Array[int]:
	var result: Array[int] = []
	if (self.ticks.size() == 0):
		return result
	var lower: int = self.ticks[0]
	var i: int = 0
	while (i < self.ticks.size()):
		var tick: int = self.ticks[i]
		if ((tick * 1000) >= render_tick_milli):
			if ((tick * 1000) == render_tick_milli):
				lower = tick
			result.append(lower)
			result.append(tick)
			return result
		lower = tick
		i = (i + 1)
	result.append(lower)
	result.append(lower)
	return result
