# GENERATED - DO NOT EDIT
# Lira IR v2 | module: input_history
extends RefCounted

## Retains input sequence numbers until authority acknowledgement.
var last_ack: int = 0
var dropped_history: int = 0
var pending: Array[int] = []

## Append a validated sequence and evict the oldest entry at capacity.
func append_frame(sequence: int) -> void:
	if (self.pending.size() >= 240):
		self.pending = self.pending.slice(1)
		self.dropped_history = (self.dropped_history + 1)
	self.pending.append(sequence)

## Ignore stale ACKs and remove the confirmed prefix.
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

## Select oldest, optional future bridge, and newest unconfirmed entries.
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

## Clear history and counters.
func reset_values() -> void:
	self.last_ack = 0
	self.dropped_history = 0
	var empty: Array[int] = []
	self.pending = empty
