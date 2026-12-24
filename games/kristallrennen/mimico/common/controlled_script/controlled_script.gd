@abstract
class_name ControlledScript extends Node

var is_active: bool = false
## Deprecated spelling for existing game scripts.
var is_conntected: bool:
	get:
		return is_active

signal on_is_connected_changed(is_connected: bool)
signal on_activate(script: ControlledScript)
signal on_deactivate(script: ControlledScript)

func activate_script() -> void:
	if is_active:
		return
	is_active = true
	on_activate.emit(self)
	on_is_connected_changed.emit(true)
	on_activate_script()
	
func deactivate_script() -> void:
	if !is_active:
		return
	is_active = false
	on_deactivate.emit(self)
	on_is_connected_changed.emit(false)
	on_deactivate_script()

func on_activate_script() -> void:
	pass

func on_deactivate_script() -> void:
	pass
