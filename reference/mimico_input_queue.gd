class_name MimicoInputQueue
extends MimicoRuntimeResource
## Server jitter buffer. A sequence is consumed at most once.
@export var ack: int = 0
@export var pending: Dictionary[int, Array] = {}
@export var missing: int = 0
@export var rejected: int = 0
@export var duplicates: int = 0
@export var skipped: int = 0
@export var startup_ticks: int = 2
@export var hold_ticks: int = 6
@export var max_backlog: int = 12

var _last: Array = MimicoInputFrames.neutral()
var _started: bool = false
var _warmup: int = 0
var _starved: int = 0
var _latest: int = 0

func submit(batch: Array) -> void:
	if batch.is_empty():
		return
	begin_update()
	if batch.size() > MimicoInputFrames.MAX_BATCH:
		rejected += 1
	else:
		for raw: Variant in batch:
			var command: Array = MimicoInputFrames.validate(raw)
			if command.is_empty():
				rejected += 1
				continue
			var sequence: int = command[0]
			if sequence <= ack or pending.has(sequence):
				duplicates += 1
			elif sequence > ack + MimicoInputFrames.MAX_FUTURE:
				rejected += 1
			else:
				command.make_read_only()
				pending[sequence] = command
				_latest = maxi(_latest, sequence)
	mark_dirty()
	end_update()

## Hold the last confirmed buttons during warmup to avoid a second press edge.
func resume_from_checkpoint(command: Array) -> void:
	reset_values()
	_last = command.duplicate(true)
	_last.make_read_only()
	ack = command[0]
	_latest = ack

func consume() -> Array:
	if not _started:
		if pending.is_empty():
			return _last
		if _warmup < startup_ticks:
			_warmup += 1
			return _last
		_started = true
	# Bounded backlog: skip stale commands instead of simulating multiple ticks.
	if _latest - ack > max_backlog and not pending.is_empty():
		var cutoff: int = _latest - maxi(1, startup_ticks)
		var selected: int = _latest
		for sequence: int in pending:
			if sequence >= cutoff and sequence < selected:
				selected = sequence
		skipped += selected - ack - 1
		ack = selected - 1
		for sequence: int in pending.keys():
			if sequence <= ack:
				pending.erase(sequence)
	var next: int = ack + 1
	if pending.has(next):
		_last = pending[next]
		pending.erase(next)
		ack = next
		_starved = 0
		mark_dirty()
		return _last
	missing += 1
	_starved += 1
	if not pending.is_empty() or _starved <= hold_ticks:
		ack = next
	var result: Array = _last.duplicate() if _starved <= hold_ticks else MimicoInputFrames.neutral(ack)
	result[0] = ack
	mark_dirty()
	return result

func reset_values() -> void:
	ack = 0
	pending.clear()
	missing = 0
	rejected = 0
	duplicates = 0
	skipped = 0
	_latest = 0
	_started = false
	_warmup = 0
	_starved = 0
	_last = MimicoInputFrames.neutral()
	mark_dirty()
