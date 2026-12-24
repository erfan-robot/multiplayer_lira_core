# Kristallrennen + Mimico Portable (PoC 06)

This is a copy of the uploaded game. The original game README still applies. The scene, gameplay, character state layout, Jolt/Godot physics, networking and permissions are unchanged. Only five runtime scripts were adapted. Six generated modules are used on real paths:

| Existing native script | Generated Lira logic used |
|---|---|
| mimico/common/input_manager/mimico_input_history.gd | ClientInputHistory — admission, ACK, retained IDs, batch selection, evicted history |
| mimico/common/input_manager/mimico_input_queue.gd | ServerInputQueue — jitter buffering, warmup, duplicate/future rejection, skipped/held/neutral decision |
| mimico/systems/prediction/mimico_replay_driver.gd | ReplayCoordinator — accept/commit authoritative checkpoints, plan and advance prediction, prior frontier |
| mimico/common/game_state/history/mimico_snapshot_buffer.gd | SnapshotTimeline and AdaptiveSnapshotClock — sorted ticks/capacity, adaptive delay and bracket |
| mimico/common/game_state/history/mimico_rewind_history.gd | RewindPlanner — validate historical tick pair, reject holes |

The generated registry also contains InterpolationService and RewindGuard but they are **not called on live game paths** in this phase. The existing rewind ownership/RTT/origin checks and native vector/quaternion/angle interpolation remain in Godot; we intentionally did not substitute a different policy. Fractional tick bracket adapters distinguish exact ticks from open intervals; they then interpolate with the original float value, not a rounded millitick.

## Engine contract
- Native adapters validate and quantize inputs to the original 29-byte frame. Lira returns IDs and decisions, not device input or vectors. The exported runtime fields remain inspector/read-only-by-convention mirrors; do not mutate them or serialize/reload live queue/history state directly.
- Native code owns snapshot payload bytes, schema/lifecycle/epoch checks, restore, per-tick simulation and visual correction. Only commit the portable replay frontier after a successful native restore/step.
- The original MimicoMovementModel calls MimicoCharacterBodyMotionQuery; the latter still calls CharacterBody3D.move_and_slide and reads resolved position/velocity/floor contact. It is not a custom Lira physics solver.
- Input history strictly rejects already ACKed/non-ascending IDs, unlike the old native history if called outside its usual ordered sampling path.
- If an incoming checkpoint ACK predates an evicted input, prediction pauses instead of replaying a missing prefix. A later valid snapshot covering the lost IDs allows recovery. There is no new network-level explicit resync handshake yet.
- Snapshot insertion uses monotonic elapsed time (a newer tick with an explicitly backward arrival time is rejected). The native old-packet horizon remains local for now.
- Backlog and input history policy limits are Lira constants; original native codec limits must remain aligned. Dynamic settings startup/hold/backlog/delay/capacity are passed to the core.
- No native body state or physics state is assumed identical across engines. No cross-engine deterministic collision replay is claimed.

## Verify
From the toolchain directory run deno task verify (all suites) or deno task test:game (deployed preview plus actual Godot project import and test). The smoke script checks packed inputs, jitter-buffer decisions and checkpoint warmup, native snapshot payload pruning, exact/fractional bracket, historical hits and teleport filters, actual replay and history-loss recovery, actual native floor contact. It does not create two real network peers. The original host/join scene is available for that manual smoke test. Verify under lag/loss and role migration in a subsequent phase.
