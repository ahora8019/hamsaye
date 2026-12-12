# Hamsaye — Deterministic NPC Simulation Core

**Status:** Architecture with partial runtime implementation  
**Target branch:** `development`  
**Related documents:** `NPC_SOCIAL_ARCHITECTURE.md`, `NPC_DATA_CONTRACTS.md`  
**Implementation status:** Partial deterministic runtime exists in GDScript, including a world-event log and explicitly assigned per-NPC memories. NPC social interactions, automatic perception, navigation, replay, and save/restore are not implemented yet.

This document defines the engine-independent simulation layer that allows NPCs to continue living, making plans, interacting, and remembering events without requiring a paid AI service or continuous model calls.

## 1. Goals and non-goals

### Goals

- Advance a coherent school-day world using simulation time.
- Give each NPC independent activities, goals, and flexible plans.
- Let NPCs interact with one another even when the player is absent.
- Record authoritative world events separately from each NPC's interpretation and memory.
- Produce reproducible outcomes from the same initial state, inputs, and random seed.
- Support full simulation near the player and cheaper abstract simulation at a distance.
- Pause, save, restore, and advance time without relying on wall-clock time.
- Keep the core independent from Godot, Three.js, a database, or an AI provider.

### Non-goals for the first implementation

- No LLM-driven decision-making in the simulation loop.
- No universal relationship score, affection meter, relationship level, or unlock threshold.
- No full psychological simulation of every NPC.
- No expensive pathfinding or animation for distant NPCs.
- No promise that every NPC will have a dramatic event every day.

The first milestone is a small, deterministic simulation—not a claim that NPCs are already human-level intelligent.

## 2. Current implementation status

The following engine-independent runtime pieces are implemented on `development`:

| Runtime piece | Current behaviour | Verification |
|---|---|---|
| `HamsayeSimulationClock` | Integer day/minute clock; rejects non-positive advances | Godot headless tests |
| `HamsayeNpcScheduleAgent` | Resolves half-open schedule windows, priority overlaps, idle fallback, and activity transitions | Godot headless tests |
| `HamsayeSimulationWorld` | Owns the clock and NPC agents; initializes starting activities; advances minute-by-minute; emits transitions in chronological order and stable NPC-ID order; returns deterministic snapshots | Godot headless tests + CI |

Important limits:
- Memory is recorded only when a system explicitly calls `observe_event_for_npc`; automatic sight/hearing/range checks and information propagation are not implemented.
- Provenance labels and confidence are caller-supplied for now; the simulation does not yet verify whether an NPC truly witnessed or heard an event.
- The world coordinator does not yet model travel, interruptions, social encounters, needs, or autonomous conversations.
- The event log is currently in-memory only; disk persistence, replay, retention, and save/restore are not implemented.
- NPCs are not yet connected to Godot navigation, character scenes, or animations.
- The runtime does not require a network connection or paid AI provider.

The three-NPC school-day acceptance scenario in section 13 remains future work.

## 3. Core architecture

The simulation is a deterministic state transition system:

`nextState = step(currentState, worldInput, seed)`

The same initial snapshot, ordered inputs, simulation configuration, and seed must produce the same resulting state.

Recommended logical modules:

| Module | Responsibility |
|---|---|
| SimulationClock | Owns world time, tick number, pause and time scale |
| SimulationCoordinator | Runs the ordered tick pipeline |
| ActivityPlanner | Chooses and revises NPC activities |
| ScheduleResolver | Interprets routine windows and constraints |
| SocialOpportunityScanner | Finds plausible NPC-to-NPC interaction opportunities |
| InteractionResolver | Resolves lightweight interactions and emits events |
| WorldEventLog | Stores authoritative event records in stable order |
| MemoryProjector | Converts witnessed/heard events into individual memories |
| KnowledgeResolver | Answers what an NPC can reasonably know |
| SnapshotStore | Serializes versioned state for save/load |
| RandomStream | Provides deterministic, seeded random choices |

