# Lira requirements / capability backlog
Status: documented ≠ locally verified. Do not file as missing until reproduced against pinned Lira revision.

| Priority | Requirement | Status / acceptance |
|---|---|---|
| P0 | Custom IR backend API | Current API documents read-only consumers, no plugin API. Emit GDScript from validated IR with node diagnostics. |
| P0 | Integer types and bounds | Define integer/float distinction and overflow behavior; sequence values must remain exact. |
| P0 | Classes, properties, methods | Documented; verify this PoC builds. |
| P0 | List mutation, slicing, loops | Documented subset; verify this PoC and efficient queue operations. |
| P0 | Cross-target conformance | Same fixtures and errors in both runtimes. |
| P1 | Documentation preservation | README says comments not preserved. Preserve symbol docs through IR and output. |
| P1 | Interfaces and dependency injection | Interfaces documented; GDScript mapping needs design and tests. |
| P1 | Generic classes | Generic functions documented, generic classes not supported in cited DSL. Test reusable History[T]. |
| P1 | Bytes and bitwise operations | Verify codec needs against latest revision; byte buffers, endian, unsigned widths. |
| P1 | Modules and imports | Project resolution documented; GDScript mapping pending. |
| P2 | Architecture roles | Prefer external metadata for Entity, ValueObject, Manager, Service, Repository, Adapter; no new syntax needed unless semantics require it. |
| P2 | Formatting and source maps | TS maps documented; add GDScript maps and stable formatting. |

References: https://github.com/mmilad/Lira/blob/main/docs/conversion-api.md and https://github.com/mmilad/Lira/blob/main/docs/planning/keyword-dsl-v0.md

## PoC 03 capability probes (unverified upstream)
- [ ] LIRA-031: compile all seven modules independently; attach report.json and compiler revision.
- [ ] LIRA-032: inspect actual JSON IR for classes, assignments, arrays, calls, comparisons and loops; define a versioned backend contract.
- [ ] TOOL-033: replace source emitter with IR visitor; reject unknown nodes, test each node kind.
- [ ] TOOL-034: shared test vectors pass in Deno and Godot; extend with property checks and randomized sequences.
- [ ] LIRA-035: interfaces/ports, constructors, generics, enum and module imports: minimal repro for each, no assumption of absence.
- [ ] TOOL-036: method documentation and native naming on both targets, with symbol-aware renaming.
- [ ] MIMICO-037: full payloads, jitter buffer warmup/backlog/hold, snapshot interpolation, replay and rewind; compare against original reference.
- [ ] TOOL-038: factory/repository/strategy templates and architecture validation; currently roles are metadata only.

## PoC 04 — updated with real IR evidence

| ID | Owner | Status | Acceptance / gap |
|---|---|---|---|
| TOOL-033 | portable | implemented for subset | Seven actual uploaded IR files (v1 and v2) generate GD; fail closed on unknown node/field/version. Further nodes require new fixtures. |
| LIRA-040 | upstream investigation | observed | Mixed JSON versions for similar class modules. Document compatibility policy and expose an explicit requested IR version. |
| LIRA-041 | upstream investigation | open | Numeric types: exact int vs float, safe bounds, division, index/slice semantics and consistent errors. Current workaround: per-module profile and valid-domain contract. |
| LIRA-042 | upstream investigation | open | Stable extension point for external native backend (versioned IR schema, symbol resolution, diagnostics/source spans). |
| LIRA-043 | upstream investigation | open | Interfaces, typed DTOs, constructors, generic collections, imports: capture actual compiler fixtures before expanding. Do not call unsupported until checked. |
| LIRA-044 | upstream investigation | open | First-class documentation in canonical IR; summary/parameter/return text and symbol attachment. Current workaround sidecars. |
| TOOL-045 | portable | partial | Common test cases and report, runtime verify on Deno/Godot pending. New float/list parameter probes pending local compiler. |
| TOOL-046 | portable | partial | Optional facts/keywords targets probed separately; resolveProject and symbolsOf need verified API signatures and multi-module fixtures. |
| TOOL-047 | portable | open | Architecture role validation beyond configuration labels; no engine references; real import dependency graph. |
| MIMICO-048 | portable core | partial | Replay frontier/snapshot admission and plan, timeline/rewind guards; actual new compiler tests pending. Complete payload history, server jitter queue, replay correction smoothing, resync, full transform rewind, rate limits and packet loss tests still needed. |
| MIMICO-049 | platform | open | Wire protocol/codec, delta compression; native bytes, bounds/endianness, bitflags and golden packets in both targets. |
| MIMICO-050 | platform | partial | Native adapter contract + call-trace tests; actual engine body adapters, checkpoint semantics and physics-world integration are game-specific. |
| TOOL-051 | portable | open | Dashboard using analysis/test reports, not a second compiler. |

Requirements marked upstream investigation are candidates, not verified Lira defects. Record revision, minimal source, IR, expected/observed behavior and target diagnostics before filing.

