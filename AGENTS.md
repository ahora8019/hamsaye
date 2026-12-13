# Hamsaye agent and engineering rules

## Repository and branches
- Repository: `ahora8019/hamsaye`.
- All active work goes only to `development`.
- Never commit to `main`.
- Do not create/delete branches, merge, rebase, reset, force-push, or rewrite history without explicit product-owner approval.
- Before every write, read the live `development` SHA and use an expected-SHA lease when moving the ref. Abort if it changed unexpectedly.
- Keep commits small, focused, and reversible.

## Product and ownership
- Product Owner makes product decisions; engineering agents implement and report evidence.
- Godot 4.4.1, GDScript, GL Compatibility are the active stack.
- Legacy React/Three.js/TypeScript files are historical reference; do not delete them without explicit review.
- Keep the first playable region greybox until the product owner approves its visual direction.
- No paid APIs, cloud AI, paid assets, or paid build services without explicit approval.

## Simulation invariants
- NPC schedules describe intended activity/destination, never proof of physical presence.
- Social encounters, interactions, and completed conversations require verified co-presence and valid physical proximity.
- Unknown or unverified presence fails closed. In-transit NPCs are present at no location.
- NPC knowledge is personal and provenance-aware. Never copy one NPC's memory to another.
- A social decision is not automatically a committed event. Only validated committed events enter Event Log and memory.
- Only a specifically completed conversation event may support the `shared_conversation` topic.
- Never add visible or hidden relationship/affection scores.
- AI or dialogue helpers may propose; authoritative world state changes only through validated SimulationWorld APIs.

## Engineering and testing
- Use test-driven development: write a failing regression test, observe RED, implement the smallest fix, then verify GREEN.
- Follow the repository's `.github/workflows/core-checks.yml` commands and Godot 4.4.1.
- Run focused tests and the full suite after behavior changes.
- Never claim tests, builds, exports, deployments, device checks, or benchmarks that did not actually run.
- Distinguish structural complexity checks from measured performance. Do not claim FPS or NPC capacity without profiling on named hardware.
- Preserve deterministic ordering and deterministic simulation behavior.
- Keep scene presentation separate from authoritative simulation logic.

## Documentation and reporting
- Update `AGENT_WORKLOG.md` after each milestone with files, tests, CI evidence, limitations, commit SHA, and next task.
- Keep `docs/PROJECT_STATE.md` aligned with the live branch SHA and verified implementation.
- Keep README status aligned with actual code, not roadmap aspirations.
- Report blockers and incomplete tests explicitly.
