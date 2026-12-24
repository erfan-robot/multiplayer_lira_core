# Current input and snapshot payload inventory (MIM-15)

**Baseline:** `multiplayer_lira_core` at `28ad5b068eff7bfeb1e135bd7c367bf2d31ae708`, PoC07. This is a read-only inventory of existing contracts, not a proposed universal packet format. It informs MIM-16; there is no new wire implementation in this change.

## 1. Portable scheduling contract

The shared [architecture](../ARCHITECTURE.md) separates policy (Lira) from payload validation/transport and native motion/checkpoints. The reusable TypeScript envelope in [replay_session.ts](../adapters/typescript/replay_session.ts) is `Command<I> { sequence: number; payload: I }` and `AuthoritySnapshot<S> { tick: number; ack: number; state: S }`. `I` and `S` are engine-specific. The native caller is responsible for validation and scheduling at a fixed simulation boundary.

| Confirmed policy | Source |
| --- | --- |
| Input sequence/ACK validated by TS ports as integral `0..2147483647`; commands must be unique and ascending for replay. Client append requires sequence newer than last ACK and highest sampled. | [input_ports.ts](../adapters/typescript/input_ports.ts), [replay_session.ts](../adapters/typescript/replay_session.ts), [client_history.lira](../core/client_history.lira) |
| Pending client history 240; batches at most 10. Server rejects negative/out-of-domain sequences, duplicates and more than 120 ahead of ACK; startup 2, hold 6, maximum backlog 12 (defaults). | [client_history.lira](../core/client_history.lira), [server_input_queue.lira](../core/server_input_queue.lira) |
| Server consume returns mode, authoritative ACK sequence and source sequence (warmup 0, exact 1, held 2, neutral 3); these are internal decisions, not a wire header. | [server_input_queue.lira](../core/server_input_queue.lira), [input_ports.ts](../adapters/typescript/input_ports.ts) |
| Snapshot tick must increase for replay acceptance; ACK must not decrease. Timeline permits unique nonnegative out-of-order ticks, sorts them and retains 90 by default. | [replay_coordinator.lira](../core/replay_coordinator.lira), [snapshot_timeline.lira](../core/snapshot_timeline.lira) |
| Integer modules assume safe integral arithmetic in the JS domain, valid indices and bounded capacities; float modules assume finite values. Tick/sequence wraparound is not implemented. | [ARCHITECTURE.md](../ARCHITECTURE.md), [portable.config.json](../portable.config.json) |

## 2. Babylon/Havok lab (in-process typed objects)

- [contracts.ts](../games/babylon/src/contracts.ts): input payload `{ x: number, z: number, sprint: boolean }`; `input()` rejects nonfinite axes and normalizes their vector to length at most one. `BodyState` consists of `position` and `velocity`, each a finite three-number tuple. Tick rate is 60 Hz (`DT = 1/60`). The body contract is only a static-arena checkpoint, not a general restorable dynamic world.
- [lab.ts](../games/babylon/src/lab.ts): uplink sends arrays of `Command<PlayerInput>` every second tick when input is pending; downlink sends `{tick, ack, state}` every third tick. [transport.ts](../games/babylon/src/transport.ts) delivers the original typed local payload objects via seeded loss/delay/jitter. There are no sockets, bytes, wire headers, entity IDs, epoch/generation or negotiated schema in this lab.
- [snapshots.ts](../games/babylon/src/snapshots.ts): `Snapshot` aliases `AuthoritySnapshot<BodyState>`; the native map retains position/velocity and the generated timeline/clock selects presentation samples. The fractional tick is mapped to a milli-tick bracket discriminator; original floating tick drives interpolation. Rewind history stores positions for a diagnostic marker, not a network request or authoritative validation.

## 3. Godot/Kristallrennen input value and existing native codec

[ControllerInput.to_array](../games/kristallrennen/mimico/common/input_manager/controller_input.gd) publishes a nine-field independent array. [MimicoInputFrames.validate](../games/kristallrennen/mimico/common/input_manager/mimico_input_frames.gd) checks its shape and value types, normalizes movement/look and clamps forces. [MimicoInputCodec](../games/kristallrennen/mimico/common/input_manager/mimico_input_codec.gd) currently encodes one command as exactly 29 bytes using Godot `PackedByteArray` operations. The fields below are existing Godot values, **not** a proposed common encoding:

| Array field | Local value / validation | Existing codec bytes |
| --- | --- | --- |
| `tick` (command sequence) | integer 0..2147483647 | 0–3, `u32` |
| `direction` | finite Vector2, clamp components to [-1,1] and limit length to 1 | 4–7, two `s16` |
| `lookup_direction` | finite Vector2, same normalization | 8–11, two `s16` |
| `lookup_direction_vector` | finite Vector3, clamp then normalize or fallback `Vector3.FORWARD` | 12–17, three `s16` |
| `digital_direction` | finite Vector2, same normalization | 18–21, two `s16` |
| `force_left`, `force_right` | finite number, clamp [0,1] | 22,23, `u8` each |
| `pressed` | integer 0..0xffffffff, 32-bit mask | 24–27, `u32` |
| `in_menu` | boolean | 28, `u8` 0 or 1 |

