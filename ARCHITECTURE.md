# Mimico Portable — engine ownership contract

## Goal
One Lira multiplayer core, native engine physics. No shared physics engine, no custom collision solver, no requirement that Jolt/Godot and Havok/Babylon.js behave identically. Prediction is approximate; the authoritative state wins.

## Fixed tick boundary

| Owner | Responsibility |
|---|---|
| Generated core | sequence history, monotonic server tick/ACK, replay plan, prediction frontier, timeline selection, rewind guards, interpolation weight |
| Native integration | scheduling at the engine's fixed simulation boundary, decoded input/snapshot validation, body state capture/restore, collision/movement queries, physics stepping, rendering, transport, event delivery |
| Game | movement and abilities, permitted actions, scoring, entity-specific snapshot schema, effects and server-side validation |

An RPC or WebSocket handler queues a validated authority snapshot; never rewind a live world from that callback. At a controlled sim tick:
1. Ask ReplayCoordinator.can_accept_snapshot(tick, ack).
2. Native port validates and restores state (including relevant gameplay, movement and engine state). Failure leaves state unchanged.
3. Commit snapshot metadata, prune acknowledged commands in InputHistory, compute plan_steps for pending sequences.
4. Execute one native step for each selected command; advance the frontier only after success. No irreversible actions or signals during prediction/replay.
5. Present local corrected/predicted results; remote entities use the snapshot timeline and native interpolation, not local input prediction.

The session adapters implement steps 1–4 except payload/ACK history ownership, which belongs to the caller. Carry schema ID, generation and teleport identity with authority snapshots. A bounded history that dropped unacknowledged commands requires explicit resync handling (not implemented in this PoC). Input order is strictly ascending; no sequence wraparound yet. Do not mix multiple session owners or re-enter the port.

## Native ports

TypeScript: implement PhysicsPort<Snapshot, Input> in adapters/typescript/replay_session.ts for your Babylon.js character controller. In Godot, pass an Object implementing restore(snapshot) and simulate_tick(input, dt_seconds, replaying) to adapters/godot/replay_session.gd. Those methods delegate to the real engine-owned body, game movement model and motion queries. The test doubles only record calls. They are NOT replacement physics implementations.

Example signatures (adapt to your game and actual engine API):

- Godot: restore moves the existing CharacterBody3D to validated checkpoint transform, restores velocity and gameplay fields. simulate_tick delegates to the existing Mimico movement model and MimicoCharacterBodyMotionQuery; the native physics loop must support multiple replay steps safely. Do not call move_and_slide blindly in arbitrary process callbacks or step the whole live world once per entity.
- Babylon.js: restore updates the native body/controller transform and its actual physics state, then simulateTick invokes the game's existing Havok/controller integration using its supported fixed-step workflow. Babylon may have game-specific character controllers. Do not step the full live physics world repeatedly from per-entity replay.
- Render interpolation uses render timestamp brackets/alpha from the portable core; interpolate Vector3/quaternions with native APIs. A teleport or generation change must snap rather than blend.

Native physics may require a separate prediction body, historical collision proxies, query-only stepping, or a supported checkpoint API. Capturing just position/velocity is often insufficient to restore dynamic rigid-body contacts. The adapter owns this limitation. Server snapshots must correct divergences. Cross-engine interoperability additionally needs a shared protocol and compatible gameplay rules; this PoC doesn't supply either.

## Lag compensation vs compression
Lag compensation is server-side historical query of a validated action; use the rewind guard, retained server snapshots and native collision or hit queries. Do not mutate live bodies to perform historical queries without a safe restore. Delta compression is a separate wire-format concern (not implemented).

## Numeric policy
Per-module numberMode is explicit: int maps Lira number to GDScript int, float maps scalar number to float. TS uses number in both. Integer modules accept only safe integral values and arithmetic staying within JS safe range; list indices must be valid/nonnegative; positive bounded capacities and nonnegative 31-bit tick/sequence numbers are the intended domain. GDScript native index/slice behavior outside that domain is not equivalent to Lira TS errors. Float modules use finite numbers and avoid division by zero. No automatic universal type guarantee. Strict typed IR emitter rejects unrecognized declarations/operations/modifiers.

