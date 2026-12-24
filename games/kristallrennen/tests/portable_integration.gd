extends SceneTree
## Tests the real game's Resources and its CharacterBody3D physics adapter.
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", label)

func _test_inputs() -> void:
	var history := MimicoInputHistory.new()
	for sequence: int in range(1, 242):
		history.append_frame(MimicoInputFrames.neutral(sequence))
	_check(history.pending.size() == 240 and history.dropped_history == 1, "bounded history")
	_check(history.needs_resync(0) and not history.needs_resync(1), "evicted prefix")
	history.append_frame(MimicoInputFrames.neutral(241))
	_check(history.pending_sequences().size() == 240, "duplicate history ID")
	var ids: Array[int] = []
	for frame: Array in MimicoInputCodec.decode_batch(history.packed_batch()):
		ids.append(int(frame[0]))
	_check(ids == [2, 120, 234, 235, 236, 237, 238, 239, 240, 241], "wire batch")
	history.acknowledge(240)
	_check(history.last_ack == 240 and history.pending.size() == 1 and history.pending[0][0] == 241, "ACK prunes payloads")
	history.reset_values()
	_check(history.pending.is_empty() and history.last_ack == 0, "history reset")

	var queue := MimicoInputQueue.new()
	var checkpoint: Array = MimicoInputFrames.neutral(7)
	checkpoint[7] = 4
	queue.resume_from_checkpoint(checkpoint)
	var command: Array = MimicoInputFrames.neutral(8)
	command[7] = 8
	queue.submit([command, null, command])
	_check(queue.duplicates == 1 and queue.rejected == 1, "queue validation")
	_check(queue.consume()[7] == 4 and queue.consume()[7] == 4, "checkpoint warmup holds buttons")
	_check(queue.consume()[7] == 8 and queue.ack == 8, "queue exact")
	for i: int in range(6):
		var held: Array = queue.consume()
		_check(held[0] == 9 + i and held[7] == 8, "held payload")
	_check(queue.consume()[7] == 0 and queue.ack == 14, "neutral after starvation")
	queue.reset_values()
	queue.startup_ticks = 0
	queue.submit([MimicoInputFrames.neutral(1), MimicoInputFrames.neutral(20)])
	_check(queue.consume()[0] == 20 and queue.skipped == 19 and queue.pending.is_empty(), "backlog skips payloads")
	var excessive: Array = []
	excessive.resize(11)
	queue.submit(excessive)
	_check(queue.rejected == 1, "oversized batch")

func _test_snapshots() -> void:
	var buffer := MimicoSnapshotBuffer.new()
	buffer.max_frames = 3
	var now: int = Time.get_ticks_msec()
	_check(buffer.insert(10, {"value": 10}, now), "first snapshot")
	_check(buffer.insert(12, {"value": 12}, now + 40), "latest snapshot")
	_check(buffer.insert(11, {"value": 11}, now + 41), "out of order snapshot")
	_check(not buffer.insert(11, {}, now + 42), "duplicate snapshot")
	_check(buffer.insert(13, {"value": 13}, now + 60), "snapshot retention")
	_check(buffer.ticks == [11, 12, 13] and not buffer.frames.has(10), "native payload prune")
	buffer.advance(1.0 / 60.0)
	_check(is_finite(buffer.render_tick) and buffer.delay_ticks >= 6.0, "adaptive clock")
	buffer.render_tick = 11.9999
	_check(buffer.bracket() == Vector2i(11, 12), "fractional bracket remains exact")
	buffer.render_tick = 12.0
	_check(buffer.bracket() == Vector2i(12, 12), "exact bracket")
	buffer.reset_values()
	_check(buffer.bracket() == Vector2i(-1, -1) and buffer.newest == -1, "snapshot reset")

