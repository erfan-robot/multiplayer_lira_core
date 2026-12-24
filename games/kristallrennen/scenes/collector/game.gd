extends Node3D
## Two local processes share one arena. Only the authority scores pickups.
enum Action { JUMP = 0, BLOCK = 1, PUNCH = 2, INTERACT = 3, SPRINT = 4, DASH = 5 }

const RaceState: Script = preload("res://game/player/player_state.gd")
const Crystal: Script = preload("res://scenes/collector/crystal.gd")
const PORT: int = 17483
@onready var manager: GameStateManager = $StateManager
@onready var mint: PlayerController = $Mint
@onready var coral: PlayerController = $Coral
@onready var status: Label = $HUD/Status
var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
var local_player: PlayerController
var running: bool = false
var menu_open: bool = false
var _last_modes: String = ""
var _hud_elapsed: float = 0.0
const TIMERS: Array[StringName] = [&"flight", &"cooldown"]

func _ready() -> void:
	multiplayer.connection_failed.connect(_disconnected)
	multiplayer.server_disconnected.connect(_disconnected)
	multiplayer.peer_disconnected.connect(_peer_left)

func _host() -> void:
	peer.set_bind_ip("127.0.0.1")
	var result: Error = peer.create_server(PORT, 1, 4)
	if result != OK:
		status.text = error_string(result)
		return
	$HUD/Buttons.hide()
	status.text = "Mint   ·   Warte auf Koralle …"
	multiplayer.peer_connected.connect(_start_round)
	multiplayer.multiplayer_peer = peer

func _join() -> void:
	var result: Error = peer.create_client("127.0.0.1", PORT, 4)
	if result != OK:
		status.text = error_string(result)
		return
	$HUD/Buttons.hide()
	status.text = "Koralle   ·   Verbinde …"
	multiplayer.multiplayer_peer = peer

func _start_round(guest_id: int) -> void:
	_start.rpc(guest_id)

@rpc("authority", "call_local", "reliable")
func _start(guest_id: int) -> void:
	if running:
		return
	var hosting: bool = multiplayer.is_server()
	local_player = mint if hosting else coral
	manager.activate_with_mode(GameStateManager.Mode.HOST if hosting else GameStateManager.Mode.CLIENT)
	_register(mint, 1)
	_register(coral, guest_id)
	local_player.input_manager.input_process.connect(_sample)
	running = true
	status.text = ("Mint" if hosting else "Koralle") + "   ·   %s bewegen   ·   %s Dash   ·   %s Block\n%s Flug   ·   %s Schleichen   ·   %s Menü   ·   %d Kristalle gewinnen" % [
		_binding(&"move_up") + _binding(&"move_left") + _binding(&"move_down") + _binding(&"move_right"), _binding(&"dash"), _binding(&"block"),
		_binding(&"fly"), _binding(&"sneak"), _binding(&"toggle_menu"), Crystal.WIN
	]

func _binding(action: StringName) -> String:
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	return events[0].as_text() if not events.is_empty() else "–"

func _register(player: PlayerController, owner_id: int) -> void:
	manager.configure_player_input(player.input_manager, owner_id)
	GameManager.add_player_controller(player)

func _unhandled_input(event: InputEvent) -> void:
	if running and event.is_action_pressed(&"toggle_menu"):
		menu_open = not menu_open
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not running:
		return
	_hud_elapsed += delta
	if _hud_elapsed < 0.1:
		return
	_hud_elapsed = 0.0
	var current: String = "Mint · %s     |     Koralle · %s" % [_mode(mint), _mode(coral)]
	if current != _last_modes:
		_last_modes = current
		$HUD/Modes.text = current

func _mode(player: PlayerController) -> String:
	if player == local_player and player.replay_driver.has_state():
		var state: MimicoModeState = player.replay_driver.state as MimicoModeState
		var label: String = state.presentation_name()
		if label == "in_menu":
			return "Menü · %s zurück" % _binding(&"toggle_menu")
		for timer: StringName in TIMERS:
			if state.value(timer) > 0:
				return "%s · %s %.1f s" % [label, timer, float(state.value(timer)) / Engine.physics_ticks_per_second]
		return label
	return player.player_data.state

func _sample(_delta: float) -> void:
	var command: ControllerInput = local_player.input_manager.controller_input
	command.in_menu = menu_open
	if get_window().has_focus() and not menu_open:
		_read_actions(command)
	else:
		command.direction = Vector2.ZERO
		command.pressed = 0

func _read_actions(command: ControllerInput) -> void:
	# ControllerInput uses positive X for left and positive Y for forward.
	command.direction = -Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	command.set_button(Action.JUMP, Input.is_action_pressed(&"jump"))
	command.set_button(Action.BLOCK, Input.is_action_pressed(&"block"))
	command.set_button(Action.PUNCH, Input.is_action_pressed(&"punch"))
	command.set_button(Action.INTERACT, Input.is_action_pressed(&"interact"))
	command.set_button(Action.SPRINT, Input.is_action_pressed(&"sprint"))
	command.set_button(Action.DASH, Input.is_action_pressed(&"dash"))
	for rule: MimicoSimulationMode in RaceState.modes:
		if rule.action != &"":
			command.set_button(rule.button, Input.is_action_pressed(rule.action))
	command.lookup_direction_vector = Vector3.FORWARD

func _peer_left(_id: int) -> void:
	_disconnected()

func _disconnected() -> void:
	if running:
		$HUD/Modes.text = ""
		running = false
		manager.deactivate_script()
		for player: PlayerController in [mint, coral]:
			GameManager.remove_player_controller(player)
			player.input_manager.deactivate()
	peer.close()
	status.text = "Verbindung beendet   ·   Mit F5 neu starten"