## PoC 05 — Input and native payload boundary

ClientInputHistory and ServerInputQueue are the next operational algorithms (separate from the original simplified regression probes).
- ClientInputHistory returns IDs/batch indices and tracks the highest evicted ID. Native ClientInputPort stores arbitrary immutable input payloads against these IDs. Use core.needs_resync(authoritativeAck) before restoring a valid snapshot; when true the retained commands cannot reconstruct the missing prefix. Request an explicit new session checkpoint; flush and reset session/history together.
- ServerInputQueue returns [mode, ack, last_sequence]: warmup=0, exact=1, held=2, neutral=3. Native ServerInputPort owns payload mapping and reconstructs an envelope for the game input model, including the authoritative ACK sequence. Warmup reuses the checkpoint input; neutral comes from a game-specific factory. Validate schema/identity/sequence/payload before submit, and enforce packet byte/count limits before decoding. Match original queue startup/hold/backlog settings (2,6,12). On engine failure after a consume decision, resynchronize; this PoC does not implement transactional server physics rollback.
- AdaptiveSnapshotClock receives tick rate, monotonic milliseconds, dt, and an exponential blend value (native elementary math, not physics). RewindPlanner selects exact/adjacent historical ticks. Native payload store resolves the selected transforms; RewindGuard checks generation/teleport discontinuity. A server-owned rewind query must use validated action time and safe historical shapes. No client-authoritative hit decisions.

No gameplay state or physics model is embedded in the generator. The network laboratory uses an integer checksum-like test double specifically to prove ordering, input retention and replay after lossy/reordered delivery. It is not a custom physics engine and does not model actual rigid-body behavior.

## PoC 05.1 — packaging boundary

The Lira files and algorithms remain unchanged. Set package and area in portable.config.json:
- mimico = deployable candidate multiplayer core (8 modules)
- regression = legacy simplified proofs (4 modules)
- examples = independent game/application examples (3 modules)

Each package has an automatically generated TS index.ts and GDScript modules.gd. Native adapters depend on stable package entrypoints, not individual area paths. The GD registry uses relative preloads; copy the full package together, and adjust an external adapter preload if installing at a different root. No class_name globals are injected. Cross-module Lira dependency/import lowering is still a separate requirement. The test runner and dashboard use generated/manifest.json as the path map. IR and analysis are build artifacts, not runtime package dependencies.

The generator removes only validated, known output files from the previous manifest and current registrations. It does not recursively delete generated directories. Move/rename via configuration, not by manually moving generated files. All files under the generated tree are disposable; handwritten adapters remain outside. A missing target is excluded from that package's entrypoint; dependent adapters will correctly fail if required symbols are absent.

## PoC06: actual game deployment
The game copy under games/kristallrennen uses the generated package from mimico/portable/generated/modules.gd. Native Resources mirror generated state for compatibility with the game's managers and inspector. The deploy tool reads the generation manifest, validates its eight modules and writes only the dedicated generated subtree. See games/kristallrennen/PORTABLE-INTEGRATION.md for the live call map and deliberate native boundaries. PoC06 does not move game-specific locomotion or collision resolution to Lira.

## PoC07: second engine
`games/babylon` imports the exact same generated TypeScript core and the existing generic input/replay adapters. The local lab composes native BodyPort, server/client fixed-tick driver, a simulated transport, snapshot presentation and a server rewind probe. BabylonCharacter implements BodyPort via Havok PhysicsCharacterController; Babylon scenes/worlds are isolated, renderer is presentation only. The test-double suite records calls without moving bodies; native smoke suite calls actual Havok, separately verified. See games/babylon/INTEGRATION.md.
