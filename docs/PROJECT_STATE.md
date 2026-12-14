# Hamsaye — Project State

Last reviewed: 2026-12-14  
Repository: `ahora8019/hamsaye`  
Active branch: `development`  
Source review base: `b2189364db75ab1440b2ef6ff8f357c242c85c3e`  
`main` remains untouched at `5e9e501c756206168e379309d3fa6940e1367fa3`.

## Active technology

- Godot 4.4.1, GDScript and GL Compatibility renderer.
- Android and PC are target platforms; iOS/Web exports remain separate validation targets.
- `src/`, the React/Three.js/TypeScript files, Vite configuration and their small Vitest test are historical prototype material. They are not the active game runtime.
- `web/offline.html` and `export_presets.cfg` are part of the current Godot Web/PWA export path and must not be confused with the legacy Vite prototype.

## Implemented foundations

- First Slice greybox, semantic LocationRouteGraph, player CharacterBody3D, third-person camera and keyboard/touch controls.
- Responsive mobile control geometry with bounds and overlap regression tests across compact landscape, common phone landscape, wide landscape, desktop-sized and portrait viewports.
- Shared simulation clock, NPC schedules, world coordinator and scene-actor bridge.
- Schedule-aware goal ranking: current activity, physical location and needs influence deterministic goal priority. Mina has a cafe/food goal; Yui has an advisory park-rest goal.
- Authoritative World Event Log, per-NPC personal memory and provenance-aware validation.
- Proposal-only decision pipeline with deterministic planner cadence, interrupt handling, goal lifecycle and defensive snapshots.
- One committed NPC gameplay action: `eat_snack`. It revalidates Mina's physical presence at the cafe, updates hunger, writes one authoritative event and creates a personal performed memory. The actor displays a temporary Eating cue.
- Visual perception with horizontal field of view, range and physics-backed line of sight; independent hearing, distance/occlusion attenuation, transient footstep events and short-lived per-NPC auditory evidence.
- NPC-to-NPC session state, player conversation UI/session infrastructure, preservation of the player's original text, and a deterministic response-action proposal layer. Natural-language response generation, speech and model integration are not implemented.
- Structural snapshot tests for 2/10/50/100 NPCs. These are not measured FPS or runtime-capacity benchmarks.
- Android ARM64 export configuration, debug APK workflow and updater validation foundation.

## In progress — S2 NavigationAgent3D

- `LocationRouteGraph` remains responsible for semantic schedule destinations and high-level route anchors.
- `NavigationRegion3D` runtime baking and `NavigationAgent3D` local path following have been added. Static ground/building collision geometry is explicitly tagged as navigation bake input; dynamic NPC/player bodies are excluded.
- Agent readiness, pending targets, arrival checks, empty/unreachable path detection and bounded stuck/repath diagnostics are implemented.
- Avoidance/RVO remains disabled pending measured crowd-performance evidence.
- Acceptance gate: the scene integration test must prove that Mina physically travels from school to cafe through the baked NavigationServer path. A non-empty mesh alone, or the older waypoint-only route test, is not sufficient.
- On the inspected source HEAD, Core CI run [49247148306](https://github.com/ahora8019/hamsaye/actions/runs/49247148306) had passed import, smoke, camera, responsive layout, first-slice, route graph, adapter and waypoint-controller checks, but was still in the NavigationAgent3D integration step. S2 is not marked complete.

## CI and export status

- Android APK workflow [49247148601](https://github.com/ahora8019/hamsaye/actions/runs/49247148601) succeeded on the inspected source HEAD. It creates a debug APK; this is not a production-signed release and does not substitute for a physical-device test.
- The previous Web Preview attempt [49247145784](https://github.com/ahora8019/hamsaye/actions/runs/49247145784) failed before creating a job. The workflow referenced `secrets.CLOUDFLARE_API_TOKEN` directly in step `if` conditions, which GitHub Actions does not permit. The cleanup replaces that with a dedicated credential-check step and a boolean step output; rerun evidence must come from the new Actions execution.
- A successful CI run proves only the checks actually executed. No local Godot editor run, physical Android/iOS test, FPS benchmark, thermal test or production release is claimed.

## Known limitations

- NavigationAgent3D integration has not yet passed its scene-level physical-movement acceptance test; dynamic crowd avoidance and runtime NavMesh rebaking are not implemented.
- Only `eat_snack` is a committed NPC gameplay action. Yui's rest intent remains advisory.
- No natural-language dialogue generator, speech playback, voice recognition or persistent player/NPC conversation memory policy.
- No persistent save/load, deterministic replay, simulation LOD or timed 100-NPC performance benchmark.
- No final character models, production animation set, finished environment art or real-device performance validation.
- The first region remains a greybox; no production-readiness claim is made.

## Immediate next work

1. Close S2 only after the NavigationAgent3D scene test proves physical school-to-cafe movement and the full Core CI passes.
2. Add obstacle, unreachable-target, stuck and repath regression coverage without weakening the movement acceptance test.
3. Continue Perception and Action Execution integration while keeping proposals separate from authoritative commits.
4. Connect a genuine NPC dialogue response producer and an explicit memory policy without changing the player's text or allowing dialogue helpers to mutate world state.
5. Add persistent save/restore and deterministic replay before expanding simulation scale.
6. Replace structural-only scale checks with repeatable timed benchmarks on named hardware.

## Legacy material policy

The old React/Three.js/TypeScript prototype remains available as historical reference under `src/` and its associated Vite files. It is not part of the active Godot game. It is retained pending a separate product-owner review; this cleanup does not delete or relocate it. `web/offline.html` and the Godot export presets remain active and are retained.
