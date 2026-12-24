@abstract
class_name MimicoEntity extends ControlledScript
## Attach under a world object. Scene IDs must match on every peer.
@export var entity_id: StringName
var registered_id: StringName
var authoritative: bool = false

func _enter_tree() -> void:
	GameManager.register_entity(self)

func _exit_tree() -> void:
	GameManager.unregister_entity(self)

func mark_dirty() -> void:
	if authoritative and is_active:
		GameManager.dirty_entities[registered_id] = self

## Return value data only. This is called on initial sync and after mark_dirty().
@abstract func capture_state() -> Dictionary
func apply_state(data: Dictionary) -> void:
	if not is_active or authoritative:
		return
	on_apply_state(data)

## The base validates the receiving role; subclasses validate their own fields.
@abstract func on_apply_state(data: Dictionary) -> void
