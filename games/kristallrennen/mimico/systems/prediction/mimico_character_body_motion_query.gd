class_name MimicoCharacterBodyMotionQuery
extends MimicoMotionQuery
## Godot physics adapter for authority and owner prediction.
## The body belongs to the active simulation role and uses its collision mask.
var body: CharacterBody3D

func move(state: MimicoSimulationState, motion: Vector3, dt: float) -> void:
	if not is_instance_valid(body) or dt <= 0.0:
		push_error("CharacterBody motion query requires a body and positive delta")
		return
	# A correction starts from the restored state. Movement and collision
	# resolution themselves are performed by Godot's CharacterBody3D.
	body.global_position = state.position
	body.global_rotation.y = state.yaw
	body.velocity = motion / dt
	body.move_and_slide()
	# The next player can query this collider within the same physics tick.
	body.force_update_transform()
	state.position = body.global_position
	state.velocity = body.velocity
	state.grounded = body.is_on_floor()
