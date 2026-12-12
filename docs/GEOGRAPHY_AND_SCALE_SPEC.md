# Hamsaye — Geography and Scale Specification

**Status:** Approved high-level geography; first-pass production constraints  
**Target branch:** `development`  
**Engine:** Godot 4  
**Decision source:** Product Owner approval, 2026-12-12

## 1. Approved geography

The town uses a hybrid terrain profile:

- A comparatively level central urban area supports the school, civic destinations, and walkable commercial streets.
- A waterway occupies part of the town. Its exact route, width, banks, bridges, and relationship to the street grid remain undecided.
- Residential neighbourhoods may use gentle, traversable slopes.
- Green hills form part of the town's outer landscape and provide a natural visual boundary.

This is a fictional Japanese-inspired town. Kyoto is an atmospheric reference only; the map, street network, landmarks, and architecture must be original.

## 2. What this decision does not lock

Do not infer or hard-code any of the following yet:

- Exact waterway course, whether it is a river or canal, or its flow direction.
- Exact hill locations, elevations, slope angles, or terrain boundaries.
- Final north/south placement of districts.
- Town dimensions, district dimensions, travel times, or street widths.
- Climate, season, vegetation palette, or final town name.

These require a reviewed top-down layout before production geometry is committed.

## 3. Coordinate and scale conventions

Use Godot world units as metres for blockout and navigation planning.

- Character height reference: approximately 1.8 m, matching the current player capsule.
- Player movement values are gameplay tuning, not a survey-grade walking-speed promise.
- Keep terrain, roads, buildings, and navigation in one shared world coordinate system.
- Keep the first map modular. Districts should be decomposable into stable spatial cells without changing persistent NPC or world-simulation identity.

The current school primitive (16 × 6 × 9 units) is only a placeholder blockout. It is not an approved architectural footprint or final school scale.

## 4. Terrain design requirements

The first terrain pass must support four readable conditions without creating harsh traversal barriers:

1. **Urban core:** mostly level ground for streets, crossings, plazas, and accessible building entrances.
2. **Water corridor:** a locally legible lowland/edge condition with walkable public access where appropriate. Water must not be used as an arbitrary invisible wall.
3. **Residential slopes:** gentle grade changes with continuous pedestrian routes; avoid stairs as the only route between important destinations.
4. **Outer green hills:** stronger elevation variation at the edge, used for skyline framing and future expansion boundaries rather than blocking the initial playable slice.

Terrain should be authored from deterministic parameters or reusable data, not hand-coded per-frame deformation. Collision and visual surfaces must agree.

## 5. First playable slice constraints

The first slice remains:
- School exterior and immediate grounds.
- Nearby streets and safe pedestrian crossings.
- One small residential block.
- One compact shopping/café street.
- A pedestrian route toward a green area.

The slice should demonstrate the approved terrain vocabulary, but it does not need to include the final waterway alignment if that alignment has not yet been reviewed.

## 6. Layout acceptance checks

Before detailed art:
- A top-down plan identifies the school, block footprints, street hierarchy, pedestrian links, green edge, and a reserved waterway corridor.
- The player can walk between all first-slice destinations without relying on placeholder teleportation.
- Important routes avoid abrupt grade changes and inaccessible dead ends.
- District entrances and future expansion edges are identifiable.
- Terrain, collision, and navigation surfaces use consistent elevations.
- The layout remains readable at both player height and map scale.

## 7. Next production sequence

1. Produce two or three top-down layout variants that satisfy this geography.
2. Select a provisional school footprint and standard street-block scale using the current player capsule as reference.
3. Review the waterway corridor and hill edge against walking routes and sightlines.
4. Lock the first-slice footprint only after Product Owner review.
5. Implement a greybox terrain and street layout in Godot.
6. Verify scene loading, collision, and navigation with headless checks, then perform visual/editor and device checks when a Godot runtime/device is available.
