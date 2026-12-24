extends Node
## One registry per running game. Player node names must match on every peer.
signal on_player_added(player_controller: PlayerController, player_controllers: Dictionary[String, PlayerController])
signal on_player_removed(player_controller: PlayerController, player_controllers: Dictionary[String, PlayerController])
var player_controllers: Dictionary[String, PlayerController] = {}
func add_player_controller(player: PlayerController) -> void:
	if player_controllers.has(String(player.name)):
		if player_controllers[String(player.name)] != player:
			push_error("Duplicate player name: " + String(player.name))
		return
	player_controllers[String(player.name)] = player
	on_player_added.emit(player, player_controllers)
func remove_player_controller(player: PlayerController) -> void:
	if player_controllers.get(String(player.name)) != player:
		return
	player_controllers.erase(String(player.name))
	on_player_removed.emit(player, player_controllers)

var entities: Dictionary[StringName, MimicoEntity] = {}
var dirty_entities: Dictionary[StringName, MimicoEntity] = {}
var entity_manager: GameStateManager

func get_entity(id: StringName) -> MimicoEntity:
	return entities.get(id)

func register_entity(entity: MimicoEntity) -> bool:
	var id: StringName = entity.entity_id
	if String(id).strip_edges().is_empty() or entities.has(id):
		push_error("Missing or duplicate entity ID: " + String(id))
		return false
	entity.registered_id = id
	entities[id] = entity
	if is_instance_valid(entity_manager):
		activate_entity(entity)
		entity.mark_dirty()
	return true

func activate_entity(entity: MimicoEntity) -> void:
	entity.authoritative = entity_manager.is_server() and entity_manager.is_multiplayer_authority()
	entity.activate_script()

func unregister_entity(entity: MimicoEntity) -> void:
	var id: StringName = entity.registered_id
	if entities.get(id) != entity:
		return
	dirty_entities.erase(id)
	entities.erase(id)
	entity.deactivate_script()
	entity.authoritative = false

func start_entities(manager: GameStateManager) -> void:
	entity_manager = manager
	for entity: MimicoEntity in entities.values():
		activate_entity(entity)

func stop_entities() -> void:
	entity_manager = null
	for entity: MimicoEntity in entities.values():
		entity.deactivate_script()
		entity.authoritative = false
	dirty_entities.clear()
