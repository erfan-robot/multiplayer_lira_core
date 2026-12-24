# GENERATED - DO NOT EDIT
# Lira IR v2 | module: player
extends RefCounted

## Example generation and teleport identity guard for rewind history.
var generation: int = 0
var teleport_id: int = 0

## Example generation and teleport identity guard for rewind history.
func matches_identity(generation: int, teleport_id: int) -> int:
	if (generation != self.generation):
		return 0
	if (teleport_id != self.teleport_id):
		return 0
	return 1
