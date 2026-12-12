# Hamsaye — World Map Master Plan

**Status:** Initial spatial concept; not a production map  
**Target branch:** `development`  
**Engine:** Godot 4  
**World target:** A medium-sized, explorable Japanese-inspired fictional town  
**Current milestone:** Define the town's spatial structure before detailed 3D blockout

## 1. Design intent

Hamsaye is intended to become a town-scale open-world school-life game, not a school-only map. The town must feel coherent, walkable, inhabited, and expandable. The first playable area should be a meaningful slice of the final town rather than a disposable test map.

The town is original. Real Japanese towns and slice-of-life anime may inform broad atmosphere and urban patterns, but no existing town, school, or copyrighted layout is to be copied.

## 2. Spatial design principles

1. **Legible geography:** Players should understand where they are through landmarks, street hierarchy, sightlines, and distinct district character.
2. **Walkable first:** The initial experience is designed around walking. Transit and other mobility options can be added as the town grows.
3. **Connected districts:** Districts connect through believable streets and pedestrian routes; avoid disconnected level-select islands.
4. **Useful density:** Prefer a smaller number of meaningful, interactive places over a huge amount of empty ground.
5. **Vertical and interior depth:** Important buildings should have usable interiors. Decorative buildings may remain closed where appropriate.
6. **NPC-readable spaces:** Locations need stable IDs, entrances, exits, navigation links, activity points, and public/private access rules.
7. **Expandable boundaries:** Each district should have clear connection points for future expansion.
8. **Performance-aware streaming:** Divide the town into spatial cells so distant areas can be simplified or unloaded without breaking world time, NPC schedules, or event history.

## 3. Proposed town districts

The following is a first-pass zoning proposal. Exact names, architecture, dimensions, terrain, and final placement remain subject to review.

### A. School and civic-learning district — north-central

The primary anchor of the first playable region.

- Main high-school building
- Classrooms, corridors, stairwells, staff areas
- Library and study spaces
- Student council and club rooms
- Cafeteria
- Courtyard and gardens
- Rooftop access where structurally plausible
- Sports grounds and gymnasium
- Nearby streets, bicycle parking, bus stop, and small convenience store

### B. Residential district — west

A lived-in neighbourhood that supports routines before and after school.

- Detached homes and small apartment buildings
- Narrow local streets and pedestrian lanes
- Small neighbourhood park
- Vending machines and convenience shop
- Residential NPC destinations and home entrances
- A few visually distinctive landmarks

### C. Sports and recreation district — east

A district for after-school activities and community events.

- Public sports centre
- Outdoor courts and running space
- Community gym or pool as a later interior
- Open recreation grounds
- Walking and cycling connections to the school and park

### D. Town centre — south-central

The social and commercial heart of the town.

- Shopping street
- Cafés and restaurants
- Bookstore and general shops
- Small plaza and public seating
- Cinema
- Arcade or hobby shop
- Community/event space
- Side streets and service alleys

### E. Station and transport district — south-east

A strong navigational landmark and future expansion gateway.

- Railway station and forecourt
- Bus stops and taxi/bicycle area
- Small station shops
- Pedestrian crossing and station approach streets
- Rail corridor treated as a real spatial boundary, with safe crossings only at designed points

### F. Park and waterside/nature district — north-east (provisional)

A quieter area that contrasts with the town centre.

- Large public park
- Walking paths and seating
- Pond or small water feature (not yet a committed geography decision)
- Seasonal event space
- Quiet corners and scenic viewpoints

## 4. Conceptual adjacency map

North is at the top. This diagram expresses district relationships, not exact scale or road geometry.

