class_name MimicoRuntimeResource
extends Resource
## Stable, per-instance runtime state with aggregated, semantic notifications.
## Mutate through setters / methods; do not replace the Resource during a tick.
signal committed(revision: int)

@export var revision: int = 0
var _update_depth: int = 0
var _dirty: bool = false

func _init() -> void:
	resource_local_to_scene = true

func begin_update() -> void:
	_update_depth += 1

func end_update() -> void:
	assert(_update_depth > 0, "Unbalanced runtime resource update")
	_update_depth -= 1
	if _update_depth == 0:
		_commit_if_dirty()

func mark_dirty() -> void:
	_dirty = true
	if _update_depth == 0:
		_commit_if_dirty()

func _commit_if_dirty() -> void:
	if not _dirty:
		return
	_dirty = false
	revision += 1
	emit_changed()
	committed.emit(revision)
