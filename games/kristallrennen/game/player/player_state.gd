extends MimicoModeState
## One line per mode. The first is the default, the second is the pause overlay.
static var modes: Array[MimicoSimulationMode] = [
	preload("states/movement.gd").new(),
	preload("states/in_menu.gd").new(),
	preload("states/flying.gd").new(),
	preload("states/sneaking.gd").new(),
]

func _init() -> void:
	# The six original actions in game.gd occupy bits 0 through 5.
	setup(modes, 1, 0b111111)
