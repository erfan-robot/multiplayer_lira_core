# Mimico Portable — PoC 07: Godot + Babylon.js

One Lira multiplayer core, generated TypeScript and GDScript. Each engine has its own physics. This iteration adds a playable Babylon.js/Havok lab alongside the unchanged working Kristallrennen project.

## Shared project plan (Plantool)

The shared plan is versioned in [`.plan/`](.plan/). The [incremental development workflow](WORKFLOW.md) describes how work is split, claimed, tested and handed off. The plan complements [REQUIREMENTS.md](REQUIREMENTS.md) and [LOCAL-VERIFICATION.md](LOCAL-VERIFICATION.md). It records goals, tickets, decisions, dependencies, acceptance criteria and actual test evidence. Use Deno 2; no separate Node.js installation or global npm CLI is needed.

From the repository root, install the pinned planning tool once and open the plan:

```powershell
deno task plan:setup
deno task plan tree
deno task plan next
deno task plan serve
```

Open http://127.0.0.1:4000/ for the local web UI. The web server is optional; the CLI works independently. The one-time setup requires registry access and installs only into ignored `node_modules/`. The command runs Plantool through Deno's npm compatibility and only permits network access to the local UI port. The optional semantic search/indexing is not part of this setup.

For shared work, sync the repository first and inspect a ticket with `deno task plan context MIM-3`. Use the ticket acceptance criteria, claim a ready task with your agent name, and record actual tests and commit evidence before marking it done. Commit `.plan/` alongside relevant code or in an explicit plan-only commit so the next checkout has the same state. Do not edit the database records manually or store secrets/private notes in this public repository.

## 1. Run the new Babylon lab with Deno (Windows)

Clone or extract into a new directory. Open PowerShell in the repository root (where `deno.json` is). This repository includes a **verified preview** of the exact generated core from the successful PoC06 report. No Lira install is needed to try that preview. The generated source preview and the Godot deployment are intentionally tracked; local build caches and verification reports are ignored.

```powershell
deno task babylon:setup
deno task babylon:dev
```

Deno installs the pinned npm libraries for the browser: Babylon.js 9.40.0, Havok 1.3.14 and Vite 8.0.16. Internet access is required on the first setup; no separate Node.js installation or global npm is required. Use a recent Deno 2 version. Vite serves only localhost. Open http://localhost:5173/ while the dev task is running. Stop it with Ctrl+C.

Press WASD or the arrow keys to move; hold Shift to sprint. Go toward the central wall to observe actual native collision response. The lab displays:
- Mint: the immediately predicted client character.
- Purple: server's real live native position, displayed via an explicit diagnostic shortcut, not a received packet.
- Orange: delayed/interpolated snapshot presentation.
- Blue: server rewind sample point (diagnostic, not a hit query).

Switch between the three network profiles: local, WLAN and unstable. The two independent Havok worlds run inside one process with deterministic packet delay, jitter, loss and reordering. No real network sockets yet. Pause or reset the session, watch the live ACK, pending-input count, replay steps, drops, jitter, render delay and rewind marker. Raw rollback distance is the displacement to the older checkpoint before replay, not the final visual correction error.

## 2. Verify native Havok

```powershell
deno task babylon:verify
```

Runs the actual Havok WASM native smoke checks in Babylon NullEngine, then the Vite production build. Native checks write `generated/babylon-native-report.json` (true tests, not mock physics), and the build writes `games/babylon/dist/`. Expected marker: `MIMICO_BABYLON_NATIVE_COMPLETE failures=0`.

Alternatively open the browser lab and click **Physik testen**, then **Report speichern**. The browser test uses the same native smoke function as the Deno CLI. Save the downloaded `babylon-browser-report.json`. A failed headless initialization does not imply the browser is broken; the two reports identify their respective results. Test with both if feasible.

## 3. Continue to regenerate from Lira

Copy the existing `vendor/Lira` or pin the previously successful revision:
```powershell
git clone https://github.com/mmilad/Lira.git vendor/Lira
git -C vendor/Lira checkout b8df6297eb115b1b4c793c6dcc58b2c96d9f6c59
```
Copy your working portable.local.json or configure Godot again:
```powershell
deno task configure:godot (Get-Alias godot).Definition
deno task verify
```

The root `verify` maintains the previous Godot pipeline and now includes three additional dependency-free Babylon orchestration tests (21 compiler/layout + 25 runtime). The browser imports generated/typescript/mimico/index.ts directly via the existing TypeScript adapters; no separate duplicated TS deployment and nothing manually copied from generated code. Godot deployment still uses the dedicated generated subtree. No new Lira source or generated output changes were made in PoC07. Rebuild the browser after new generation if using a production build.

Run the optional Babylon native/build pipeline separately after dependency setup:
```powershell
deno task babylon:verify
Compress-Archive -Path .\generated\* -DestinationPath .\generated-results.zip -Force
```
Send this report ZIP and the browser report (if generated). The Godot project remains at `games/kristallrennen/project.godot`.

## Folder structure
```text
core/                               authoritative Lira policy
compiler/                           Lira IR to Godot + layout utilities
generated/
  typescript/mimico/                shared TS package
  godot/mimico/                     shared GDScript package
adapters/
  typescript/input_ports.ts          reusable payload and sequence adapters
  typescript/replay_session.ts       native engine port contract
  godot/                            generic Godot port examples
games/
  kristallrennen/                   confirmed working PoC06 (unmodified)
  babylon/
    src/contracts.ts                native input/body value types
    src/transport.ts                seeded in-process transport impairment
    src/lab.ts                      fixed-tick engine/transport orchestration
    src/snapshots.ts                native payloads + generated timeline/rewind
    src/arena.ts                    actual Havok controller, static collider arena
    src/native-smoke.ts             true native floor, wall, replay tests
    src/main.ts                     browser UI / rendering / input
    tools/native-check.ts           Deno native test entrypoint
tests/babylon_lab_test.ts            engine-independent call-trace/loss tests
fixtures/poc06/                     actual successful PoC06 report
```

## Verification / scope

**Repository import verification:** see [LOCAL-VERIFICATION.md](LOCAL-VERIFICATION.md#github-import-verification-2026-12-24) for the later Deno, Godot, Havok and production-build checks.

Your PoC06 report confirms all ten root stages (and all four game-only stages), 15 generations, 21 compiler/layout tests, 22 TS tests, 585 Godot shared cases, replay/input ports and actual Kristallrennen integration. The warning about missing history in the game smoke is intentional and tests later ACK recovery. All 81 generated code, IR and analysis/registry files are byte-identical to this upload; editor-generated UID files are not included in the preview.

PoC07 locally: 46 tests pass on Node 24 with a minimal Deno test/file shim, including 3 new Babylon orchestration tests. The seeded scenario produced 704 replay steps, 37 input packet drops, 38 snapshot drops, 90 corrections, 28 stale snapshots, pending=0, maximum pending=31. The local test double only records calls and does **not** solve any physics. Deno, Godot, Babylon and Havok execution are unavailable in this environment, so actual browser rendering, native Havok checks and Vite bundle are **not yet run**. Native code uses the documented API, not invented collision math.

Read [games/babylon/INTEGRATION.md](games/babylon/INTEGRATION.md) for precise limitations and architecture, and REQUIREMENTS.md for open work.
