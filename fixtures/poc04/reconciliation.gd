# GENERATED - DO NOT EDIT
# Lira IR v1 | module: reconciliation
extends RefCounted

## Sequence and replay eligibility; not a full replay driver.
var last_ack: int = 0

## Sequence and replay eligibility; not a full replay driver.
func accept_ack(sequence: int) -> int:
	if (sequence <= self.last_ack):
		return 0
	self.last_ack = sequence
	return 1

## Sequence and replay eligibility; not a full replay driver.
func should_replay(sequence: int) -> int:
	if (sequence > self.last_ack):
		return 1
	return 0