These are logical boundaries. They do not require one file or class per module.

## 4. Simulation clock and time model

Use integer simulation units internally. A practical initial convention is:

- One simulation minute is one world-time unit.
- A simulation tick advances a configurable number of world-time units.
- The first prototype may run one logical tick per simulated minute.
- Rendering frame rate must never determine world chronology.

The clock exposes:

- `tickIndex`: monotonically increasing integer.
- `worldMinute`: current minute within the world timeline.
- `dayIndex`: derived from world time and the configured day length.
- `isPaused` and `timeScale`: runtime controls, not persisted as story facts.

A game may render at 30 or 60 FPS while the simulation advances at a lower fixed cadence. Rendering interpolation is visual only; it must not alter simulation outcomes.

### Pause and time acceleration

- Pausing freezes simulation time and all scheduled world events.
- Time acceleration advances more simulation ticks per real second; it must not skip event ordering.
- Loading a save restores world time from the snapshot.
- Offline elapsed real time does not silently advance the world in the first milestone.
- A later offline-advance feature must be explicit, bounded, and replayable.

## 5. Deterministic tick pipeline

Each tick runs in a fixed order. Systems may enqueue events, but they must not mutate unrelated systems' state out of order.

1. **Apply queued inputs:** player actions, authored triggers, and previously scheduled commands are validated and ordered.
2. **Advance clock:** increment tick and world time.
3. **Refresh constraints:** determine school opening hours, class periods, locations that are accessible, and temporary world conditions.
4. **Update needs and intentions:** apply small deterministic changes to fatigue, urgency, attention, and goal relevance. Avoid turning these into visible player-facing meters.
5. **Resolve plans:** keep a current activity if still valid; otherwise select a feasible next activity.
6. **Resolve movement intent:** near NPCs receive a destination/route request; distant NPCs update abstract location and travel progress.
7. **Find social opportunities:** identify pairs or small groups that can plausibly meet based on location, time, knowledge, current activity, and social context.
8. **Resolve interactions:** choose a lightweight interaction outcome using personality, goals, context, and deterministic random streams.
9. **Commit world events:** validate event preconditions and append accepted events in stable order.
10. **Project memories and knowledge:** each affected NPC receives an individual memory only if the event was witnessed, heard, or learned through a valid source.
11. **Update plans:** events may interrupt, satisfy, invalidate, or create intentions.
12. **Emit read-only view state:** publish a snapshot for rendering, UI, audio, and diagnostics.

A system must not depend on the order in which entities happen to be stored in a hash map. Sort candidates by stable IDs before resolving ties.

## 6. Activities, schedules, and flexible planning

A schedule is a set of preferred time windows and constraints, not a rigid script.

An activity definition should include:

- Stable activity ID and category.
- Valid time window or preferred time range.
- Required location or location category.
- Preconditions and interruption rules.
- Priority context (not a global personality score).
- Expected duration range.
- Whether the activity permits conversation or group participation.

Examples include attending class, studying in the library, eating lunch, practising a club activity, walking to a shop, meeting a friend, or spending time alone.

### Planning rules

1. Preserve a valid current activity unless a meaningful reason justifies changing it.
2. Prefer feasible activities over ideal activities that cannot currently happen.
3. Allow travel time; an NPC cannot instantly appear at a destination.
4. Permit interruptions such as a conversation, a closed room, a missed appointment, or an unexpected event.
5. If an activity is missed, record the consequence where meaningful; do not silently rewind time.
6. Avoid identical schedules by giving each NPC distinct routines and constraints.
7. Use authored priorities and contextual rules for the first milestone; do not introduce an opaque universal utility score.

A planner may rank a small candidate set using explicit, inspectable rules. Tie-breaking must use the NPC's seeded random stream.

## 7. NPC-to-NPC social simulation

An interaction opportunity is not the same as a guaranteed conversation.

A pair is eligible only when relevant conditions are satisfied, such as:

