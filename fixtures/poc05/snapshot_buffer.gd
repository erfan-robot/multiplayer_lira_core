# GENERATED - DO NOT EDIT
# Lira IR v2 | module: snapshot_buffer
extends RefCounted

## Snapshot age and duplicate admission rules; no interpolation.
var newest: int = -1
var max_frames: int = 90

## Snapshot age and duplicate admission rules; no interpolation.
func insert_tick(tick: int, duplicate: int) -> int:
	if (duplicate == 1):
		return 0
	if (self.newest >= 0):
		if (tick < (self.newest - (self.max_frames * 4))):
			return 0
	if (tick > self.newest):
		self.newest = tick
	return 1
