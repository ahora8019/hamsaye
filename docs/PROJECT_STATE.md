# Hamsaye — Project State

Last reviewed: 2026-12-14  
Repository: `ahora8019/hamsaye`  
Active branch: `development`  
Verified implementation head: `daf3aa81e5846c4a0911e4b994f381f5ff30dff7`  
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
- `rest_in_park`: NPC must be physically present at park and energy must be at or below 0.65; energy recovers by 0.30 (clamped to 1.0), one authoritative action event and personal `performed` memory are recorded. Runtime and Actor presentation tests both passed in full Core CI.
- Runtime ActionExecutor revalidates the current decision ID, suggestion age, active goal, handler registration, precondition and duplicate request ID before dispatch.
- Visual perception with horizontal field of view, range and physics LOS; independent hearing, distance/occlusion attenuation, transient footstep events and bounded per-NPC auditory evidence.
- NPC conversation sessions, player conversation UI/session infrastructure, preservation of original player text and deterministic response-action proposals. Natural-language text generation, speech and LLM integration are not implemented.
- Structural snapshot tests for 2/10/50/100 NPCs. These are not timed performance benchmarks.

## S2 — NavigationAgent3D (complete)

- `NavigationRegion3D` runtime bake consumes explicitly grouped static ground/building collision geometry. The verified scene bake produced 109 polygons and a synchronized shared NavigationServer map.
- `LocationRouteGraph` remains responsible for semantic schedule destinations and high-level route anchors; NavigationAgent3D handles local path following between anchors.
- NPC body layout follows Godot's parent-actor contract: CharacterBody root at ground height; 1.8 m capsule and visual offset upward by 0.9 m; NavigationAgent3D is a direct child of the CharacterBody it steers.
- The baked NavMesh start point was projected 0.5 m above the Body's ground origin. Raising `path_desired_distance` to `max(arrival_radius, 0.75)` allows the Agent to consume that initial voxel waypoint without weakening the final horizontal arrival check.
- Scene integration proves Mina physically traverses school → residential → cafe without teleporting and reports cafe presence only after the body enters the authored region. The autonomous route/action vertical slice then proves `eat_snack` commits only after physical arrival.
- Full Core CI [49373348163](https://github.com/ahora8019/hamsaye/actions/runs/49373348163) passed all 44 configured steps, including NavigationAgent3D integration, Actor integration and the natural route/action test.
- RVO/crowd avoidance remains disabled pending measured crowd performance; runtime NavMesh rebaking is not implemented.

## S4 — Action Execution (first vertical slices complete)

- Both `eat_snack` and `rest_in_park` use the same validated ActionExecutor → SimulationWorld commit boundary.
- Runtime tests prove schedule destination alone is insufficient, correct physical presence is required, the need threshold is checked, and rejected attempts have no authoritative side effects.
- A successful park-rest commit recovers energy, writes one typed event, creates Yui's personal performed memory and completes the linked goal.
- Actor integration verifies the temporary `Eating` and `Resting` feedback labels. Full Core CI [49373348163](https://github.com/ahora8019/hamsaye/actions/runs/49373348163) passed the Runtime and Actor integration suites.

## Current CI and exports

- Core CI [49373348163](https://github.com/ahora8019/hamsaye/actions/runs/49373348163) succeeded on verified implementation head `daf3aa81`: all 44 configured steps passed, including NavigationAgent3D physical travel, autonomous route/action, ActionExecutor, Actor feedback and all existing simulation/social/dialogue/memory tests.
- Web/PWA export [49373348180](https://github.com/ahora8019/hamsaye/actions/runs/49373348180) succeeded on the same head.
- Android Debug APK workflow [49373022685](https://github.com/ahora8019/hamsaye/actions/runs/49373022685) succeeded on the immediately preceding code head `0f76c880`; subsequent changes to `daf3aa81` only adjusted an integration assertion and Worklog. The artifact is debug-signed, not a production release.
- No local Godot editor run, physical-device test, FPS benchmark, thermal test or production release is claimed.

## Known limitations

- Dynamic crowd avoidance/RVO is not active pending measured performance; runtime NavMesh rebaking is not implemented.
- More gameplay actions, long-running action interrupts/cancellation and real-time interaction loops remain future work.
- No natural-language dialogue generator, speech playback, voice recognition or persistent player/NPC conversation memory policy.
- No persistent save/load, deterministic replay, simulation LOD or timed 100-NPC performance benchmark.
- No final character models, production animation set, finished environment art or real-device performance validation.
- The first region remains a greybox; no production-readiness claim is made.

## Immediate next work

1. Add obstacle, unreachable-target, stuck and repath regression coverage to the now-verified S2 navigation layer.
2. Expand S4 with reversible actions such as sit/read/buy food and define interruption/cancellation for longer actions.
3. Extend S3 with object/environment perception and an evidence-to-memory promotion policy while keeping sensing read-only.
4. Implement bounded memory retrieval and deterministic NPC response composition before introducing a language model.
5. Add persistent save/restore and deterministic replay before expanding simulation scale.
6. Replace structural-only scale checks with repeatable timed benchmarks on named hardware.

See [Simulation Core Roadmap](SIMULATION_CORE_ROADMAP.md) for milestones, exit gates and execution order.

## Legacy material policy

The old React/Three.js/TypeScript prototype remains available as historical reference under `src/` and associated Vite files. It is not part of the active Godot game. It is retained pending separate product-owner review. `web/offline.html` and Godot export presets remain active.


### S3 progress — auditory evidence promotion
- Sensory evidence remains short-lived and per-observer; it is not automatically promoted.
- Explicit promotion can create a private `heard` memory only from that observer's active, validated sound evidence. The memory says a sound was heard, not that an inferred physical action definitely occurred.
- This path does not append an authoritative World Event. Visual/object/environment evidence promotion and bounded memory retrieval remain open.
