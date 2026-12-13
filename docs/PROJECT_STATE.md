# Hamsaye — Project State

Last reviewed: 2026-12-13
Repository: `ahora8019/hamsaye`
Active branch: `development`
Verified code head: `e0c927bd525774c2ad01fac381854e07c80b1c15`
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
- Scene-reported NPC presence with route-anchor arrival detection; unknown/unverified presence fails closed.
- Runtime fast-forward processes world updates, actor dispatch, encounters, and autonomous intent evaluation per simulation minute.
- Per-NPC snapshots are reused during autonomous pair evaluation; dispatch avoids copying the full event log.

## Known limitations
- Route-anchor proximity is a temporary presence resolver, not NavMesh or general perception.
- Waypoint movement has no full obstacle avoidance.
- Dialogue context is not a conversation UI, turn-taking system, or generated dialogue.
- Completed-conversation event API is not yet wired to a player/NPC conversation flow.
- No persistent save/load, deterministic replay, full needs/emotions, simulation LOD, or full-day multi-NPC scenario.
- No final art, character animation, device FPS profiling, or real-device validation.
- Web Preview / Cloudflare deployment is not confirmed; the latest inspected Web Preview run failed.

## Validation evidence
- Core CI run [49149802132](https://github.com/ahora8019/hamsaye/actions/runs/49149802132) completed successfully on the verified code head.
- All 19 Godot steps passed: import, scene smoke, first-slice layout, route graph, location adapter, movement controller, actor integration, shared runtime, web export configuration, simulation clock, schedule agent, SimulationWorld, social interaction, social decision, schedule availability, social runtime integration, autonomous intent scheduler, dialogue context, Event Log, and Memory Agent.
- The RED regression test commit was `2139bc2`; the latest runtime snapshot reuse change is `e0c927b`.
- No local Godot run or real-device run is claimed.

## Immediate next work
1. Keep this core stable; do not begin unrelated features until the product owner approves the next milestone.
2. Build the next perception layer to replace the route-anchor presence resolver.
3. Wire a real conversation flow to the completed-conversation event API.
4. Add persistence and deterministic replay before expanding simulation scale.
