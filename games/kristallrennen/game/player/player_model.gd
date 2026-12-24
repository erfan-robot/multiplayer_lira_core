extends MimicoStateManager
const RaceState: Script = preload("player_state.gd")
static var _schema: StringName = StringName("collector.v1." + String(RaceState.new().layout_id()))

func schema() -> StringName:
	return _schema
