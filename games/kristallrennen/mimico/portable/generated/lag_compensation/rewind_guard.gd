# GENERATED - DO NOT EDIT
# Lira IR v2 | module: rewind_guard
extends RefCounted

## Rewind availability and discontinuity guards; world history and queries remain native.

## Check whether a historical render tick lies inside a retained time window.
func can_sample(request_milli: int, oldest_tick: int, newest_tick: int) -> int:
	if (oldest_tick < 0):
		return 0
	if (newest_tick < oldest_tick):
		return 0
	if (request_milli < (oldest_tick * 1000)):
		return 0
	if (request_milli > (newest_tick * 1000)):
		return 0
	return 1

## Reject interpolation across generation or teleport changes.
func can_interpolate(old_generation: int, old_teleport: int, next_generation: int, next_teleport: int) -> int:
	if (old_generation != next_generation):
		return 0
	if (old_teleport != next_teleport):
		return 0
	return 1
