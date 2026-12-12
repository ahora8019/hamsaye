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
- **Acceptance tests:** `tests/godot/location_route_graph_test.gd` and `tests/godot/npc_location_adapter_test.gd` cover route graph and schedule-to-destination integration. The adapter test was added first and failed in CI before implementation; it passes after the adapter and scene attachment were added.
- **Latest full CI:** run [49020579499](https://github.com/ahora8019/hamsaye/actions/runs/49020579499) completed successfully, including import, smoke, layout, route graph, NPC location adapter, clock, schedule, simulation world, event log, and NPC memory tests.
- **Design documents:** `docs/EDITION_AND_LIFECYCLE_ARCHITECTURE.md` and `docs/FIRST_SLICE_LAYOUT_OPTIONS.md`.
- **Next task:** implement actual NPC movement toward adapter-provided destinations using a lightweight, testable movement controller; after that, improve player traversal and mobile touch camera controls. Do not claim navmesh/pathfinding or real-device verification unless implemented and tested.
- **Constraints:** no paid asset generation without explicit approval; do not claim visual/device tests unless actually run; preserve the legacy prototype until the Godot foundation and reusable behaviour are verified.
