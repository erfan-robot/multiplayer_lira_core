class_name GameStateData
extends MimicoRuntimeResource
## Live world: stable per-player Resources, never dictionaries masquerading as live state.
## Snapshots/deltas are value copies of this world.
@export var tick: int = 0
@export var epoch: int = 0
@export var players: Dictionary[String, PlayerStateData] = {}

func attach_player(id: String, data: PlayerStateData) -> void:
	if players.get(id) == data:
		return
	players[id] = data
	mark_dirty()

func remove_player(id: String) -> void:
	if players.erase(id):
		mark_dirty()

func clear_players() -> void:
	if not players.is_empty():
		players.clear()
		mark_dirty()

func snapshot() -> Dictionary:
	var projections: Dictionary = {}
	for id: String in players:
		var data: PlayerStateData = players[id]
		if data.valid:
			projections[id] = data.get_wire_snapshot().duplicate(true)
	return {"t": tick, "e": epoch, "p": projections}

## All present IDs are included, even unchanged; missing entity = despawn.
## Every delta is relative to the original keyframe, not the previous delta.
func delta_from(key: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var removed_fields: Dictionary = {}
	for id: String in players:
		var data: PlayerStateData = players[id]
		if not data.valid:
			continue
		var frame: Dictionary = data.get_wire_snapshot()
		var base: Dictionary = key.p.get(id, {})
		var changed: Dictionary = {}
		for field: String in frame:
			if not base.has(field) or base[field] != frame[field]:
				changed[field] = frame[field]
		for field: String in base:
			if not frame.has(field):
				if not removed_fields.has(id):
					removed_fields[id] = []
				removed_fields[id].append(field)
		out[id] = changed
	return {"t": tick, "e": epoch, "d": out, "r": removed_fields}

static func apply_delta(key: Dictionary, delta: Dictionary) -> Dictionary:
	if int(key.get("e", 0)) != int(delta.get("e", 0)):
		return {}
	var result: Dictionary = {}
	var removed: Dictionary = delta.get("r", {})
	for id: String in delta.d:
		var player: Dictionary = key.p.get(id, {}).duplicate(true)
		for field: String in removed.get(id, []):
			player.erase(field)
		player.merge(delta.d[id], true)
		result[id] = player
	return result