- Both NPCs are at a compatible location.
- Neither is in an activity that prevents interruption.
- They can plausibly notice one another.
- The topic or reason for contact is available to at least one participant.
- Their current boundaries and recent context do not make the interaction implausible.

Possible outcomes include greeting, short conversation, invitation, disagreement, avoidance, interruption, or no interaction. Outcomes must be allowed to be mundane.

### Interaction resolution

The first implementation should use explicit rules and small weighted candidate sets. Inputs may include:

- Stable personality and preferences.
- Current activity and immediate context.
- Relevant memories and knowledge.
- Current intentions and boundaries.
- Recent interactions with the other participant.
- Whether either NPC is in a hurry, distracted, or occupied.

The resolver emits proposed event data. The event validator checks participants, location, timing, and preconditions before committing it.

Do not represent the outcome as a single friendship or romance number. Store the concrete event and its context.

## 8. World events, personal memory, and knowledge

Keep three concepts separate:

1. **World event:** what the simulation authoritatively says happened.
2. **Observation:** what a particular NPC could perceive or learn.
3. **Memory:** how that NPC later remembers and interprets the observation.

For example, if two students argue in a corridor:

- The world log records that an argument occurred, where, when, and who participated.
- A nearby witness may remember hearing raised voices.
- Someone who only hears a rumour later may remember that they were told an argument happened, with lower certainty.
- An NPC who was absent receives no direct memory.
- Two witnesses may interpret the same argument differently.

Memory creation must check provenance. A memory must never be created merely because an event exists in the global event log.

Memory records should support:
- Source event and acquisition method.
- Subject and participants.
- When it was learned and, if relevant, where.
- A concise remembered summary or structured fact.
- Confidence/uncertainty.
- Whether it is direct observation, reported information, or inference.
- Later correction, contradiction, or reinterpretation without erasing the original history.

The first milestone can use deterministic memory templates. Natural-language recollection can be added later as a presentation layer.

## 9. Simulation levels and mobile performance

Use simulation tiers so the world can feel active without running every expensive system for every NPC every frame.

### Tier A — Near player

- Full movement and collision integration through the game engine.
- Frequent activity and interaction checks.
- Animation and perception updates.
- Detailed event observation.

### Tier B — Same active area, outside immediate view

- Lower-frequency movement and interaction updates.
- Simplified navigation.
- No per-frame animation requirement.
- Events still use accurate world time and location.

### Tier C — Distant or unloaded area

- Abstract location, activity, and travel progress.
- No rendered character or physics body.
- Social opportunities evaluated at a slower cadence.
- Important events are still recorded and can affect later plans and memories.

Changing tiers must not teleport NPCs, duplicate events, or erase meaningful consequences. Tier changes are changes in simulation detail, not changes in the world's truth.

### Initial performance targets (provisional)

These are engineering budgets to validate on target devices, not measured results:

- Keep the core simulation independent of render frame rate.
- Avoid pathfinding for distant NPCs.
- Batch low-priority social checks rather than checking every possible pair every frame.
- Use stable IDs and indexed location buckets to avoid all-pairs scans where possible.
- Start the first test with three NPCs; scale the load test gradually.
- Profile on the weakest supported Android device before choosing final NPC counts or tick rates.

No performance claim should be published until measured in a real build.

## 10. Deterministic randomness and reproducibility

Randomness must be explicit and seeded. Avoid global, untracked random calls.

Recommended approach:

- One world seed for the simulation.
- Derive stable per-NPC streams from the world seed and NPC ID.
- Optionally derive event-specific streams from stable event/decision IDs.
- Persist seed and stream state in snapshots when the generator requires it.
- Record external inputs in order so a scenario can be replayed.

A bug report should be reproducible from:
- Initial snapshot.
- World seed.
- Ordered player/authored inputs.
- Simulation configuration version.
- Simulation build/version identifier.

## 11. Save, restore, and event history

Persist the minimum state required to resume deterministically:

