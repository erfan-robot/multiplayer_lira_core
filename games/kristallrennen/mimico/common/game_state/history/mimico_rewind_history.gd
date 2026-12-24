class_name MimicoRewindHistory
extends MimicoRuntimeResource
## Compact server transform history. Not a complete rollback physics world.
const Core = preload("res://mimico/portable/generated/modules.gd")
var _planner = Core.RewindPlanner.new()

@export var capacity: int = 16
@export var frames: Dictionary[int, Dictionary] = {}
@export var ticks: Array[int] = []

func record(world: GameStateData) -> void:
	var frame: Dictionary = {}
	for id: String in world.players:
		var data: PlayerStateData = world.players[id]
		if data.valid:
			frame[id] = [data.position, data.yaw, data.generation, data.teleport_id]
	if not frames.has(world.tick):
		ticks.append(world.tick)
	frames[world.tick] = frame
	while ticks.size() > maxi(2, capacity):
		frames.erase(ticks.pop_front())
	# History changes every simulation tick; no listener notifications for the ring itself.

func sample(tick: float, current: GameStateData) -> Dictionary:
	if not is_finite(tick):
		return {}
	# Only select IDs in Lira. Native interpolation uses the exact float tick,
	# not a rounded millitick timestamp.
	var whole: int = floori(tick)
	var request_milli: int = whole * 1000 + (0 if tick == float(whole) else 500)
	var pair: Array[int] = _planner.sample_ticks(ticks, request_milli)
	if pair.is_empty():
		return {}
	var a: int = pair[0]
	var b: int = pair[1]
	var first: Dictionary = frames[a]
	var second: Dictionary = frames[b]
	var result: Dictionary = {}
	for id: String in first:
		if not current.players.has(id) or not current.players[id].valid:
			continue
		var old: Array = first[id]
		var live: PlayerStateData = current.players[id]
		if old[2] != live.generation or old[3] != live.teleport_id:
			continue
		var next: Array = second.get(id, old)
		var position: Vector3 = old[0]
		var yaw: float = old[1]
		if old[2] == next[2] and old[3] == next[3]:
			position = position.lerp(next[0], tick-a)
			yaw = lerp_angle(yaw, next[1], tick-a)
		result[id] = {"pos": position, "yaw": yaw}
	return result

## Server-side broad hit check against historical player centers. The caller owns
## action validation and effects. A negative result never mutates live bodies.
func first_sphere_hit(tick: float, current: GameStateData, origin: Vector3, direction: Vector3, reach: float, radius: float, excluded_id: String = "") -> String:
	if reach <= 0.0 or radius <= 0.0 or not origin.is_finite() or not direction.is_finite() or direction.length_squared() < 0.000001:
		return ""
	var frame: Dictionary = sample(tick, current)
	var ray: Vector3 = direction.normalized()
	var best_distance: float = reach + radius
	var best_id: String = ""
	for id: String in frame:
		if id == excluded_id:
			continue
		var center: Vector3 = frame[id]["pos"]
		var along: float = clampf((center - origin).dot(ray), 0.0, reach)
		if center.distance_squared_to(origin + ray * along) > radius * radius:
			continue
		if along < best_distance or (is_equal_approx(along, best_distance) and id < best_id):
			best_distance = along
			best_id = id
	return best_id

func reset_values() -> void:
	frames.clear()
	ticks.clear()
	mark_dirty()
