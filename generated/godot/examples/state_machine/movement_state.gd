# GENERATED - DO NOT EDIT
# Lira IR v2 | module: movement_state
extends RefCounted

## Illustrative idle/moving state machine, not original game movement.
var state: int = 0

## Illustrative idle/moving state machine, not original game movement.
func update(moving: int) -> int:
	if (moving == 1):
		self.state = 1
		return self.state
	self.state = 0
	return self.state
