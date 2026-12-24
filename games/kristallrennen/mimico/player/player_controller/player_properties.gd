class_name PlayerProperties extends Resource

@export_range(2, 10, 1, "prefer_slider") var speed: float = 6.0:
	set(value):
		if value == speed:
			return
		speed = value
		on_properties_changed.emit("speed", speed)
		emit_changed()

@export_range(1, 4, 0.1, "prefer_slider") var dash_speed: float = 2:
	set(value):
		if value == dash_speed:
			return
		dash_speed = value
		on_properties_changed.emit("dash_speed", dash_speed)
		emit_changed()

@export_range(2, 16, 1, "prefer_slider") var fly_speed: float = 10.0:
	set(value):
		if value == fly_speed:
			return
		fly_speed = value
		on_properties_changed.emit("fly_speed", fly_speed)
		emit_changed()

@export_range(1, 3, 0.1, "prefer_slider") var fly_dash_speed: float = 2:
	set(value):
		if value == fly_dash_speed:
			return
		fly_dash_speed = value
		on_properties_changed.emit("fly_dash_speed", fly_dash_speed)
		emit_changed()

@export_range(6, 20, 1, "prefer_slider") var jump: float = 4.0:
	set(value):
		if value == jump:
			return
		jump = value
		on_properties_changed.emit("jump", jump)
		emit_changed()

@export_range(1, 10, 1, "prefer_slider") var strength: float = 2.0:
	set(value):
		if value == strength:
			return
		strength = value
		on_properties_changed.emit("strength", strength)
		emit_changed()

@export_range(2, 10, 1, "prefer_slider") var punch_speed: float = 2.0:
	set(value):
		if value == punch_speed:
			return
		punch_speed = value
		on_properties_changed.emit("punch_speed", punch_speed)
		emit_changed()

@export_range(0, 10, 1, "prefer_slider") var knockback_timeout: float = 3:
	set(value):
		if value == knockback_timeout:
			return
		knockback_timeout = value
		on_properties_changed.emit("knockback_timeout", knockback_timeout)
		emit_changed()

@export_range(0, 10, 1, "prefer_slider") var block_speed: float = 0.5:
	set(value):
		if value == block_speed:
			return
		block_speed = value
		on_properties_changed.emit("block_speed", block_speed)
		emit_changed()

signal on_properties_changed(prop: String, value: Variant)

func _init() -> void:
	resource_local_to_scene = true
