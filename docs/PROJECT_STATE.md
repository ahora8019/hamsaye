# Hamsaye — Project State

Last reviewed: 2026-12-14  
Repository: `ahora8019/hamsaye`  
Active branch: `development`  
Source review baseline: `4a0d1c0a910d47a6e167f354e810353fbc9abd9a`  
`main` remains untouched at `5e9e501c756206168e379309d3fa6940e1367fa3`.

## Active technology

- Godot 4.4.1, GDScript and GL Compatibility renderer.
- Android and PC are target platforms; iOS/Web remain separate validation targets.
- `src/`, React/Three.js/TypeScript, Vite configuration and the small Vitest prototype are historical material, not the active game runtime.
- `web/offline.html` and `export_presets.cfg` are part of the current Godot Web/PWA export path and remain active.

## Verified foundations

- First Slice greybox, semantic LocationRouteGraph, player CharacterBody3D, third-person camera and keyboard/touch controls.
- Responsive mobile control geometry with bounds/overlap regression tests.
- Shared simulation clock, NPC schedules, simulation coordinator and scene-actor bridge.
- Schedule-aware goal ranking based on need urgency, physical location and current schedule activity. Mina has a cafe/lunch goal; Yui has a park-rest goal.
- Authoritative World Event Log, per-NPC personal memory and provenance-aware validation.
- Proposal-only Decision pipeline with deterministic five-minute planner cadence, interrupt handling, goal lifecycle and defensive snapshots.
- `eat_snack`: Mina must be physically present at cafe; hunger decreases, one authoritative action event is recorded and Mina receives a personal `performed` memory.
- `rest_in_park`: NPC must be physically present at park and energy must be at or below 0.65; energy recovers by 0.30 (clamped to 1.0), one authoritative action event and personal `performed` memory are recorded. Runtime acceptance test passed on current Core CI before the NavAgent step.
- Runtime ActionExecutor revalidates the current decision ID, suggestion age, active goal, handler registration, precondition and duplicate request ID before dispatch.
- Visual perception with horizontal field of view, range and physics LOS; independent hearing, distance/occlusion attenuation, transient footstep events and bounded per-NPC auditory evidence.
- NPC conversation sessions, player conversation UI/session infrastructure, preservation of original player text and deterministic response-action proposals. Natural-language text generation, speech and LLM integration are not implemented.
- Structural snapshot tests for 2/10/50/100 NPCs. These are not timed performance benchmarks.

## S2 — NavigationAgent3D (in progress)

- `NavigationRegion3D` runtime bake consumes explicitly grouped static ground/building collision geometry. Last observed bake produced 109 polygons and a synchronized shared NavigationServer map.
- `LocationRouteGraph` remains responsible for semantic schedule destinations and high-level route anchors.
- Current NPC body layout follows Godot's parent-actor contract: CharacterBody root at ground height; 1.8 m capsule and visual offset upward by 0.9 m; NavigationAgent3D is a direct child of the CharacterBody it steers.
- The integration test requires physical movement from school through residential to cafe; mesh existence, path reachability or waypoint-only movement are not sufficient acceptance evidence.
- Last observed Core CI on this baseline had passed import, smoke, camera, mobile layout, first-slice, route graph, adapter, waypoint movement and ActionExecutor tests. NavigationAgent integration was still running. See [Core CI run 49372396905](https://github.com/ahora8019/hamsaye/actions/runs/49372396905).
- New diagnostics record navigation path points/index, next path position, desired steering velocity, body velocity, floor state and collision count. The current root issue is not closed until this evidence shows physical travel and the full workflow passes.
- RVO/crowd avoidance remains disabled pending measured performance. Runtime NavMesh rebaking is not implemented.

## S4 — Action Execution (first vertical slice)

- Both snack and park-rest use the same validated action boundary.
- Yui's park-rest Runtime test has passed in the current Core CI run, including rejection while schedule destination and physical presence differ, rejection while energy is sufficient, and successful automatic commit at the planner cadence with energy recovery, event, performed memory and goal completion.
- The real Actor's Resting visual cue is covered by the scene-level NPC actor integration test later in the workflow; that step has not yet run because the NavAgent acceptance test is first failing/long-running.

## Current CI and exports

- Core CI run [49372396905](https://github.com/ahora8019/hamsaye/actions/runs/49372396905): Import, smoke, presentation, first-slice, route graph, adapter, waypoint controller and ActionExecutor tests succeeded; NavAgent scene integration is in progress.
- Web/PWA export run [49372396753](https://github.com/ahora8019/hamsaye/actions/runs/49372396753) succeeded on this source baseline.
- Android debug APK run [49372396810](https://github.com/ahora8019/hamsaye/actions/runs/49372396810) is still in progress at review time. It is not a production-signed release.
- No local Godot editor run, physical-device test, FPS benchmark, thermal test or production release is claimed.

## Known limitations

- NavAgent scene integration has not yet passed the physical school-to-cafe acceptance test; dynamic crowd avoidance is not active.
- More gameplay actions, long-running action interrupts/cancellation and real-time interaction loops remain future work.
- No natural-language dialogue generator, speech playback, voice recognition or persistent player/NPC conversation memory policy.
- No persistent save/load, deterministic replay, simulation LOD or timed 100-NPC performance benchmark.
- No final character models, production animation set, finished environment art or real-device performance validation.
- The first region remains a greybox; no production-readiness claim is made.

## Immediate next work

1. Close S2 with real CharacterBody movement through the baked NavigationServer path, then add obstacle/unreachable/stuck regression cases.
2. Finish S4 scene-level confirmation of Yui's Resting feedback and expand with reversible actions such as sit/read/buy food.
3. Extend S3 with object/environment perception and an evidence-to-memory promotion policy while keeping sensing read-only.
4. Implement bounded memory retrieval and deterministic NPC response composition before introducing a language model.
5. Add persistent save/restore and deterministic replay before expanding simulation scale.
6. Replace structural-only scale checks with repeatable timed benchmarks on named hardware.

See [Simulation Core Roadmap](SIMULATION_CORE_ROADMAP.md) for milestones, exit gates and execution order.

## Legacy material policy

The old React/Three.js/TypeScript prototype remains available as historical reference under `src/` and associated Vite files. It is not part of the active Godot game. It is retained pending separate product-owner review. `web/offline.html` and Godot export presets remain active.
