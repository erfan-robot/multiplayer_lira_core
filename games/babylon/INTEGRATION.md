# Babylon integration boundaries

## Common logic
All eight generated operational modules are used on the Babylon lab paths: ClientInputHistory and ServerInputQueue via reusable input ports, ReplayCoordinator via ReplaySession, SnapshotTimeline/AdaptiveSnapshotClock/InterpolationService via SnapshotView, and RewindGuard/RewindPlanner via RewindHistory. Lira makes sequence and sampling decisions; native TypeScript stores payloads, dispatches steps to bodies and presents images. RewindGuard's historical window is used; its generation/teleport check is not needed in this single-session static arena. The Godot copy uses six modules as before.

Two independent scenes and Havok plugin instances contain identical static geometry. The server advances a native controller once per fixed tick. The predicting controller restores the authoritative native position/velocity and advances through the outstanding commands selected by the generated ReplayCoordinator. Native character controller recreation clears contact caches at correction. The only application movement policy is normalized directional input, speed and desired vertical velocity (as in standard character-controller usage). Havok handles swept collision and floor contact via its controller. No custom collision engine, no custom solver, no guarantee of identical physics between Godot and Babylon.

## Scope / decisions
- Simplified arena with one player and static colliders, not a port of Kristallrennen's gameplay. WASD/Shift sprint differs from its dash state machine.
- Simulated seeded transport in one page, not a WebSocket/WebRTC/ENet connection. Messages are typed local payload objects, not shared binary packets.
- Server uses Babylon NullEngine even in browser. It has a separate Havok world from the displayed client scene. Static bodies only; do not extend to dynamic bodies/platforms without explicit world checkpoint semantics and fixed physics stepping.
- The purple live authority marker intentionally reads server state from shared process memory for diagnostics. Orange is the actual delayed snapshot path. Blue is a historical server location estimated by RTT+render delay; not authoritative hit validation or rewind of live physics.
- Checkpoints contain position and velocity in a static world. Recreating the controller discards contact cache; full dynamic-world resynchronization, character-controller memory, performance and irreversible effects are not production-ready.
- The native controller is recreated at accepted snapshots, intentionally conservative for this PoC. Benchmark and explore native reset APIs with real profiling before using in a production game.
- The browser currently displays the raw corrected native position, not the Godot-specific visual smoothing layer. Raw rollback metric is pre-replay distance to the older checkpoint, not final error.
- No explicit checkpoint request protocol yet; a history gap stalls prediction until a subsequent server ACK covers lost history. Normal lab profiles stay within the bounded history.
- Browser and Deno tests are provided, but actual native Havok execution and Vite build still require the user's environment. No npm dependencies are bundled.

## API sources
- Babylon character controller: https://doc.babylonjs.com/features/featuresDeepDive/physics/characterController/
- Babylon controller API: https://doc.babylonjs.com/typedoc/classes/_babylonjs_core.PhysicsCharacterController
- Native Havok setup: https://doc.babylonjs.com/features/featuresDeepDive/physics/havokPlugin/
- Deno Vite workflow: https://docs.deno.com/examples/vite_tutorial/
