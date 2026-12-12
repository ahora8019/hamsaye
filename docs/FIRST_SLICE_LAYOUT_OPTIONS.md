# Hamsaye — First Playable Slice Layout Options

**Status:** Option C selected by Product Owner; dimensions and final geometry remain provisional  
**Target branch:** `development`  
**Engine:** Godot 4  
**Scale convention:** Godot world units are treated as metres for blockout planning.

## 1. Fixed constraints shared by all options

Every option must fit the approved fictional Kyoto-inspired setting and hybrid geography:

- A comparatively level central urban area.
- A waterway somewhere in the town; its final course is not yet approved.
- Gentle, traversable residential slopes.
- Green hills at the outer edge.
- First playable slice: school and grounds, nearby streets, one small residential block, one compact shopping/café street, and a pedestrian link toward green space.
- Reserve a plausible future water corridor even if the water itself is outside the first playable boundary.
- Keep streets connected and pedestrian-first. Do not create isolated level-select islands.
- The existing 80 × 80 ground and 16 × 6 × 9 school primitive are test placeholders, not approved town dimensions or final building footprints.

North is at the top in the sketches. These are relationship diagrams, not scale drawings or final coordinates.

## 2. Option A — School-Centred Neighbourhood

The school is the spatial anchor. Residential streets sit behind/alongside it; the compact shopping street forms the main public approach; the green edge is reached by a clear pedestrian route. The water corridor is reserved along one outer side of the slice.

```text
                         NORTH
             GREEN HILLS / TREE LINE
          ┌────────────────────────────┐
          │       GREEN WALK           │
          └─────────────┬──────────────┘
                        │ pedestrian path
  GENTLE SLOPES         │                 RESERVED WATER
  ┌──────────────┐  ┌───┴────────────┐   ║ CORRIDOR
  │ RESIDENTIAL  ├──┤ SCHOOL GROUNDS │   ║
  │ HOMES / LANE │  │ SCHOOL / YARD  │   ║
  └──────┬───────┘  └──────┬─────────┘   ║
         │                 │              ║
  ───────┴──────────────┬──┴──────────────╫──
                        │                 ║
                ┌───────┴────────┐        ║
                │ SHOP / CAFÉ    │        ║
                │ STREET         │        ║
                └───────┬────────┘        ║
                        │ town connection ║
                    SOUTH / FUTURE TOWN CENTRE
```

**Strengths**
- Very readable first-time navigation; the school is an obvious landmark.
- Short, legible routes between school, homes, shops, and green space.
- Easy to build as a compact first greybox.

**Risks**
- The school may dominate the whole slice if surrounding streets are too small.
- The waterway may feel peripheral unless a later route connects to it.

**Best if:** the first milestone should strongly communicate everyday school life with minimal navigation complexity.

## 3. Option B — Waterside Neighbourhood

The shopping/café street and public walking route meet the waterway, creating a memorable public space. The school is one block inland; residential streets rise gently toward the outer green edge.

```text
                         NORTH
                 GREEN HILLS / SLOPES
          ┌──────────────────────────────┐
          │ RESIDENTIAL LANES / HOMES    │
          └──────────────┬───────────────┘
                         │
              ┌──────────┴─────────┐
              │ SCHOOL / COURTYARD │
              └──────────┬─────────┘
                         │
          ┌──────────────┴──────────────┐
          │   SHOPPING / CAFÉ STREET    │
          └──────────────┬──────────────┘
                         │ plaza / bridge
       PUBLIC WALK  ─────┼────────────────
       ~~~~~~~~~~~~~~~~~~┴~~~~~~~~~~~~~~~~~~~ 
       ~~~~~~~~~~~~~ WATERWAY ~~~~~~~~~~~~~~~
       ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
                   │ bridge / path
                   │
             FUTURE TOWN CENTRE
                         SOUTH
```

**Strengths**
- Strong visual identity and a natural social gathering space.
- Water, bridges, reflections, and waterside paths can support seasonal events.
- Gives the town a memorable landmark early.