```text
                                  NORTH
                                    ↑
                 ┌────────────────────────────────┐
                 │      PARK / NATURE DISTRICT    │
                 │       paths · green space      │
                 └────────────────┬───────────────┘
                                  │
       ┌──────────────────────────┼─────────────────────────┐
       │                          │                         │
┌──────▼────────────┐   ┌─────────▼──────────┐   ┌──────────▼─────────┐
│ RESIDENTIAL WEST  │───│ SCHOOL / CIVIC     │───│ SPORTS & RECREATION│
│ homes · apartments│   │ LEARNING DISTRICT  │   │ courts · gym       │
│ local shops       │   │ high school        │   │ community grounds  │
└─────────┬─────────┘   └─────────┬──────────┘   └──────────┬─────────┘
          │                       │                         │
          └───────────────────────┼─────────────────────────┘
                                  │
                       ┌──────────▼───────────┐
                       │     TOWN CENTRE      │
                       │ shops · cafés        │
                       │ cinema · plaza       │
                       └──────────┬───────────┘
                                  │
                       ┌──────────▼───────────┐
                       │ STATION / TRANSPORT  │
                       │ rail · bus · shops   │
                       └──────────────────────┘
                                  SOUTH
```

## 5. Street and movement hierarchy

The town should use three complementary movement layers:

- **Primary streets:** Connect the station, town centre, school district, and outer neighbourhoods. These carry the clearest wayfinding landmarks.
- **Secondary streets:** Connect local destinations, shops, residential blocks, and district entrances.
- **Pedestrian paths:** Cut through parks, school grounds, plazas, and neighbourhood blocks. They create shortcuts without making the road network unrealistic.

Do not make every route a straight line. Use gentle bends, intersections, small squares, and visual corridors to create memorable navigation while preserving readable pathfinding.

The first blockout should identify:
- Main pedestrian and vehicle routes
- Crossings and safe access points
- Building footprints and entrances
- Public/private boundaries
- Landmark sightlines
- District gates and future expansion connections

## 6. Initial playable slice

The first region should combine the school district with enough surrounding streets to make arrival, departure, and after-school life believable.

Proposed first-slice contents:
- Full school exterior and a selected set of meaningful interiors
- School courtyard, sports grounds, and nearby streets
- One small residential block
- One small shopping/café street
- A pedestrian connection toward the park
- Bus stop or other clear arrival point

The station, full town centre, and outer districts can be represented by visible distant landmarks or blocked expansion routes until their gameplay regions are built. Do not fake inaccessible areas as fully playable.

## 7. World scale and technical layout

No final world dimensions are approved yet. Before production blockout, measure the school, street widths, walking speeds, and typical travel times using a consistent Godot unit convention.

The world should be divided into stable spatial cells with:
- Persistent district and location IDs
- Cell coordinates and neighbour links
- Building entrance/exit links
- Navigation connections
- NPC activity anchors
- Visibility and audibility metadata
- Streaming priority and simplified far-distance representation

World simulation must not depend on whether a visual cell is currently loaded. NPCs in distant cells continue through abstract simulation and only receive full navigation/animation when needed.

## 8. NPC and simulation integration contract

Every meaningful place should expose structured data rather than relying on scene names or visual guesses.

A location record should eventually include:
- `location_id`
- `district_id`
- `location_type`
- `parent_location_id` where applicable
- `entrances` and `exits`
- `activity_points`
- `access_policy` (public, restricted, private, schedule-limited)
- `visibility_profile`
- `audibility_profile`
- `capacity` where relevant
- `navigation_links`

These fields are a design contract, not implemented runtime functionality.

Perception must later use logical locations, distance, visibility, audibility, and access rules. A location match alone must not imply that an NPC automatically knows every event in that location.

## 9. Production sequence

1. Approve or revise district placement and town geography.
2. Establish a scale reference using the school and a standard street block.
3. Draw a top-down road, pedestrian, and building-footprint map.
4. Block out the first playable slice in Godot using simple geometry.
5. Validate walking distances, sightlines, navigation, and landmark readability.
6. Extend the same grid/cell conventions into the remaining districts.
7. Add art, interiors, lighting, and detailed props only after the layout is validated.

## 10. Open design decisions

Do not silently treat these as settled:
- Whether the town has a coastline, river, canal, or no major water feature
- Terrain profile (flat, gentle slopes, or hillside)
- Climate and seasonal visual identity
- Final town and district names
- Final world dimensions and travel times
- Which buildings are fully enterable in the first playable slice
- Whether the rail line runs at ground level, on an embankment, or through a cut

These decisions should be made before the production map is locked.
