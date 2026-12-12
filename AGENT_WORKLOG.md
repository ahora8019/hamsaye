# Agent Worklog

## Current handoff — 2026-12-12

- **Project:** Hamsaye
- **Branch:** `development` only. Never commit to `main`.
- **Branch-head policy:** inspect the live `development` ref before every continuation; do not rely on a pinned SHA from this note.
- **Engine:** Godot 4; GDScript is the active game runtime.
- **Product Owner decision — geography:** hybrid geography: comparatively level central urban area, a waterway in part of town, gentle residential slopes, and green hills at the edge.
- **Product Owner decision — editions/lifecycle:** plan two editions on one shared core: Public Edition and Private Edition. Characters can progress from adolescence through young adulthood into adulthood; the world and relationships continue after marriage or other milestones. Any mature-only content is restricted to canonically verified adults and the Private Edition. Marriage alone is not proof of adulthood. This is a product/architecture decision, not an implemented feature.
- **Product Owner decision — first slice:** Option C (Green Wedge and Connected Loop) selected. Provisional arrangement: school/courtyard anchor, residential block west, shopping/café street east/south-east, green wedge and hills north/north-east, connected pedestrian loop, reserved water corridor south.
- **Still undecided:** exact waterway route/type, hill placement/elevation, final town dimensions, street widths, climate, and detailed district geometry.
- **Current world implementation:** procedural Option C greybox builds the school, four homes, café, bookshop, green wedge, pedestrian loop, waterway reserve, and outer hills. Buildings have collision; paths remain visual strips over the continuous ground collider. No navmesh or physical path barriers yet.
- **Route graph:** `scripts/world/location_route_graph.gd` is attached to `FirstSlice/LocationRouteGraph`. It defines stable IDs and provisional world-space anchors for school, residential, cafe, bookshop, and park; provides bidirectional neighbor lookup and deterministic breadth-first route finding. This is a lightweight destination graph, not Godot NavigationServer navigation.
- **NPC location adapter:** `scripts/world/npc_location_adapter.gd` is attached to `FirstSlice/NpcLocationAdapter`. It converts an NPC schedule snapshot's `location_id` into a validated world-space target and, when an origin is supplied, a route. Missing or unknown destinations/origins are rejected. This does not move NPCs or run navigation.
- **NPC movement controller:** `scripts/world/npc_movement_controller.gd` is a reusable `CharacterBody3D` controller. It accepts a resolved adapter destination, follows graph waypoint positions, skips the current-location waypoint, stops inside an arrival radius, rejects invalid destinations, and uses `move_and_slide()` for collision-aware movement. This is waypoint locomotion, not obstacle avoidance or NavigationServer pathfinding. No NPC scene is wired to it yet.
- **Acceptance tests:** route graph, NPC location adapter, and NPC movement controller tests live under `tests/godot/`. Movement test verifies school-to-park desired velocity, arrival stopping, and invalid destination clearing. Its red-phase CI run failed before the controller existed; green phase passed after implementation.
- **Latest full CI:** run [49020728224](https://github.com/ahora8019/hamsaye/actions/runs/49020728224) completed successfully, including Godot import, smoke, layout, route graph, NPC location adapter, NPC movement controller, clock, schedule, simulation world, event log, and NPC memory tests.
- **Design documents:** `docs/EDITION_AND_LIFECYCLE_ARCHITECTURE.md` and `docs/FIRST_SLICE_LAYOUT_OPTIONS.md`.
- **Next task:** create a minimal NPC scene and wire the schedule → location adapter → movement controller chain with an integration test. Then improve player traversal and mobile touch camera controls. Do not claim navmesh/pathfinding or real-device verification unless implemented and tested.
- **Constraints:** no paid asset generation without explicit approval; do not claim visual/device tests unless actually run; preserve the legacy prototype until the Godot foundation and reusable behaviour are verified.


## NPC scene integration — 2026-12-13

- Added `scenes/npc/npc_actor.tscn` with a minimal capsule visual/collider and the existing `HamsayeNpcMovementController`.
- Added `scripts/world/npc_actor.gd` to connect a deterministic NPC schedule snapshot to `NpcLocationAdapter` and the movement controller. The first actor starts at school, changes to the cafe at 07:01, and can continue through park/residential destinations. A real-time schedule tick is available; deterministic minute advancement is exposed for tests.
- FirstSlice now spawns `Npc_Mina` at the school route anchor after the route graph and adapter are created.
- Added `tests/godot/npc_actor_integration_test.gd`; it loads the real main scene, advances Mina's schedule, verifies the cafe destination creates movement, and checks physical CharacterBody3D displacement across physics frames.
- CI now runs the NPC actor integration test. Full Godot workflow run [49023719406](https://github.com/ahora8019/hamsaye/actions/runs/49023719406) passed, including import, scene smoke, first-slice, route graph, adapter, movement controller, NPC actor integration, clock, schedule, simulation world, event log, and memory tests.
- **Scope/limitations:** Mina is still a greybox capsule; only one NPC actor is spawned. The actor currently owns a one-NPC SimulationWorld instance as a first integration slice; before scaling to multiple NPCs, move clock/world ownership into a shared FirstSlice simulation runtime and let actors consume centrally managed snapshots. Movement remains graph-waypoint locomotion, not navmesh or obstacle avoidance. No visual editor review or real-device profiling has been performed.
- **Next task:** introduce a shared NPC simulation runtime that owns one SimulationWorld, registers multiple NPC definitions deterministically, and dispatches changed snapshots to their scene actors. Add a two-NPC integration test before expanding social behaviour.