- Schema and simulation version.
- World clock and tick index.
- World seed and random stream state.
- NPC stable profiles or profile references.
- NPC runtime states, current activities, goals, and plans.
- Current locations and abstract travel state.
- Event-log cursor or retained event history.
- Memories and knowledge records.
- Pending scheduled commands and interruptions.

Use versioned snapshots. A future migration must either transform old data explicitly or reject it with a clear compatibility message; never silently load partially incompatible state.

For the first prototype, an in-memory snapshot plus JSON serialization is sufficient. A database is not required.

## 12. Failure handling and invariants

The core must enforce these invariants:

- World time never moves backwards.
- One accepted event has one stable event ID.
- The same event is not committed twice during replay.
- NPCs cannot act on knowledge they do not possess.
- An NPC cannot occupy two incompatible activities simultaneously.
- Travel consumes time.
- A missed event is not retroactively attended.
- Model output, if introduced later, cannot mutate authoritative state directly.
- Relationship state is represented by concrete history and context, never by a universal scalar progression field.
- Rendering or dropped frames cannot change simulation results.

If a planner cannot find a valid activity, the NPC enters an explicit fallback activity such as waiting, walking to a safe public area, or returning to a routine—not an invalid state.

## 13. Three-NPC school-day acceptance scenario

Create three fictional NPCs with distinct routines, interests, boundaries, and starting knowledge. Run a complete school day without any LLM or paid service.

The scenario should include:

1. Each NPC follows a different morning routine.
2. At least two NPCs have a plausible opportunity to meet without the player.
3. One NPC misses a planned meeting because an earlier activity runs late.
4. At least one world event is observed by one NPC, heard second-hand by another, and unknown to the third.
5. The same event creates different memory records based on each NPC's actual information.
6. The missed meeting changes a later plan or interaction without forcing a dramatic outcome.
7. Saving and restoring midway produces the same final event sequence as uninterrupted simulation.
8. Replaying the same inputs and seed produces the same result.
9. Changing the seed may change eligible random outcomes, but must not violate invariants.
10. No relationship meters, levels, or romance unlock thresholds appear.

### Acceptance criteria

The milestone passes only when automated tests demonstrate:

- Deterministic replay.
- Stable event ordering.
- Valid schedule and travel transitions.
- No duplicate event commits.
- Correct knowledge provenance.
- Distinct memories for different observations.
- Save/restore equivalence.
- No dependence on network access or AI credentials.

## 14. Recommended implementation sequence

1. Define typed primitives for clock, NPC runtime state, activities, events, memories, and deterministic random streams.
2. Implement the fixed tick coordinator with no graphics dependency.
3. Implement routine windows and a deterministic activity planner.
4. Implement abstract travel and location occupancy.
5. Implement social opportunity detection for a small number of NPCs.
6. Implement rule-based interaction resolution and validated event commits.
7. Implement observation filtering and personal memory projection.
8. Implement snapshot serialization and replay tests.
9. Run the three-NPC school-day scenario and profile increasing NPC counts.
10. Only after the deterministic core is reliable, connect it to the game engine and later add optional AI for nuanced dialogue or high-level proposals.

## 15. Boundary with future AI dialogue

The simulation core remains authoritative.

A future dialogue provider may:
- Generate a response in the NPC's voice.
- Interpret the player's exact submitted utterance.
- Suggest a topic change, intention, or candidate social event.
- Suggest a candidate memory summary.

It may not:
- Change world time, location, inventory, or schedule directly.
- Invent witnessed events or grant knowledge.
- Write directly to persistent memory.
- Set relationship scores or force romance.
- Override an NPC's established boundaries or personality.

Every proposed effect must be checked against the current world state and committed through the same validated event pipeline. If the provider is unavailable, the game must still support movement, schedules, routine interactions, and world simulation through deterministic rules.

---

**Decision:** Build and test the deterministic, engine-independent simulation first. Keep the first milestone small, observable, replayable, and free of paid services.