Axes quantize via `round(clamp(value,-1,1)*32767)` and decode by dividing by 32767; force values scale by 255. `decode_batch` accepts nonempty whole 29-byte records up to 10 frames and rejects invalid flag bytes. The native queue calls frame validation and passes valid sequence IDs to Lira. Previous simulated mask and derived button-edge state are local, not separate transmitted fields. See [input_manager.gd](../games/kristallrennen/mimico/common/input_manager/input_manager.gd) for the actual Godot RPC: a tick batch includes transfer generation and `PackedByteArray`, sent unreliable on channel 1, with source/authority and rate checks; a legacy path sends the validated array reliably. This Godot-specific encoding has not been specified as a cross-engine wire contract.

## 4. Godot presentation snapshots and prediction checkpoint are separate

- World state [game_state_data.gd](../games/kristallrennen/mimico/common/game_state/game_state_data.gd): keyframe `{t: tick, e: epoch, p: player-ID -> projection}`; delta `{t, e, d: player-ID -> changed-fields, r: player-ID -> removed-fields}` relative to the original keyframe. All present IDs appear; absent ID represents despawn. Apply rejects epoch mismatch.
- [player_state_data.gd](../games/kristallrennen/mimico/common/game_state/player_state_data.gd) projection keys: `pos` and `vel` native Vector3, `yaw` float, `state` string, `ack` input ACK, `look` native Vector3, `generation`, `teleport`, `sr` sync revision. It merges the game's [PlayerData.SYNC_PROPS](../games/kristallrennen/mimico/player/player_controller/player_data.gd): team, spectator, current_spirit, HUD/flight/visibility/transparency/dash/stun/punch/block/talk flags, custom flags dictionary, and state. These are game-specific typed dictionaries, not serialized common binary fields.
- [game_state_manager.gd](../games/kristallrennen/mimico/common/game_state/game_state_manager.gd): keyframe and baseline ACK use reliable channel 2; deltas are unreliable-ordered channel 3, full fallback and prediction state unreliable channel 3. `_receive_deltas` includes baseline tick; the manager only sends deltas to acknowledged baseline peers when enabled.
- Separate prediction envelope from [server_simulation.gd](../games/kristallrennen/mimico/common/game_state/server_simulation.gd) contains player ID, tick, epoch, ACK, generation, schema ID and native `PackedByteArray` payload. [client_view.gd](../games/kristallrennen/mimico/common/game_state/client_view.gd) checks epoch, player, local ownership/mode and generation before handing it to the [replay driver](../games/kristallrennen/mimico/systems/prediction/mimico_replay_driver.gd), which also checks schema ID, tick/ACK ordering and checkpoint validity. The current [reference model schema](../games/kristallrennen/mimico/systems/prediction/mimico_simulation_model.gd) is `mimico.base.v1`.
- The current [native simulation state](../games/kristallrennen/mimico/systems/prediction/mimico_simulation_state.gd) checkpoint is exactly 45 bytes: position xyz float32 (0–11), velocity xyz float32 (12–23), yaw float32 (24–27), step index u32 (28–31), pressed mask u32 (32–35), dash remaining u32 (36–39), cooldown remaining u32 (40–43), and flags byte (44; bit 0 grounded, bit 1 blocking). Restore checks exact length, finite floats and flags ≤3 before applying. This is tied to the reference locomotion model; it is not the Babylon BodyState or a full world checkpoint.

## 5. Open contract questions for MIM-16 (not confirmed behavior)

1. Decide common envelope fields/versioning, identity, epoch/generation, ACK and packet type; establish which fields are common vs optional game payload/schema-specific. Do not equate the Babylon single-controller lab with the richer Godot game state.
2. Specify byte order, signed/unsigned widths, quantization rounding/normalization, reserved bits, maximum bytes/frame/array counts, finite-value handling and session reset/wrap behavior; verify real encoder/decoder behavior with shared golden bytes. The current Godot codec uses native encode/decode calls; this inventory does not establish a portable endian or rounding contract.
3. Decide whether keyframes/deltas, prediction checkpoints and input messages carry distinct schema IDs and whether a shared fixed envelope can reference engine-specific payloads. Validate IDs, source, versions and lengths before mutating history; explicitly handle missing baselines and discontinuities.
4. Design explicit resync/checkpoint request and recovery after missing retained inputs, and clarify reliable vs unreliable transport choices independently of Godot RPC. Dynamic-body/contact restoration stays engine-specific; do not make uniform physics or validated historical action claims from the diagnostic lab.

Verification of this inventory: inspected the cited definitions in the committed baseline. No runtime, codec, generated core or transport behavior changed. The previous MIM-5 verification is separate evidence; no new native/browser tests were required for this documentation-only task.
