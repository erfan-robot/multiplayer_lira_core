# GENERATED - DO NOT EDIT
# Lira IR v2 | module: server_input_queue
extends RefCounted

## Server jitter buffer over validated sequence IDs; payloads are owned by the native adapter.
var ack: int = 0
var pending: Array[int] = []
var missing: int = 0
var rejected: int = 0
var duplicates: int = 0
var skipped: int = 0
var startup_ticks: int = 2
var hold_ticks: int = 6
var max_backlog: int = 12
var latest: int = 0
var started: int = 0
var warmup: int = 0
var starved: int = 0
var last_sequence: int = 0

## Accept at most ten commands, using -1 as the adapter invalid-frame marker. Returns accepted indices in the submitted batch.
func submit_batch(sequences: Array[int]) -> Array[int]:
	var accepted: Array[int] = []
	if (sequences.size() > 10):
		self.rejected = (self.rejected + 1)
		return accepted
	var i: int = 0
	while (i < sequences.size()):
		var sequence: int = sequences[i]
		if (sequence < 0):
			self.rejected = (self.rejected + 1)
		else:
			if (sequence > 2147483647):
				self.rejected = (self.rejected + 1)
			else:
				if (sequence <= self.ack):
					self.duplicates = (self.duplicates + 1)
				else:
					if self.pending.has(sequence):
						self.duplicates = (self.duplicates + 1)
					else:
						if (sequence > (self.ack + 120)):
							self.rejected = (self.rejected + 1)
						else:
							self.pending.append(sequence)
							accepted.append(i)
							if (sequence > self.latest):
								self.latest = sequence
		i = (i + 1)
	return accepted

## Return [mode, ack, last_sequence]: 0 warmup, 1 exact, 2 held, 3 neutral. One decision per server tick. Updates counters and pending IDs.
func consume() -> Array[int]:
	var decision: Array[int] = []
	if (self.started == 0):
		if (self.pending.size() == 0):
			decision.append(0)
			decision.append(self.ack)
			decision.append(self.last_sequence)
			return decision
		if (self.warmup < self.startup_ticks):
			self.warmup = (self.warmup + 1)
			decision.append(0)
			decision.append(self.ack)
			decision.append(self.last_sequence)
			return decision
		self.started = 1
	if ((self.latest - self.ack) > self.max_backlog):
		if (self.pending.size() > 0):
			var threshold: int = self.startup_ticks
			if (threshold < 1):
				threshold = 1
			var cutoff: int = (self.latest - threshold)
			var selected: int = self.latest
			var i: int = 0
			while (i < self.pending.size()):
				var candidate: int = self.pending[i]
				if (candidate >= cutoff):
					if (candidate < selected):
						selected = candidate
				i = (i + 1)
			self.skipped = (((self.skipped + selected) - self.ack) - 1)
			self.ack = (selected - 1)
	var next_sequence: int = (self.ack + 1)
	var exact: int = 0
	if self.pending.has(next_sequence):
		self.last_sequence = next_sequence
		self.ack = next_sequence
		self.starved = 0
		exact = 1
	else:
		self.missing = (self.missing + 1)
		self.starved = (self.starved + 1)
		if (self.pending.size() > 0):
			self.ack = next_sequence
		else:
			if (self.starved <= self.hold_ticks):
				self.ack = next_sequence
	var retained: Array[int] = []
	var j: int = 0
	while (j < self.pending.size()):
		if (self.pending[j] > self.ack):
			retained.append(self.pending[j])
		j = (j + 1)
	self.pending = retained
	if (exact == 1):
		decision.append(1)
	else:
		if (self.starved <= self.hold_ticks):
			decision.append(2)
		else:
			decision.append(3)
	decision.append(self.ack)
	decision.append(self.last_sequence)
	return decision

## Reset the queue and hold the checkpoint input until normal consumption begins.
func resume_from_checkpoint(sequence: int) -> void:
	self.ack = sequence
	self.last_sequence = sequence
	self.latest = sequence
	self.started = 0
	self.warmup = 0
	self.starved = 0
	self.missing = 0
	self.rejected = 0
	self.duplicates = 0
	self.skipped = 0
	var empty: Array[int] = []
	self.pending = empty
