# Hamsaye — Project State

Last reviewed: 2026-12-13
Repository: `ahora8019/hamsaye`
Active branch: `development`
Verified implementation head: `43f21e2913f1abb0841cceec355778eef5efceab`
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
- Physics-backed NPC visual awareness: scans other registered scene actors at a 0.25-second cadence, applies a configurable horizontal distance limit, and rejects observations blocked by physics colliders.
- Each actor stores its latest `current_perception` snapshot with sorted visible NPC ids and per-target distance / line-of-sight evidence.
- Runtime fast-forward processes world updates, actor dispatch, encounters, and autonomous intent evaluation per simulation minute.
- Per-NPC snapshots are reused during autonomous pair evaluation; dispatch avoids copying the full event log.

## Known limitations
- District-region presence is coarse spatial classification, not building-interior detection.
- Visual awareness is omnidirectional (360°); no facing/FOV cone, hearing, light/stealth model, non-NPC object perception, or semantic event understanding exists yet.
- Occlusion uses physics bodies on collision mask 1; colliders on other layers are not considered.
- Waypoint movement has no full obstacle avoidance.
- Dialogue context is not a conversation UI, turn-taking system, or generated dialogue.
- Completed-conversation event API is not yet wired to a player/NPC conversation flow.
- No persistent save/load, deterministic replay, full needs/emotions, simulation LOD, or full-day multi-NPC scenario.
- No final art, character animation, device FPS profiling, or real-device validation.
- Web Preview / Cloudflare deployment is not confirmed; the latest inspected Web Preview run failed.

## Validation evidence
- Core CI run [49152817852](https://github.com/ahora8019/hamsaye/actions/runs/49152817852) completed successfully on P-002; all 20 Godot test scripts passed.
- All 19 Godot steps passed: import, scene smoke, first-slice layout, route graph, location adapter, movement controller, actor integration, shared runtime, web export configuration, simulation clock, schedule agent, SimulationWorld, social interaction, social decision, schedule availability, social runtime integration, autonomous intent scheduler, dialogue context, Event Log, and Memory Agent.
- P-001 RED test commit: `3cd72549`; P-001 implementation commit: `58b0e8b`.
- P-002 RED test commit: `da0631c`; physics-backed awareness implementation: `43f21e2`.
- No local Godot run or real-device run is claimed.

## Immediate next work
1. Keep this core stable; do not begin unrelated features until the product owner approves the next milestone.
2. Extend perception with directional field-of-view and hearing, then connect witnessed events to provenance-aware memory retrieval.
3. Wire a real conversation flow to the completed-conversation event API.
4. Add persistence and deterministic replay before expanding simulation scale.
