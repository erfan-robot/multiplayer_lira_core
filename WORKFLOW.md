# Mimico incremental development workflow

This workflow coordinates people and coding agents through the repository's Plantool plan. The scheduled Dot is a worker, not a second source of truth. Git `main` and `.plan/` are the shared record. Use Deno 2; no separate Node.js runtime is required.

## One bounded cycle

1. Sync the exact current `main` revision and check for other people's work. Load `AGENTS.md`, `.plan/`, the relevant `REQUIREMENTS.md` sections and the ticket context. Do not select work from an old chat or stale checkout.
2. Run `deno task plan next`. Select one ready leaf ticket whose objective and acceptance are explicit. Prefer work that removes a blocker for other tickets, then high priority. Do not start a second ticket in parallel or claim work owned by another person or agent.
3. If the work is large or ambiguous, do **planning only** this cycle: split into 2–5 small children with observable outcomes, explicit acceptance criteria, why, source references and dependencies. A leaf should fit one short focused session (normally 15–30 minutes) and one testable change or piece of evidence. Keep implementation tickets `in_planning` until their prerequisites and design decisions are resolved. Do not mark the parent complete merely because it was split.
4. Claim the selected leaf with `deno task plan claim MIM-N --agent Dot --lease 120`, record a short start note, validate the plan and publish the claim as a plan-only commit so it is visible to other checkouts.
5. Implement the smallest reversible improvement that meets the acceptance criteria. For a test or investigation, record actual reproducible evidence; do not make unrelated behavior changes. Keep Lira the authoritative policy and physics engine-specific. Preserve the existing Deno-only workflow.
6. Run focused regression checks and the relevant project verification command. Inspect the complete diff, ensure no secrets, generated caches or local files are included, and verify that the acceptance criteria are actually met. Use `deno task plan ticket check MIM-N N` for observed results. Record an explicit distinction between tests run, tests skipped and blockers.
7. Complete the leaf with `deno task plan done MIM-N --agent Dot --note "..." --verified "..."`, including evidence and changed file references. Review parent criteria and dependent tickets. Promote a successor from `in_planning` to `todo` only when its prerequisite evidence is genuinely satisfactory and its scope is approved and clear. For a small authorized, validated change, publish a narrowly scoped non-force commit with code, evidence and plan together. Large, risky or cross-cutting changes require a proposed design or review before implementation/merge.
8. Re-read GitHub's published state to confirm the final status and commit. Report the meaningful result and stop the cycle. `deno task plan next` supplies the next cycle's candidate; it is not permission to change everything automatically.

## When work cannot finish

- If the environment blocks a required test or dependency, record the exact blocker in the ticket, do not claim the test passed, and release the lease. Use `in_planning` plus a descriptive blocker label to prevent repeated failed attempts. A bounded investigation may be completed if its explicit acceptance is to produce either proof or a reproducible blocker, but that does **not** make a dependent implementation ready.
- If a ticket is too big, create child tickets and keep the parent open. Avoid duplicate tasks by searching the plan first. No uncontrolled backlog expansion or repeated decomposition of the same item.
- If a change requires an architecture decision, broader external permissions, new spending, destructive operations, or actions in other repositories, stop at a proposal and ask the project owner. No force pushes, automatic merges, deployments or unrequested external communications. Existing upstream issues/requests are evidence, not permission to act on another repository.
- If `main` changes while working, do not overwrite it. Fetch the new state, reconcile non-conflicting plan changes, and safely retry or hand off. Never use a stale claim, old branch head or unrelated approval as authorization.
- If no ready, authorized and achievable work remains, pause work and report the next blocked decision once rather than repeatedly running empty cycles.

## Owner visibility

Each published claim and outcome is independently visible in the GitHub history. The local Plantool UI is updated after `git pull` (reload the browser if needed). The command `deno task plan tree` shows parent/child hierarchy; `deno task plan next` shows the currently ready leaf work. The plan stays public because the repository is public; store only project-safe content.

The initial work decomposition is MIM-4 → MIM-12 → MIM-13 → MIM-14 and MIM-9 → MIM-15 → MIM-16. The latter is design-only until the wire contract is reviewed, not a commitment to implement a new protocol.