## PoC 05 — actual evidence and further gaps
| ID | Owner | Status | Evidence / next acceptance |
|---|---|---|---|
| TOOL-033 | portable | verified subset | User PoC04: 11/11 Lira->TS->IR->GD modules; actual JSON v1/v2, all Godot 151 cases and native replay contract pass. |
| LIRA-041 | upstream investigation | partially verified | Float scalar division and typed list parameters compile and run in PoC04; still need first-class integer types, bounded overflow, binary codecs. |
| TOOL-046 | portable | verified targets | Actual facts/keywords output for 11/11; dashboard extracts symbol APIs and operation counts from real JSON. Cross-module resolution, architecture dependency validation and symbolsOf still pending. |
| MIMICO-052 | portable core | new, pending run | Full server queue decision policy; compare golden ordering/ACK/hold/backlog/duplicates/future limits and reset cases in both languages. |
| MIMICO-053 | portable core | new, pending run | Client history overflow and resync detection; native payload stores preserve exact retained input bytes/values. |
| MIMICO-054 | portable core | new, pending run | Adaptive render clock and rewind sample availability, exact/adjacent only. Motion/hit adapters still native. |
| TOOL-055 | portable | partial | New else-branch emission and float decimal probes in real upstream source; actual results needed. |
| TOOL-056 | portable | open | Profile bounded array copies and payload cache pruning; generic collections/ring buffer API for production. |
| MIMICO-057 | portable core | open | Replay smoothing correction at previous frontier; carry schema/generation/lifecycle per snapshot. Explicit network checkpoint exchange for history loss. |
| MIMICO-058 | integration | open | Real transport and physics adapter on Kristallrennen Godot and a Babylon.js equivalent; golden packet format, delta compression, real latency/jitter tests. |
| TOOL-059 | portable | implemented initial | Local self-contained build dashboard (read-only generated reports); real editor/playground integration still pending. |

Verified facts are pinned to b8df6297eb115b1b4c793c6dcc58b2c96d9f6c59 and Godot 4.8 as reported by user. Unverified items are not upstream defects until reproduced. 

## PoC 05.1 — structured package layout and latest evidence
- TOOL-060 implemented: config-driven package/area layout shared by both targets, separate IR/analysis, manifest and generated package entrypoints; tests check duplicate names, path traversal, move consistency, stale exports and cleanup ownership. 75 actual user outputs relocated byte-for-byte; local TypeScript network lab works with the new entrypoints.
- TOOL-061 implemented: persist Godot executable in ignored portable.local.json via configure:godot and preflight version; skip Godot suites clearly on executable failure. Needs user's Windows run.
- MIMICO-052 through 054 and TOOL-055 verified for **Lira and TS** in user's PoC05 report: 15/15 generations, 13 compiler, 22 TS tests, successful network lab. Godot PoC05 runtime remains pending because executable was not found (not a GDScript failure). Do not mark new PoC05/05.1 Godot suites passed until actual execution.
- TOOL-062 open: multi-module Lira dependencies and generated import lowering; release packaging with native engine adapters and real game integration.

## PoC 06 — real engine integration
- PoC05.1 user report confirms TOOL-060/061, all 15 modules, 21 compiler and 22 TS tests, 585 Godot steps, both Godot adapter suites pass. See fixtures/poc05_1. This supersedes prior pending Godot status.
- MIMICO-058 partial: five original Godot adapters now call six of the eight generated operational modules in actual game paths. Real-game headless test and manual peer play still pending. Native Godot physics/codec/hit queries retained.
- TOOL-063 implemented (pending Deno execution): deploy package via manifest, registry validation, and prior owned-file tracking; separate native game project. No handwritten scripts overwritten by generation.
- MIMICO-064 partial: snapshot and rewind bracket ID adapters preserve open intervals and original native float interpolation. Add float-aware bracket APIs or generic comparable tick domain upstream when feasible; avoid quantizing physics.
- MIMICO-065 open: explicit checkpoint request/resync handshake on prolonged loss, session epoch and authority transfer tests. Current recovery relies on later valid ACK covering evicted IDs.
- MIMICO-066 open: codec schema and protocol goldens shared across TS/Godot, delta/keyframe compression, real ENet and Babylon transport adapters. Preserve native vector and collision behavior.
- MIMICO-067 open: performance under many players; benchmark generated list allocations and native payload pruning against original and optimize data structures without semantic drift.
- MIMICO-068 open: real Babylon.js integration using its own selected physics API; no engine-independent collision solver. Port only native adapter contract and share the generated core.

## PoC07 — second engine
- MIMICO-058: Godot real-game checkpoint complete; user verified original game startup and headless tests (all ten root report steps). Babylon native execution still pending.
- MIMICO-068 partial: Babylon PhysicsCharacterController port with separate Havok worlds, actual browser lab, headless native checks and in-process seeded transport. Three dependency-free orchestration tests pass; native body/graphics and Vite build need local confirmation.
- MIMICO-069 open: true binary cross-engine packet schema, actual browser/server transport, compatibility/golden vectors; no network protocol assumed by the lab.
- MIMICO-070 open: production checkpoint contract for dynamic physics and visual correction across engines; measure native controller recreate overhead, deterministic within-engine replay for dynamic world and authoritative effects.
- TOOL-064 partial: Deno-only local Babylon install and Vite build tasks; exact top-level versions pinned, Deno-generated transitive lockfile must be captured after successful installation.
- MIMICO-071 open: real two-peer test and authoritative server-side lag compensation with action validation; visual historical sample is not a hit-validation engine.