func _test_rewind() -> void:
	var history := MimicoRewindHistory.new()
	var world := GameStateData.new()
	var player := PlayerStateData.new()
	player.valid = true
	world.attach_player("p", player)
	world.tick = 10
	history.record(world)
	world.tick = 11
	player.position = Vector3(2, 0, 0)
	history.record(world)
	var sample: Dictionary = history.sample(10.5, world)
	_check(sample.has("p") and sample.get("p", {}).get("pos", Vector3.ZERO).is_equal_approx(Vector3(1, 0, 0)), "rewind native interpolation")
	_check(history.first_sphere_hit(10.5, world, Vector3.ZERO, Vector3.RIGHT, 2.0, 0.1) == "p", "rewind hit")
	world.tick = 13
	history.record(world)
	_check(history.sample(12.5, world).is_empty(), "rewind rejects missing tick")
	player.teleport_id += 1
	_check(history.sample(10.5, world).is_empty(), "rewind rejects old teleport")

func _test_physics() -> void:
	var floor_body := StaticBody3D.new()
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(20, 1, 20)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	root.add_child(floor_body)
	floor_body.position.y = -0.5
	var body := CharacterBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 1.0
	collider.shape = shape
	body.add_child(collider)
	root.add_child(body)
	body.position = Vector3(0, 2, 0)
	var driver := MimicoReplayDriver.new()
	root.add_child(driver)
	driver.configure(body)
	driver.activate_script()
	var history := MimicoInputHistory.new()
	for i: int in range(1, 4):
		history.append_frame(MimicoInputFrames.neutral(i))
	var checkpoint := MimicoSimulationState.new()
	checkpoint.reset_at(body.global_position, 0.0)
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	await physics_frame
	_check(driver.queue_authority(10, 0, driver.model.schema(), checkpoint.capture()), "queue initial checkpoint")
	driver.predict(history, dt)
	_check(driver.last_predicted == 3 and driver.state.step_index == 3, "predict three frames")
	driver.predict(history, dt)
	_check(driver.state.step_index == 3, "no double prediction")
	checkpoint.step_index = 1
	_check(driver.queue_authority(11, 1, driver.model.schema(), checkpoint.capture()), "queue correction")
	history.acknowledge(1)
	driver.predict(history, dt)
	_check(driver.last_ack == 1 and driver.last_predicted == 3 and driver.state.step_index == 3, "rollback and replay")
	_check(driver.last_replay_count == 2 and not driver.queue_authority(10, 0, driver.model.schema(), checkpoint.capture()), "replay count/stale checkpoint")
	_check(driver.state.position.is_equal_approx(body.global_position), "state from actual native body")
	# A missing history prefix cannot be invented from the remaining commands.
	history.acknowledge(3)
	for sequence: int in range(4, 245):
		history.append_frame(MimicoInputFrames.neutral(sequence))
	_check(driver.queue_authority(12, 3, driver.model.schema(), checkpoint.capture()), "queue checkpoint before gap")
	driver.predict(history, dt)
	_check(driver.last_predicted == 3, "evicted history pauses replay")
	checkpoint.step_index = 243
	_check(driver.queue_authority(13, 243, driver.model.schema(), checkpoint.capture()), "queue recovery checkpoint")
	history.acknowledge(243)
	driver.predict(history, dt)
	_check(driver.last_predicted == 244 and driver.state.step_index == 244, "resume when authority covers gap")
	driver.deactivate_script()
	driver.activate_script()
	driver.initialize_authority()
	var input := ControllerInput.new()
	# The real movement model applies gravity; only Godot can stop it on this floor.
	for i: int in range(90):
		await physics_frame
		driver.step_authority(input, dt)
	_check(body.is_on_floor() and driver.state.grounded and body.position.y > 0.3, "native floor collision")
	_check(driver.state.position.is_equal_approx(body.global_position), "authoritative body readback")
	driver.deactivate_script()
	driver.queue_free()
	body.queue_free()
	floor_body.queue_free()
	await process_frame

func _run() -> void:
	_test_inputs()
	_test_snapshots()
	_test_rewind()
	await _test_physics()
	print("MIMICO_GAME_INTEGRATION_COMPLETE failures=", failures)
	quit(1 if failures else 0)
