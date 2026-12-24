# Architecture rules
- Edit core/*.lira for behavior; generated files are disposable.
- Entity: identity and lifecycle. Value object: data and invariants. Manager: owns state and lifecycle. Service: stateless domain operations. Repository: persistence boundary. Adapter: engine or transport integration. These are conventions, not Lira keywords.
- Keep engine APIs outside core. Do not create layers without a concrete responsibility.
- Preserve original behavior unless a change is documented and tested.
- Use readable names, short methods and symbol documentation in core/docs.json.
- Unsupported backend constructs must fail; never silently approximate semantics.
- Record compiler revision, diagnostics and failing minimal examples in REQUIREMENTS.md.
- GDScript backend consumes validated Lira JSON v1/v2 only. Do not add a fallback source parser.
- Preserve actual native physics engines. The portable core orchestrates; engine/game adapters own checkpoint, collision and motion implementation.
- Distinguish compiler validation, backend support, generation and runtime conformance. Never label an unexecuted test as passing.
- Define numeric domain and engine adapter contract; unsupported semantics must not silently lower.

## Shared planning with Plantool
- Use Deno 2 for project tooling. Set up the pinned Plantool package with `deno task plan:setup` when it is not installed; use `deno task plan` for planning commands (no required Node.js runtime).
- Sync the current Git state before reading or modifying the shared plan. Start by inspecting `deno task plan tree`, `deno task plan next`, and `deno task plan context MIM-N` for the relevant key. `REQUIREMENTS.md` and `LOCAL-VERIFICATION.md` are the source evidence, not replacements for the live plan.
- Keep work in planning until scope and acceptance are clear. Claim only the work you are authorized to implement, use a unique agent name (`deno task plan claim MIM-N --agent NAME`), and respect existing claims.
- Record significant decisions, blockers, test results and handoffs in the ticket before ending work. Check acceptance only when verified; use `deno task plan done MIM-N --agent NAME --note "..." --verified "..."` with the actual results. Do not mark unexecuted tests as passing.
- Use Plantool commands instead of editing `.plan/` records by hand. Validate the plan (`deno task plan validate` and `deno task plan check`) and commit plan changes with relevant work. Preserve other contributors' changes; no force pushes, automatic merges or unapproved public disclosure.
- Store no credentials, private notes or local runtime state in the public Git repository. The plan is shared project context, not a grant of permissions.

## Incremental development cycles
- Follow [WORKFLOW.md](WORKFLOW.md) for decomposition, claims, validation, publication and handoffs. Work on one small, ready leaf at a time; split large work into bounded children before editing code.
- Treat a completed investigation separately from a successful prerequisite. Only unlock dependent implementation if its acceptance evidence is actually satisfied. Keep plans and reported results in Git, with no automatic merges or unapproved risky changes.
