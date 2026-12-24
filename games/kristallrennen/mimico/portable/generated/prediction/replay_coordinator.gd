# GENERATED - DO NOT EDIT
# Lira IR v2 | module: replay_coordinator
extends RefCounted

## Owns the authoritative tick and prediction frontier. Call only at the simulation boundary.
var last_authority_tick: int = -1
var last_ack: int = 0
var last_predicted: int = 0
var initialized: int = 0
var replay_frontier: int = 0

## Check monotonic server tick and non-regressing ACK before restoring a validated native snapshot.
func can_accept_snapshot(tick: int, ack: int) -> int:
	if (tick <= self.last_authority_tick):
		return 0
	if (ack < self.last_ack):
		return 0
	return 1

## Commit metadata only after the native restore succeeds. Reset the prediction frontier to the acknowledged sequence.
func commit_snapshot(tick: int, ack: int) -> int:
	if (tick <= self.last_authority_tick):
		return 0
	if (ack < self.last_ack):
		return 0
	self.replay_frontier = self.last_predicted
	self.last_authority_tick = tick
	self.last_ack = ack
	self.last_predicted = ack
	self.initialized = 1
	return 1

## Select outstanding sequences in ascending input order. Do not advance the frontier until a native simulation step succeeds.
func plan_steps(pending: Array[int]) -> Array[int]:
	var result: Array[int] = []
	if (self.initialized == 0):
		return result
	var frontier: int = self.last_predicted
	var i: int = 0
	while (i < pending.size()):
		if (pending[i] > frontier):
			result.append(pending[i])
			frontier = pending[i]
		i = (i + 1)
	return result

## Identify previously predicted commands after a correction, for diagnostics; simulation must not emit irreversible effects.
func is_replay(sequence: int) -> int:
	if (sequence <= self.replay_frontier):
		return 1
	return 0

## Advance the frontier after one successfully applied input.
func complete_step(sequence: int) -> int:
	if (self.initialized == 0):
		return 0
	if (sequence <= self.last_predicted):
		return 0
	self.last_predicted = sequence
	return 1

## Reset the metadata for a new session.
func reset_values() -> void:
	self.last_authority_tick = -1
	self.last_ack = 0
	self.last_predicted = 0
	self.initialized = 0
	self.replay_frontier = 0
