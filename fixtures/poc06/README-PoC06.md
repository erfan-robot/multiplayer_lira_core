# Mimico Portable — PoC 06: Kristallrennen integration

**Goal:** Author portable multiplayer policy once in Lira, export it into TypeScript and Godot, and use each engine's own physics. The actual original Kristallrennen project is included as a separate copy under `games/kristallrennen`. No original scene, movement model, physics query, wire format, RPC or game logic was replaced.

## Quick start (Windows / Deno)

Extract the ZIP into a new folder. From its toolchain root (the folder containing deno.json), either copy the working `vendor/Lira` from PoC05.1 or pin the tested revision:
```powershell
git clone https://github.com/mmilad/Lira.git vendor/Lira
git -C vendor/Lira checkout b8df6297eb115b1b4c793c6dcc58b2c96d9f6c59
```

Copy your previous `portable.local.json` or configure Godot again:
```powershell
deno task configure:godot (Get-Alias godot).Definition
deno task verify
```
If no alias exists, use the actual path to your Godot console executable:
```powershell
deno task configure:godot "C:\Tools\Godot\Godot_console.exe"
deno task verify
```

Verify performs the same generation, 21 compiler/layout and 22 TS tests, 585 cross-language cases and both native contract suites, then automatically deploys the generated package, imports the real game and runs its new headless integration test. Import and test failures are recorded independently. The final game marker must read `MIMICO_GAME_INTEGRATION_COMPLETE failures=0`. The test exits automatically. No Node installation is needed for this Deno workflow.

**Try the game without any compiler installation:** the archive contains a byte-identical copy of the eight modules from your successful PoC05.1 generated output, labeled verified-upload-preview. Run `deno task test:game` after configuring Godot to deploy that preview and exercise just the game test. This writes `generated/game-verify-report.json`, not a fresh generation report. Do not run generate without the working Lira checkout, since generation cleans its previous generated artifacts.

**Play:** import `games/kristallrennen/project.godot` with Godot 4.8 (the version in your report); use the original instructions in the copied game's README. F5, host one process, join from the other. The original loopback UDP port is 17483. Play WASD, dash with space, collide with the other player and collect crystals. Close any other copy of the game using the same port first. Open both peer inspectors and watch input queue ACK/missing/skipped, input history pending, replay driver last_ack/last_predicted/replayed_frames and snapshot buffer delay_ticks. Those are mirrors of the generated core or native diagnostics.

After testing:
```powershell
Compress-Archive -Path .\generated\* -DestinationPath .\generated-results.zip -Force
```
Send the report and any visible gameplay issue. A green headless suite is necessary but does not prove real network latency behavior.

## Folder structure
```text
core/                               Lira source + docs
compiler/                           TypeScript/Godot generation support
generated/
  typescript/mimico/                TS exports (index.ts) and domain folders
  godot/mimico/                     GDScript registry and domain folders
  regression/                       (under each language) older probes
  examples/                         (under each language) design pattern examples
  ir/, analysis/                    canonical Lira IR, facts, keywords
adapters/                           generic engine-boundary examples
games/kristallrennen/
  project.godot                     original Godot game
  mimico/common/                    native Resources, protocol and managers
  mimico/systems/prediction/        native movement/replay adapter
  mimico/portable/generated/        deployed core; DO NOT EDIT
  tests/portable_integration.gd      real-game headless integration test
  PORTABLE-INTEGRATION.md            integration map / limitations
tools/deploy-godot.ts                deploy only the Mimico package
fixtures/poc05_1/                   archived actual successful report
```

When changing logic edit `core/*.lira` and corresponding documentation/tests, then:
```powershell
deno task generate
deno task deploy:godot
deno task test:game
```
Or use `deno task verify` for the whole toolchain. The deploy task copies only the generated Mimico package, checks the registry and manifest, and never writes handwritten game files. It tracks prior generated file paths to remove stale deployed files. The generated registry exposes all eight operational modules, while six are actually called in the copied game's live paths.

## Status

PoC05.1 user's report: 15/15 generations, 21 compiler/layout tests, 22 TS tests, 585 Godot shared cases and both Godot contracts passed. The core bytes came from that uploaded report; no upstream code changed in PoC06. Locally the 43 existing compiler and TypeScript tests passed again using Node 24 with a minimal Deno test/file shim, and the nine-file deployment executed against a filesystem shim. Godot and Deno are not installed here, so the real-game test is **not yet run**. This is a staged proof-of-concept, not a production-ready library.
