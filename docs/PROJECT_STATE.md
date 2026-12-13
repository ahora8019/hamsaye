# Hamsaye — Project State

Last reviewed: 2026-12-14
Repository: `ahora8019/hamsaye`
Active branch: `development`
Reviewed head: `a527549a0c7ef720d2af23cb568e666fb4060784`
Protected baseline: `main` remains untouched at `5e9e501c756206168e379309d3fa6940e1367fa3`.

## Active technology
- Godot 4.4.1, GDScript, GL Compatibility renderer.
- Android and PC are target platforms; iOS remains unverified.
- Legacy web prototype is historical reference, not the active game engine.

## Implemented foundations
- First-slice greybox and waypoint route graph.
- Third-person player movement and camera foundation.
- Shared simulation clock and schedule agents.
- Shared NPC runtime and scene actor bridge.
- Event log and personal event-derived memories with provenance.
- Deterministic social decision, interaction, encounter, and autonomous-intent foundations.
- Evidence-aware dialogue context proposal; no natural-language generation.
- Per-NPC snapshots and structural snapshot metrics.
- Scene-reported NPC presence with route-anchor arrival detection; unknown/unverified presence fails closed.
- Runtime fast-forward now processes world updates, actor dispatch, encounters, and autonomous intent evaluation per simulation minute.

## Known limitations
- Route-anchor proximity is a temporary presence resolver, not NavMesh or general perception.
- Waypoint movement has no full obstacle avoidance.
- Dialogue context is not a conversation UI, turn-taking system, or generated dialogue.
- Completed-conversation event API is not yet wired to a player/NPC conversation flow.
- No persistent save/load, deterministic replay, full needs/emotions, simulation LOD, or full-day multi-NPC scenario.
- No final art, character animation, device FPS profiling, or real-device validation.
- Web Preview / Cloudflare deployment is not confirmed; the latest previously inspected Web Preview run failed.

## Current validation
- A pre-follow-up Core CI run on `a760c1f` passed the 19 existing Godot test suites.
- New regression tests were committed first at `2139bc2`; CI reached the simulation-world suite and failed, confirming the new unverified-presence assertion.
- Runtime and validation fixes followed in `a8fe602` and `a527549`.
- CI for the latest head must complete successfully before this follow-up is marked complete. Until then, status is **verification pending**.
- No local Godot run is claimed in this review.

## Immediate next work
1. Confirm latest Core CI result and fix any failures before adding features.
2. Review runtime batch-vs-stepped parity and actor physical-arrival tests.
3. If CI passes, audit the resulting diff and update this file with exact run IDs.
4. Only then resume the next approved Hamsaye milestone.
