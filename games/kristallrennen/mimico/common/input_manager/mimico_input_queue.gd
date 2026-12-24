class_name MimicoInputQueue
extends MimicoRuntimeResource
## Native payload adapter for the generated server jitter-buffer policy.
const Core = preload("res://mimico/portable/generated/modules.gd")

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
var _core = Core.ServerInputQueue.new()

func _sync_settings() -> void:
	_core.startup_ticks = startup_ticks
	_core.hold_ticks = hold_ticks
	_core.max_backlog = max_backlog

func _sync_diagnostics() -> void:
	ack = _core.ack
	missing = _core.missing
	rejected = _core.rejected
	duplicates = _core.duplicates
	skipped = _core.skipped

func submit(batch: Array) -> void:
	if batch.is_empty():
		return
	begin_update()
	_sync_settings()
	var sequences: Array[int] = []
	var commands: Array[Array] = []
	# Do not decode excessive batches. The core accounts for the rejection.
	if batch.size() > MimicoInputFrames.MAX_BATCH:
		sequences.resize(MimicoInputFrames.MAX_BATCH + 1)
	else:
		for raw: Variant in batch:
			var command: Array = MimicoInputFrames.validate(raw)
			commands.append(command)
			sequences.append(-1 if command.is_empty() else int(command[0]))
	for index: int in _core.submit_batch(sequences):
		var command: Array = commands[index]
		command.make_read_only()
		pending[int(command[0])] = command
	_sync_diagnostics()
	mark_dirty()
	end_update()

## Hold the last confirmed buttons during warmup to avoid a second press edge.
func resume_from_checkpoint(command: Array) -> void:
	_core.resume_from_checkpoint(int(command[0]))
	pending.clear()
	_last = command.duplicate(true)
	_last.make_read_only()
	_sync_diagnostics()
	mark_dirty()

func consume() -> Array:
	_sync_settings()
	var decision: Array[int] = _core.consume()
	_sync_diagnostics()
	if decision[0] == 0:
		return _last
	if decision[0] == 1:
		_last = pending[decision[2]]
	# Prune native payloads using the retained IDs selected by Lira.
	for sequence: int in pending.keys():
		if not _core.pending.has(sequence):
			pending.erase(sequence)
	mark_dirty()
	if decision[0] == 1:
		return _last
	var result: Array = _last.duplicate() if decision[0] == 2 else MimicoInputFrames.neutral(ack)
	result[0] = ack
	return result

func reset_values() -> void:
	_core.resume_from_checkpoint(0)
	pending.clear()
	_last = MimicoInputFrames.neutral()
	_sync_diagnostics()
	mark_dirty()