**Risks**
- Bridge placement, water collision, banks, and navigation need more care.
- The waterway can consume a large share of the first slice if not tightly scoped.
- The school-to-green route may become indirect.

**Best if:** the waterway should be a defining feature from the first playable area.

## 4. Option C — Green Wedge and Connected Loop

A pedestrian-friendly loop links school, residential lanes, shops, and a green wedge. The waterway follows a different edge of the district and is crossed at one deliberate connection. This option emphasizes multiple route choices.

```text
                         NORTH
                 GREEN HILLS / PARK
             ┌────────────┬─────────────┐
             │ GREEN      │ SLOPED      │
             │ WEDGE      │ RESIDENTIAL │
             └─────┬──────┴──────┬──────┘
                   │             │
          ┌────────┴──────┐  ┌───┴─────────┐
          │ SCHOOL /      │──│ HOMES /     │
          │ COURTYARD     │  │ LOCAL LANES │
          └───────┬───────┘  └────┬────────┘
                  │               │
             ┌────┴───────────────┴───┐
             │  WALKABLE LOCAL LOOP  │
             └─────────────┬─────────┘
                           │
                   ┌───────┴────────┐
                   │ SHOPS / CAFÉS  │
                   └───────┬────────┘
                           │ bridge / route
             ~~~~~~~~~~~~~~┴~~~~~~~~~~~~~~
             ~~~~~ RESERVED WATERWAY ~~~~~
             ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
                         SOUTH
```

**Strengths**
- Several believable walking routes and opportunities for spontaneous NPC encounters.
- Green space feels integrated rather than placed at the end of a corridor.
- Good foundation for future expansion into more neighbourhood blocks.

**Risks**
- More complex to make legible without landmarks and clear street hierarchy.
- The loop can become repetitive if every block has the same shape.
- Needs careful scope control to avoid building too many routes before the first slice is playable.

**Best if:** NPC encounters, route choice, and a lived-in neighbourhood feel are the top priorities.

## 5. Comparison

| Criterion | A — School-centred | B — Waterside | C — Green loop |
|---|---|---|---|
| School-life readability | High | High | High |
| Waterway identity in first slice | Low/medium | High | Medium |
| Route choice | Medium | Medium | High |
| Greybox complexity | Lowest | Highest | Medium |
| NPC encounter opportunities | Good | Good | Very good |
| Easy future expansion | Good | Good | Very good |

## 6. Provisional recommendation

**Option C** is the strongest long-term fit for a town whose NPCs have independent routines: multiple connected routes create natural opportunities for encounters without forcing every character through one corridor. **Option A** is the safest choice if the immediate priority is a smaller, faster first playable slice. **Option B** is the strongest visual identity choice if the waterside should be central from day one.

This is a recommendation, not a selection. Do not lock coordinates, dimensions, water alignment, street widths, or final school footprint until the Product Owner chooses or requests a hybrid.

## 7. Scale and greybox notes

- Use the existing player capsule height of 1.8 units as the human-scale reference.
- Treat the current school primitive as a placeholder only; replace it with a measured footprint after layout selection.
- Establish one typical local street, one primary pedestrian street, one crossing, one block depth, and one green-path width before creating detailed terrain.
- Keep primary routes continuous and avoid using water or steep slopes as arbitrary invisible barriers.
- The first greybox should prove walking connections and sightlines, not visual polish.


## 8. Product Owner selection — Option C

**Selected:** Option C — Green Wedge and Connected Loop.

The first-slice greybox uses this provisional arrangement:
- School and courtyard as the western/central anchor.
- Small residential block to the west.
- Shopping/café street to the east/south-east.
- Green wedge and outer hills to the north-east/north.
- A connected pedestrian loop with a dedicated green-space connection.
- A reserved waterway corridor along the southern edge for future detailed design.

The current Godot implementation is a procedural greybox, not final art or a visually approved map. Coordinates, dimensions, terrain forms, and street widths remain provisional until visual review and traversal testing.
