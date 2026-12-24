class_name PlayerController
extends Node3D
## Scene references for one player. Assign these in the Inspector.
signal ready_to_use(player_controller: PlayerController)
## Optional child collider for immediate, same-tick player contact.
@export var player_contact: StaticBody3D
@export var player_body: CharacterBody3D
@export var prediction_body: CharacterBody3D
@export var player_actor: Node3D
@export var player_data: PlayerData = PlayerData.new()
@export var input_manager: InputManager
var authoritative_state: PlayerStateData = PlayerStateData.new()
var presentation_state: PlayerStateData = PlayerStateData.new()
@export var replay_driver: MimicoReplayDriver

func has_prediction_body() -> bool:
	return is_instance_valid(prediction_body) and prediction_body != player_body

func _ready() -> void:
	if is_instance_valid(player_contact):
		player_body.add_collision_exception_with(player_contact)
		if has_prediction_body():
			prediction_body.add_collision_exception_with(player_contact)
	if not player_data.resource_local_to_scene:
		player_data = player_data.duplicate(true) as PlayerData
	if input_manager != null:
		ready_to_use.emit(self)
