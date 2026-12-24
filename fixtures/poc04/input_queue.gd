# GENERATED - DO NOT EDIT
# Lira IR v2 | module: input_queue
extends RefCounted

## Sequence admission rules from MimicoInputQueue; no payload storage.
var ack: int = 0
var duplicates: int = 0
var rejected: int = 0

## Sequence admission rules from MimicoInputQueue; no payload storage.
func submit_sequence(sequence: int, already_pending: int) -> int:
	if (sequence <= self.ack):
		self.duplicates = (self.duplicates + 1)
		return 0
	if (already_pending == 1):
		self.duplicates = (self.duplicates + 1)
		return 0
	if (sequence > (self.ack + 120)):
		self.rejected = (self.rejected + 1)
		return 0
	return 1
