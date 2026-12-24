# PoC05.1 verification record

Source files and shared fixtures unchanged from PoC05. Uploaded generated-results(5).zip has full successful TS generation/runtime but Godot executable not found.
Local JS runtime: Node 24.24.0 with type transformation; Deno/Godot unavailable.
- 15 real uploaded IR fixtures: byte-identical GDScript re-emission (line endings normalized for comparison).
- 2 negative/synthetic compiler regression tests + 4 layout tests passed.
- 22 actual generated TS runtime tests passed, including all 585 shared steps, history, replay adapter and network lab through new package exports.
- Network lab produced the same metrics/end state as user's report (119/119).
- Verified all 75 relocated files match uploaded bytes and relative Godot preload references exist.
- Dashboard preview generated from relocated artifacts; no fresh upstream report is included in generated/.
- No Lira/Deno/Godot executable here; fresh upstream regeneration, configure:godot and actual Godot registry compilation/runtime need user verification. 
