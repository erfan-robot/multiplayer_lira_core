class_name PlayerActionTimerData
extends MimicoRuntimeResource
## Countdown state; integer physics ticks, no Timer Nodes and no real-time callbacks.
@export var tick_rate: int = 60
@export var remaining_ticks: Dictionary[String, int] = {}
@export var cooldown_ticks: Dictionary[String, int] = {}
@export var duration_overrides: Dictionary[String, int] = {}

func active(action: String) -> bool:
	return remaining_ticks.get(action, 0) > 0

func cooling_down(action: String) -> bool:
	return cooldown_ticks.get(action, 0) > 0

func seconds_to_ticks(seconds: float) -> int:
	return maxi(1, ceili(maxf(0.0, seconds) * tick_rate))

func configure(rate: int) -> void:
	rate = maxi(1, rate)
	if tick_rate != rate:
		tick_rate = rate
		mark_dirty()

func set_action(action: String, ticks: int, cooldown: int) -> void:
	remaining_ticks[action] = maxi(1, ticks)
	if cooldown > 0:
		cooldown_ticks[action] = cooldown
	else:
		cooldown_ticks.erase(action)
	mark_dirty()

func stop_action(action: String) -> void:
	if remaining_ticks.erase(action):
		mark_dirty()

## A cooldown begins after the action, not in the same tick it finishes.
## Output lists are caller-owned, reused by the timer controller.
func advance(actions: Array[String], finished: Array[String], cooled: Array[String]) -> void:
	begin_update()
	for action: String in actions:
		if active(action):
			var remaining: int = remaining_ticks[action] - 1
			if remaining <= 0:
				remaining_ticks.erase(action)
				finished.append(action)
			else:
				remaining_ticks[action] = remaining
			mark_dirty()
		elif cooling_down(action):
			var remaining: int = cooldown_ticks[action] - 1
			if remaining <= 0:
				cooldown_ticks.erase(action)
				cooled.append(action)
			else:
				cooldown_ticks[action] = remaining
			mark_dirty()
	end_update()

func reset_values() -> void:
	if remaining_ticks.is_empty() and cooldown_ticks.is_empty() and duration_overrides.is_empty():
		return
	remaining_ticks.clear()
	cooldown_ticks.clear()
	duration_overrides.clear()
	mark_dirty()

func capture_state() -> Dictionary:
	return {"rate": tick_rate, "remaining": remaining_ticks.duplicate(),
		"cooldowns": cooldown_ticks.duplicate(), "overrides": duration_overrides.duplicate()}

## No action completion signals during restore. The same dictionaries and Resource survive.
func restore_state(source: Dictionary) -> void:
	begin_update()
	configure(int(source.get("rate", tick_rate)))
	_restore_dictionary(remaining_ticks, source.get("remaining", {}))
	_restore_dictionary(cooldown_ticks, source.get("cooldowns", {}))
	_restore_dictionary(duration_overrides, source.get("overrides", {}))
	end_update()

func _restore_dictionary(target: Dictionary[String, int], source: Dictionary) -> void:
	if target == source:
		return
	target.clear()
	for key: Variant in source:
		target[String(key)] = int(source[key])
	mark_dirty()
