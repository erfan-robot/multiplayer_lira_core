# GENERATED - DO NOT EDIT
# Lira IR v2 | module: rewind_plan
extends RefCounted

## Historical tick sampling equivalent to the original floor/ceil availability check.

## For sorted unique retained ticks and a millitick timestamp, return the exact pair or adjacent tick pair. Missing ticks or out-of-range requests return an empty list.
func sample_ticks(ticks: Array[int], request_milli: int) -> Array[int]:
	var result: Array[int] = []
	if (ticks.size() == 0):
		return result
	if (request_milli < 0):
		return result
	var i: int = 0
	var previous: int = -1
	while (i < ticks.size()):
		var tick: int = ticks[i]
		if ((tick * 1000) == request_milli):
			result.append(tick)
			result.append(tick)
			return result
		if ((tick * 1000) > request_milli):
			if (previous >= 0):
				if (tick == (previous + 1)):
					result.append(previous)
					result.append(tick)
			return result
		previous = tick
		i = (i + 1)
	return result
