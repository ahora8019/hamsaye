# Hamsaye — Project State

Last reviewed: 2026-12-13
Repository: `ahora8019/hamsaye`
Active branch: `development`
Verified implementation head: `269bccd9a9a9a67d08b0009c7126183e127794e5`
Latest documentation snapshot before this correction: `7809c5c7175fa27b47e55c7e49494f1dc490d93a`
`main` remains untouched at `5e9e501c756206168e379309d3fa6940e1367fa3`.

## Active technology
- Godot 4.4.1, GDScript, GL Compatibility renderer.
- Android and PC are target platforms; iOS remains unverified.
- Legacy React/Three.js/TypeScript files are historical reference, not the active game engine.

## Implemented foundations
- First-slice greybox and waypoint route graph.
- Third-person player movement and camera foundation.
- Shared simulation clock and schedule agents.
- Shared NPC runtime and scene actor bridge.
- Event Log and personal event-derived memories with provenance.
- Deterministic social decision, interaction, encounter, and autonomous-intent foundations.
- Evidence-aware dialogue-context proposal; no natural-language generation.
- Per-NPC snapshots and structural snapshot metrics.
- NPC physical presence resolved against authored X/Z district regions; unknown/outside-region presence fails closed.
- Physics-backed NPC visual awareness: scans other registered scene actors at a 0.25-second cadence, applies a configurable horizontal distance limit and 120-degree directional field of view, and rejects observations blocked by physics colliders.
- Each actor stores its latest `current_perception` snapshot with sorted visible NPC ids and per-target distance / line-of-sight evidence.
- Runtime fast-forward processes world updates, actor dispatch, encounters, and autonomous intent evaluation per simulation minute.
- Per-NPC snapshots are reused during autonomous pair evaluation; dispatch avoids copying the full event log.

## Known limitations
- District-region presence is coarse spatial classification, not building-interior detection.
- Directional visual awareness uses a 120° horizontal field of view for scene actors; the legacy `scan` API remains omnidirectional for compatibility. Hearing, light/stealth, non-NPC object perception, and semantic event understanding do not exist yet.
- Occlusion uses physics bodies on collision mask 1; colliders on other layers are not considered.
- Waypoint movement has no full obstacle avoidance.
- Dialogue context is not a conversation UI, turn-taking system, or generated dialogue.
- Completed-conversation event API is not yet wired to a player/NPC conversation flow.
- No persistent save/load, deterministic replay, full needs/emotions, simulation LOD, or full-day multi-NPC scenario.
- No final art, character animation, device FPS profiling, or real-device validation.
- Web Preview / Cloudflare deployment is not confirmed; the latest inspected Web Preview run failed.

## Validation evidence
- Core CI run [49155014707](https://github.com/ahora8019/hamsaye/actions/runs/49155014707) completed successfully after P-003 directional FOV; all 20 Godot test scripts and import validation passed.
- The 20 Godot test scripts passed, including perception range/occlusion, directional front-vs-side/rear filtering, invalid FOV rejection, movement-facing alignment, and independent awareness refresh by Mina and Yui. Import and scene validation also passed.
- P-001 RED test commit: `3cd72549`; P-001 implementation commit: `58b0e8b`.
- P-002 RED test commit: `da0631c`; physics-backed awareness implementation and actor integration: `2b714fe`.
- P-003 RED test commit: `e1b68f7`; directional FOV implementation: `cdfd495`; final test-typing correction: `269bccd`.
- No local Godot run or real-device run is claimed.

## Immediate next work
1. Keep this core stable; do not begin unrelated features until the product owner approves the next milestone.
2. Add hearing as a separate sensory channel with acoustic obstruction tests; only then define how witnessed/heard evidence can enter provenance-aware memory retrieval.
3. Wire a real conversation flow to the completed-conversation event API.
4. Add persistence and deterministic replay before expanding simulation scale.


## Directional NPC visual awareness — P-003 — 2026-12-13

- Added `scan_directional` with a horizontal facing-cone test based on the observer body's forward axis. The default scene-actor field of view is 120 degrees; invalid values (zero, negative, non-finite, or above 360 degrees) fail closed.
- Preserved the existing `scan` API as an omnidirectional 360-degree compatibility wrapper. Scene NPC actors now use the directional API.
- NPC movement turns the actor's forward axis toward its current horizontal travel direction, using angle interpolation rather than an instantaneous snap.
- Perception remains read-only: it does not create events, write memories, or mutate SimulationWorld. Range and physics line-of-sight checks remain independent gates.
- Test-first evidence: Core CI [49154784775](https://github.com/ahora8019/hamsaye/actions/runs/49154784775) failed on the explicit missing directional-scan contract before implementation. An initial implementation run exposed a GDScript test type-inference error; the test was corrected with an explicit Vector3 annotation.
- Final Core CI [49155014707](https://github.com/ahora8019/hamsaye/actions/runs/49155014707) passed all 20 Godot test scripts and import validation.
- Limitations: no hearing/acoustic obstruction, light or stealth model, non-NPC object sensing, semantic event recognition, memory integration, or device performance profiling. The 120-degree cone is a provisional gameplay default, not a final character-specific tuning system.
