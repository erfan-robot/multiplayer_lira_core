@abstract
class_name PlayerStateMachine
extends ControlledScript
## Optional interface for a project-specific state machine.
signal on_tick(delta: float)
var player_controller: PlayerController
var mode: GameStateManager.Mode
@abstract func set_state(_state: String) -> void
