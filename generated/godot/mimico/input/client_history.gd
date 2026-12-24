# GENERATED - DO NOT EDIT
# Lira IR v2 | module: client_history
extends RefCounted

## Retains bounded unacknowledged IDs and records evicted history for explicit resynchronization.
var last_ack: int = 0
var dropped_history: int = 0
var dropped_through: int = 0
var highest_sampled: int = 0
var pending: Array[int] = []

## Accept strictly ascending IDs, above ACK, with capacity 240.
func append_sequence(sequence: int) -> int:
	if (sequence <= self.last_ack):
		return 0
	if (sequence <= self.highest_sampled):
		return 0
	if (sequence > 2147483647):
		return 0
	if (self.pending.size() >= 240):
		self.dropped_through = self.pending[0]
		self.pending = self.pending.slice(1)
		self.dropped_history = (self.dropped_history + 1)
	self.pending.append(sequence)
	self.highest_sampled = sequence
	return 1

## Remove confirmed input prefix; stale ACKs have no effect.
func acknowledge(sequence: int) -> void:
	if (sequence <= self.last_ack):
		return
	self.last_ack = sequence
	var count: int = 0
	while (count < self.pending.size()):
		if (self.pending[count] > sequence):
			break
		count = (count + 1)
	self.pending = self.pending.slice(count)

## Return 1 if a snapshot ACK predates the highest locally evicted input; replay cannot reconstruct the missing prefix.
func needs_resync(ack: int) -> int:
	if (ack < self.dropped_through):
		return 1
	return 0

## Preserve original oldest, optional future bridge, and newest batch selection.
func batch_indices() -> Array[int]:
	var indices: Array[int] = []
	if (self.pending.size() == 0):
		return indices
	indices.append(0)
	if (self.pending.size() > 120):
		var i: int = 1
		while (i < self.pending.size()):
			if (self.pending[i] == (self.last_ack + 120)):
				indices.append(i)
				break
			i = (i + 1)
	var start: int = (self.pending.size() - (10 - indices.size()))
	if (start < 1):
		start = 1
	while (start < self.pending.size()):
		if (not indices.has(start)):
			indices.append(start)
		start = (start + 1)
	return indices

## Rebase history after an explicit authoritative session checkpoint.
func resume_from_checkpoint(sequence: int) -> void:
	self.last_ack = sequence
	self.highest_sampled = sequence
	self.dropped_history = 0
	self.dropped_through = sequence
	var empty: Array[int] = []
	self.pending = empty
