extends MimicoEntity
## Only the score travels across the network. The total determines the next spot.
const WIN: int = 5
const SPOTS: Array[Vector3] = [
	Vector3(0, 0.75, 0), Vector3(-5, 0.75, -3), Vector3(4, 0.75, 3),
	Vector3(5, 0.75, -3), Vector3(-4, 0.75, 3)
]
@export var pickup: Area3D
@export var score: Label
var mint: int = 0
var coral: int = 0
var collected_tick: int = -1

func on_activate_script() -> void:
	pickup.monitoring = authoritative
	_render()

func on_deactivate_script() -> void:
	pickup.set_deferred("monitoring", false)

func _on_body_entered(body: Node3D) -> void:
	if not is_active or not authoritative or maxi(mint, coral) >= WIN:
		return
	var player: PlayerController = body.get_parent() as PlayerController
	if player == null or player.player_body != body:
		return
	if collected_tick == Engine.get_physics_frames():
		return
	collected_tick = Engine.get_physics_frames()
	if player.name == &"Mint":
		mint += 1
	else:
		coral += 1
	mark_dirty()
	_render()

func capture_state() -> Dictionary:
	return {"mint": mint, "coral": coral}

func on_apply_state(data: Dictionary) -> void:
	for key: String in ["mint", "coral"]:
		if not data.get(key) is int or data[key] < 0 or data[key] > WIN:
			return
	mint = data.mint
	coral = data.coral
	_render()

func _render() -> void:
	score.text = "MINT   %d     ·     %d   KORALLE" % [mint, coral]
	pickup.visible = maxi(mint, coral) < WIN
	if not pickup.visible:
		score.text += "     " + ("Mint gewinnt!" if mint == WIN else "Koralle gewinnt!")
	pickup.set_deferred("position", SPOTS[(mint + coral) % SPOTS.size()])
