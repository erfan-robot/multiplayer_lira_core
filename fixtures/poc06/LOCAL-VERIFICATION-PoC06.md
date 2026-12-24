# PoC06 verification record

Actual supplied PoC05.1 report at fixtures/poc05_1 (revision b8df6297eb115b1b4c793c6dcc58b2c96d9f6c59): 15/15 generation, 21 compiler/layout, 22 TS runtime, 585 Godot cross-language steps, replay adapter and input ports all pass. Network lab: 18 input drops, 12 snapshot drops, 136 replays, 48 corrections, 27 stale snapshots, server/client 119/119. No changed Lira source.

Local: 43 compiler/layout and TypeScript tests passed using Node 24 --experimental-transform-types with minimal Deno.test/readTextFile shims. Nine-file deploy executed using Node filesystem shim. Godot and Deno unavailable here: actual game import and portable_integration.gd not executed. The report copied into fixtures is historical; no new passing Godot integration result is claimed.
