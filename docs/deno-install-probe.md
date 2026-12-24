# MIM-12 — Fresh Deno-only Babylon install probe

Date: 2026-12-24. Source: main at f5891d935cc8dca398d485f267dae53b43b40950.
A disposable depth-1 Git checkout contained no games/babylon/node_modules or
Deno lockfile before the probe. Deno 2.9.10 (stable; Linux x86_64,
V8 15.8.62.23-rusty, TypeScript 6.0.3) was used with a fresh DENO_DIR and the
repository's existing games/babylon/deno.json (nodeModulesDir: auto).
The existing package manifest pins @babylonjs/core 9.40.0,
@babylonjs/havok 1.3.14 and vite 8.0.16.

Command at repository root: deno task babylon:setup (cd games/babylon && deno install).
The disposable cloud probe was bounded by a 60-second timeout to avoid
repeated registry stalls. Observed output:

```text
Task babylon:setup cd games/babylon && deno install
Download https://registry.npmjs.org/@babylonjs%2fcore
Download https://registry.npmjs.org/@babylonjs%2fhavok
Download https://registry.npmjs.org/vite
```

The command did not finish within 60 seconds; timeout exit code 124.
No further resolver diagnostic was emitted, no node_modules or deno.lock
was created, and no tracked source files changed. This records a reproducible
registry-resolution stall in this cloud environment, not evidence that the
package versions are invalid or that installation fails on Windows.
No network restriction was bypassed, no Node/npm CLI was used and no later
native verification was run. Prior successful native/build evidence remains
separate and does not prove a fresh locked install.

MIM-12's investigation acceptance is met (record either success or blocker).
MIM-13 remains in_planning until a real successful Deno install produces
a reviewable lockfile; MIM-14 remains dependent on it. Do not retry the same
unchanged cloud failure repeatedly. A successful Deno-only setup in a normal
registry-accessible environment, or a material environment change, is needed.
