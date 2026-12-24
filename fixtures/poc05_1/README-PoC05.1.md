# Mimico Portable — PoC 05.1: structured generated packages

This is a layout-only iteration on the successful PoC05 Lira/TypeScript build. All Lira source files and runtime algorithms are unchanged. Godot remains responsible for native physics just as Babylon.js is responsible for its own physics.

## Setup and verify (Windows, Deno)

Copy your previously working vendor/Lira checkout from PoC05. Or clone and pin:
```powershell
git clone https://github.com/mmilad/Lira.git vendor/Lira
git -C vendor/Lira checkout b8df6297eb115b1b4c793c6dcc58b2c96d9f6c59
```

**Configure Godot once** for this checkout, using the existing PowerShell alias:
```powershell
deno task configure:godot (Get-Alias godot).Definition
deno task verify
```

Without an alias, give the actual console executable:
```powershell
deno task configure:godot "C:\Tools\Godot\Godot_console.exe"
deno task verify
```
The first command validates --version, saves the resolved path to local portable.local.json (ignored by Git). Subsequent shells can run deno task verify without re-setting the alias. Explicit GODOT_EXE overrides the local setting if it was set before. If copying to a new project directory, copy portable.local.json as well or configure again. The script runs only trusted executables; no separate Node installation necessary for the workflow.

Verification builds all modules, runs 21 compiler/layout tests, 22 TS tests, then checks the Godot executable and runs three Godot suites (585 common steps plus replay and input adapter checks). Missing Godot is a reported preflight failure; Godot tests are skipped, not marked as passed. Open generated/dashboard.html after verification. Zip the *whole generated directory recursively* for review:
```powershell
Compress-Archive -Path .\generated\* -DestinationPath .\generated-results.zip -Force
```

## Layout

```text
generated/
  typescript/
    mimico/
      index.ts
      input/
      prediction/
      snapshots/
      lag_compensation/
    regression/
      index.ts
      input/
      prediction/
      snapshots/
    examples/
      index.ts
      entities/
      inventory/
      state_machine/
  godot/
    mimico/
      modules.gd
      input/
      prediction/
      snapshots/
      lag_compensation/
    regression/
      modules.gd
      ...
    examples/
      modules.gd
      ...
  ir/             mirrors each package and area
  analysis/       mirrors each package and area (facts/keywords)
  manifest.json  module -> target path, provenance and status
  report.json    created by fresh generation
  verify-report.json
  dashboard.html
```

The stable TS import is from generated/typescript/mimico/index.ts. The stable native GD registry is generated/godot/mimico/modules.gd. Only the eight operational candidates are in mimico; older simplified prototypes are in regression and game/business examples in examples. For an actual game take the relevant native mimico package, not the entire generated tree. Handwritten transport/physics adapters belong separately (adapters/). The core package is not yet a complete production library.

Change package (mimico, regression, examples) and area in portable.config.json, then deno task generate. Both target paths, package exports and manifest update automatically. Configurable package/area grouping is deliberately bounded to safe names. The Lira source files are still under core/ and the official compiler/IR semantics are unchanged. No general source- or cross-module import generator yet. Generated package index exports and Godot registry paths are relative for relocation; native external adapter imports/preloads must be adjusted if your game installs the package at a different location.

All 15 original Lira modules and 585 test steps remain. The generator cleans only its known files using validated manifest paths; never put manual code under generated/.

## What is actually verified?

- Latest user report (fixtures/poc05): Lira revision b8df6297eb115b1b4c793c6dcc58b2c96d9f6c59, all 15 modules generated, 13 old compiler tests and 22 TS tests passed. Network lab: 18 lost input packets, 12 lost snapshots, 136 replays, 27 stale snapshots; both end state 119. All PoC05 Godot suites could not start: executable missing. PoC04 Godot was verified.
- PoC05.1 ships the 75 exact output files from your report, relocated without modifying the contents. Manifest says verified-upload-preview; no fresh generation report is claimed. New indices/registry files are generated from the configuration. The original report is under fixtures/poc05.
- Here: 15 real IR regression tests, 2 additional compiler tests, 4 layout tests, 22 TS runtime tests (including 585 shared steps and real generated core network lab) passed with Node 24 as the available local test runtime. All 75 files byte-identical and Godot registry references exist.
- Official Deno/Lira re-generation and Godot runtime with new paths/config still need your local run. The native Godot physics/body integration and network transport are later phases.
