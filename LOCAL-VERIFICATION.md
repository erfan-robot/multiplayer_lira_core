# PoC07 verification

User PoC06 actual report: all 10 root steps and all 4 game-only steps successful. Godot 4.8 complete; 585 cross-language steps, real Kristallrennen integration with failures=0, original 21+22 Deno tests; core revision b8df6297eb115b1b4c793c6dcc58b2c96d9f6c59.

Local PoC07: 46 tests pass using Node v24.24.0 --experimental-transform-types with minimal Deno.test/readTextFile shims. Seeded transport produced 704 replay calls, 37 input drops, 38 snapshot drops, 90 corrections, 28 stale snapshots, 31 max pending and zero remaining. Call recorder is not a physics model. Core Lira files, generated code, Godot game and existing adapters unchanged. The uploaded outputs match byte for byte (81 generated code/IR/analysis/export files). No Deno, Godot, installed Babylon/Havok packages or browser-native runtime here. Actual native checks, Deno/Vite dependency installation and build not run. See user report under fixtures/poc06.

## GitHub import verification (2026-12-24)

The imported PoC07 source and the checked-in generated preview were tested from a separate clean copy. No core behavior was changed during the repository cleanup.

| Check | Result |
| --- | --- |
| Deno 2.9.10 compiler/layout tests | 21 passed, 0 failed |
| Deno 2.9.10 runtime/orchestration tests | 25 passed, 0 failed |
| Godot 4.8 headless generated conformance | 585 cases, 0 failures |
| Godot native adapter and input ports | 0 failures each |
| Deploy shared Godot preview | 9 files |
| Kristallrennen editor import and headless integration | Import succeeded; 0 integration failures |
| Babylon.js 9.40.0 / Havok 1.3.14 native WASM smoke | 9 checks passed, 0 failures |
| Vite 8.0.16 production build | Succeeded; large-chunk performance warning only |

The Babylon native check used the installed pinned npm dependencies and Deno's manual node-modules mode; automatic Deno dependency resolution was interrupted in the test environment. Browser rendering and fresh generation via the separate Lira compiler checkout were not tested. No browser build artifacts or local runtime dependencies are committed.
