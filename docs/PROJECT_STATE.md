# Hamsaye — Project State

Last reviewed: 2026-12-14
Repository: `ahora8019/hamsaye`
Active branch: `development`
Verified implementation head: `2af7777ab179597dbc6a9783b6b756738ffeeacb`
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
- Event Log and personal event-derived memories with provenance. Event identifiers and types are normalized before storage, matching deduplication and lookup semantics.
- Deterministic social decision, interaction, encounter, and autonomous-intent foundations.
- Evidence-aware dialogue-context proposal; transient hearing from the initiator can supply a cautious question topic without asserting a world event or shared knowledge. Runtime context construction requires both actor bodies to exist and be within the same 2.5 m horizontal interaction radius.
- Deterministic, in-memory NPC conversation sessions integrated into Runtime: a session starts only after an accepted interaction, target replies first, turns alternate through bounded response actions, and decline/ignore/disengage close without completed-conversation facts. Both participants must speak and completion must be explicitly committed while they remain physically co-present. Sessions expire after 15 simulation minutes and are cancelled when an actor unregisters. This is turn-state infrastructure only; no natural-language generation or conversation UI.
- Per-NPC snapshots and structural snapshot metrics; no FPS benchmark claim.
- NPC physical presence resolved against authored X/Z district regions; runtime reports are checked against the actor's route graph, and actor removal clears its last physical observation.
- Physics-backed NPC visual awareness at a 0.25-second cadence, with horizontal range, 120-degree directional field of view, and collider occlusion.
- Independent acoustic perception: configurable threshold and range, inverse-distance attenuation, and a simple 0.35 received-loudness multiplier when a physics obstacle blocks the acoustic ray.
- Transient sound event bus with deterministic per-instance IDs, a bounded 128-event buffer, validated event payloads, and short expiry. It is separate from the authoritative World Event Log.
- NPC footstep events are emitted after each 1.4 metres of horizontal travel. NPC actors refresh hearing observations alongside visual perception.
- Per-NPC short-lived auditory evidence buffers: deduplicated sound observations, 64-entry cap, 12-second default expiry, source attribution, and no assertion that the implied sound event occurred.
- Hearing excludes the observer's own emitted sounds. Hearing observations remain separate from long-term memories and authoritative world events.
- World-owned deterministic internal state per NPC for hunger, energy, social need, stress, and derived emotional state. It advances once per authoritative world minute after schedule resolution, supports awake/sleep drift, validated need stimuli, snapshots, and threshold-crossing observations.
- Per-NPC goal and decision agents owned by `SimulationWorld`. Goal ranking consumes the NPC's current internal-needs snapshot; the five-minute Runtime planner evaluates in stable NPC-ID order and stores timestamped advisory suggestions.
- `HamsayeNpcActionExecutor` is a separate registered-handler boundary. Runtime revalidates the current decision ID/source/source ID, suggestion age, active goal/action match, and handler registration before dispatch; handlers must pass a precondition and return a committed result. Request IDs prevent a successful request from being replayed.
- The first live-scene authored goal belongs to Mina: eat_lunch -> eat_snack, serving hunger and preferring cafe. Only explicitly opted-in handlers run automatically, on the five-minute planner cadence and stable NPC-ID order.
- SimulationWorld.commit_npc_action currently supports one typed action, eat_snack. It requires verified physical presence in cafe, reduces hunger by 0.25 (clamped at zero), appends npc.need.action.committed to the authoritative Event Log, and records the event in Mina's personal memory with the distinct performed provenance. A successful goal-backed action completes its goal.
- After a successful Runtime commit, the registered scene Actor displays a temporary Eating Label3D for two seconds. This is a basic feedback cue, not a finished animation or UI.

## Known limitations
- District-region presence is coarse spatial classification, not building-interior detection.
- Hearing uses a deliberately simple attenuation model, not a physical/acoustic simulation. No actual audio clip playback, speech recognition, semantic sound classification, light/stealth model, or non-NPC object perception exists.
- Footstep sound events are currently emitted for NPC locomotion only; player, weather, doors, objects, and authored ambient sources are not wired.
- Auditory evidence is short-lived and per-NPC. It can now be passed to dialogue context as a question-only cue; it is still not promoted into long-term memory and must remain distinguishable from witnessed world events.
- Internal needs/emotional state advance with the authoritative simulation clock after each minute's schedule resolution. Goal ranking consumes these snapshots and the Runtime planner evaluates every five minutes. Only eat_snack currently consumes a need; other needs do not yet drive gameplay actions, navigation, or animation.
- Goal ranking, decision scoring, and five-minute planner cadence are integrated. Mina has one authored snack goal and Yui has no authored gameplay goals yet. The only committed gameplay action is eat_snack at cafe; no eating animation, inventory/food item, player-triggered action, or additional action handlers exist. Although the Runtime-to-Actor feedback path is tested, a full scene run proving Mina naturally walks from school to cafe and then eats has not yet been validated.
- Custom needs are extensibility hooks; they do not yet influence emotional state or decisions unless explicitly used as inputs to a future consumer.
- Waypoint movement has no full obstacle avoidance or NavigationServer/NavMesh pathfinding.
- Dialogue context and turn-taking are implemented, but no natural-language generation, player-facing conversation UI, speech/audio playback, or player-to-NPC typed conversation flow exists yet.
- NPC-NPC completed-conversation events are now wired to the runtime session completion boundary; the separate player/NPC conversation flow remains future work.
- No persistent save/load, deterministic replay, simulation LOD, or full-day multi-NPC scenario.
- No final art, character animation, device FPS profiling, or real-device validation.
- Web Preview / Cloudflare deployment is not confirmed; the latest inspected Web Preview run failed.

## First autonomous gameplay action — 2026-12-14

- SimulationWorld.commit_npc_action is the authoritative commit boundary for the first typed gameplay action, eat_snack. It rejects unknown NPCs, unsupported action IDs, unverified/wrong physical location, and hunger values too low to justify the action. It accepts only when the NPC is observed at cafe.
- A successful snack commit reduces hunger by 0.25 (clamped to [0,1]), appends exactly one npc.need.action.committed Event Log record with before/after values and location, and records a personal memory with provenance performed. Rejected attempts have no event, need, or memory side effects.
- Runtime registers eat_snack as an automatic action. On each five-minute planner boundary it tries only explicitly opted-in, goal-sourced actions in stable NPC ID order. A failed physical precondition leaves the goal active for a later cadence. A successful action completes its linked goal.
- FirstSliceBuilder authors Mina's eat_lunch goal (eat_snack, hunger, preferred location cafe) and matching behavior option. Yui remains without authored gameplay goals.
- After a successful commit, Runtime calls the registered actor's notify_action_committed hook; the Actor displays a temporary Eating Label3D for two seconds. This is a minimal visual response, not an eating animation or final UI.
- TDD RED for automatic dispatch: [49173726384](https://github.com/ahora8019/hamsaye/actions/runs/49173726384) failed because the planner did not yet dispatch automatic actions. GREEN: [49173822148](https://github.com/ahora8019/hamsaye/actions/runs/49173822148) passed the full configured suite.
- TDD RED for the actor feedback hook: [49173982481](https://github.com/ahora8019/hamsaye/actions/runs/49173982481) failed because the hook was absent. GREEN: [49174023181](https://github.com/ahora8019/hamsaye/actions/runs/49174023181) passed all 34 configured steps. The additional Runtime -> World -> Actor integration test passed in [49174162787](https://github.com/ahora8019/hamsaye/actions/runs/49174162787).
- Relevant implementation commits: world action 7a3f784; performed-memory provenance ba1949e; Runtime handler e420013; automatic dispatch 1f312a9; Mina's authored goal fc3245a; decision-source hardening 3fef2f0; Actor feedback 3581feb; Runtime notification 40bddeb.
- Latest inspected Web Preview run [49174587040](https://github.com/ahora8019/hamsaye/actions/runs/49174587040) failed. No local Godot run, real-device test, FPS benchmark, export verification, or successful Web Preview is claimed.
- A scene integration test now places Mina's Actor in the cafe region, refreshes the route-graph-backed physical-presence report, advances to the next five-minute planner boundary, and verifies the automatic world commit, performed memory, and visible Eating feedback. The remaining vertical-slice gap is verifying the complete natural waypoint journey from school to cafe followed by the autonomous action in one uninterrupted scene run. No eating animation, food inventory, player action, save/load, or replay is implemented.
- The extended scene-level automatic-action test and complete 34-step Core CI suite passed on [49174454611](https://github.com/ahora8019/hamsaye/actions/runs/49174454611). The test confirms no action before the five-minute boundary and one authoritative commit at the boundary once physical cafe presence is established.

## Validation evidence
- Core CI [49168638688](https://github.com/ahora8019/hamsaye/actions/runs/49168638688) passed on implementation/test commit `83881e4`; import validation, scene smoke, layout, and all configured Godot test scripts passed, including the new conversation-session and shared-runtime lifecycle tests.
- Conversation-session test RED [49168221572](https://github.com/ahora8019/hamsaye/actions/runs/49168221572) exposed a test-contract mismatch for the completed turn-count field; the test was aligned to the explicit `completed_turn_count` contract. Expiry test RED [49168509733](https://github.com/ahora8019/hamsaye/actions/runs/49168509733) exposed an invalid fixture that reused the same accepted interaction ID; the corrected test uses a distinct accepted event. Final GREEN: [49168638688](https://github.com/ahora8019/hamsaye/actions/runs/49168638688).
- Auditory dialogue-context contract RED: [49161888126](https://github.com/ahora8019/hamsaye/actions/runs/49161888126) failed at the expected missing `build_context` arguments. GREEN: [49162030758](https://github.com/ahora8019/hamsaye/actions/runs/49162030758) passed the new context tests. Runtime integration GREEN: [49162177199](https://github.com/ahora8019/hamsaye/actions/runs/49162177199).
- The passing suite includes hearing range/attenuation/occlusion, transient sound event validation/expiry/bounded capacity, short-lived auditory evidence validation/expiry/deduplication/capacity, actor-level hearing reception, no long-term memory write from hearing alone, internal-state behavior, and goal prioritization.
- Internal-state contract tests: `545cabb`; implementation: `dc2bf92`. Its test is wired into Core CI.
- Goal-agent contract test: `ede6be7`; implementation: `8a05d78`; CI wiring: `a61ee52`. The goal tests passed in Core CI [49161297552](https://github.com/ahora8019/hamsaye/actions/runs/49161297552).
- P-004 hearing implementation: `01cdaec`; Core CI [49158669978](https://github.com/ahora8019/hamsaye/actions/runs/49158669978) passed.
- P-005 sound-bus implementation and actor integration: `5db1123`; end-to-end hearing assertion: `246a80c`; Core CI [49160489959](https://github.com/ahora8019/hamsaye/actions/runs/49160489959) passed.
- Short-lived hearing-evidence contract test: `db9960d`; implementation and runtime integration: `7f58544`; Core CI [49161168024](https://github.com/ahora8019/hamsaye/actions/runs/49161168024) passed.
- Earlier P-003 directional perception Core CI [49155014707](https://github.com/ahora8019/hamsaye/actions/runs/49155014707) passed.
- No local Godot run or real-device run is claimed.

## Immediate next work
1. Author a small set of explicit daily goals and behavior options for Mina/Yui.
2. Add the first typed gameplay Action Handler, with a matching `SimulationWorld` validation/commit API; begin with one harmless action and keep movement out until its preconditions and cancellation semantics are tested.
3. Connect the first accepted action to a visible NPC response in the greybox, without letting planner suggestions or UI write directly to world state.
4. Add player-to-NPC typed dialogue input and a presentation layer while preserving the existing conversation state machine and provenance rules.
5. Add persistence and deterministic replay before expanding simulation scale.



## NPC multi-turn conversation sessions — 2026-12-14

- Added `HamsayeNpcConversationSessionAgent`, a deterministic in-memory session state machine. A session is created only from a committed `npc.social.interaction.accepted` event whose participant IDs and physical location match the dialogue context.
- The target NPC receives the first response turn; turns alternate between the two participants. Supported response actions are `answer`, `ask_back`, `disagree`, `decline`, `ignore`, `change_topic`, `disengage`, and `uncertainty`.
- `decline`, `ignore`, and `disengage` close the session without a completed-conversation event. Invalid speakers, out-of-turn responses, unsupported response actions, duplicate active pairs, and malformed accepted-event/context combinations are rejected.
- Sessions are bounded to 15 authoritative simulation minutes, expire during each runtime minute tick, and are cancelled when either participant actor unregisters. Terminal session history is bounded to 64 retained sessions.
- Runtime APIs: `begin_conversation`, `submit_conversation_response`, `complete_conversation`, and `get_conversation_session`.
- Completion requires at least two accepted turns and at least one turn from each participant. Runtime revalidates the live dialogue context and original location before calling `SimulationWorld.record_completed_conversation`. Only after the authoritative event is stored are the two personal memories created and the session marked completed.
- Integration tests verify that accepted interaction and active turns do not create a completed-conversation event or memory; explicit completion creates exactly one event and one personal memory for each participant.
- The system stores response-action metadata, not generated dialogue text. No LLM, text generation, speech playback, player-facing dialogue UI, or player-typed input is wired yet.
- Core CI [49168638688](https://github.com/ahora8019/hamsaye/actions/runs/49168638688) passed the full configured Godot validation/test workflow.

## Directional visual awareness — P-003
- Added `scan_directional` with a horizontal facing-cone test based on the observer body's forward axis. The default scene-actor field of view is 120 degrees.
- Preserved the `scan` API as an omnidirectional compatibility wrapper.
- NPC movement turns the actor's forward axis toward its horizontal travel direction.
- Perception remains read-only.

## Acoustic perception — P-004
- Added `scan_hearing` as an independent sensory channel with range, distance attenuation, acoustic-ray obstruction attenuation, input validation, duplicate-ID rejection, and deterministic sound-ID ordering.
- Sound observations contain sound ID/type, source ID, distance, received loudness, occlusion state, and position.
- Self-originated sounds are ignored. Hearing never writes directly to SimulationWorld, Event Log, or long-term memory.
- Core CI [49158669978](https://github.com/ahora8019/hamsaye/actions/runs/49158669978) passed after implementation.

## Transient sound events — P-005
- Added `HamsayeNpcSoundEventBus`, separate from authoritative world history. It validates source, position, loudness, type, timestamp, and duration; events expire and the buffer is capped at 128 entries.
- NPC locomotion emits a `footstep` event after 1.4 metres of horizontal travel. The runtime exposes active events and NPC actors refresh their hearing snapshots every 0.25 seconds.
- Integration tests verify a nearby NPC receives a sound while its long-term memory count remains unchanged.
- Core CI [49160489959](https://github.com/ahora8019/hamsaye/actions/runs/49160489959) passed all 22 Godot test scripts.

## Short-lived auditory evidence — P-006
- Added `HamsayeNpcPerceptionEvidenceAgent`, one bounded buffer per NPC, separate from long-term memory. It accepts validated external hearing observations, rejects self-originated sounds and duplicate sound IDs, expires evidence after 12 seconds by default, and caps storage at 64 entries.
- Evidence records preserve source ID, sound type, distance, received loudness, occlusion, position, observation time, and expiry. The schema explicitly identifies these records as `auditory_observation`, not world facts.
- Runtime stores the latest hearing observations for each NPC; actor-level refreshes feed the per-NPC evidence buffer.
- Tests verify validation, deduplication, expiry, capacity, copy isolation, actor-level storage, and no long-term memory mutation.
- Core CI [49161168024](https://github.com/ahora8019/hamsaye/actions/runs/49161168024) passed.

## World-driven NPC needs and proposal-only decision pipeline
- Internal state models hunger, energy, social need, stress, derived emotional state, awake/sleep drift, and threshold crossings. One instance per NPC is owned by `SimulationWorld` and advances once per authoritative world minute after schedule resolution.
- Goal agent supports short-/long-term goal records, active/cancelled/completed states, validated priority updates, deterministic need urgency, location-match boost, and stable tie-breaking. `SimulationWorld` ranks goals against each NPC's current needs snapshot and passes ranked goals to its Decision Agent.
- Decision agent consumes a needs snapshot and ranked goals, scores registered behavior options, and returns one advisory suggestion. Deterministic interrupts may supersede a suggestion. The world integration is proposal-only: it does not execute actions, alter movement, write memories, or append to the Event Log.
- Internal needs are now owned by `SimulationWorld` and advance once per authoritative world minute after that minute's schedule resolution. Awake/sleep drift is applied using the schedule agent's `is_sleeping` state; schedule blocks may set `sleeping: true/false`, with `sleep`/`sleeping`/`asleep` activity names as a backwards-compatible fallback.
- Every NPC snapshot now includes its internal-state snapshot and sleep flag. Validated world APIs expose need stimuli and threshold-crossing observations; those observations remain separate from the authoritative Event Log.
- Determinism is covered by batched-versus-stepped world progression, including schedule transitions. No relationship score or affection meter is introduced.
- TDD RED: [49164283570](https://github.com/ahora8019/hamsaye/actions/runs/49164283570) failed on the newly added world-driven needs contract. GREEN: [49164369814](https://github.com/ahora8019/hamsaye/actions/runs/49164369814) passed after implementation. Extended API/threshold isolation coverage: [49164495286](https://github.com/ahora8019/hamsaye/actions/runs/49164495286) passed import validation, scene/layout checks, and all 24 Godot test scripts.
- Implementation commits: schedule/world integration `e69af24`; additional need stimulus and threshold isolation tests `0db2306`.

## Live NPC goal and decision pipeline — 2026-12-14

- `SimulationWorld` now owns one `HamsayeNpcGoalAgent` and one `HamsayeNpcDecisionAgent` per registered NPC.
- `add_npc_goal(npc_id, goal)` registers a validated goal; `get_npc_ranked_goals(npc_id, context)` ranks it against that NPC's current authoritative internal-needs snapshot.
- `register_npc_behavior_option` registers advisory action-fit metadata. `submit_npc_interrupt` queues a deterministic interrupt.
- `propose_npc_decision(npc_id, context)` connects the chain: current needs → goal priority → decision scoring → advisory suggestion.
- The world does not execute suggestions, move actors, write memories, or append events as a result of proposal evaluation. A winning interrupt replaces the current suggestion and is consumed by the decision agent.
- Core CI [49165725778](https://github.com/ahora8019/hamsaye/actions/runs/49165725778) passed all 24 Godot validation/test steps, including the expanded SimulationWorld integration tests.
- Scope limit: no authored goals/options are yet supplied for Mina/Yui; there is no autonomous tick cadence, planner execution, action validation/commit layer, navigation, or animation connection. This is a world-owned proposal pipeline, not yet autonomous NPC behavior.
- Web Preview remains failed/unverified. No local Godot, FPS, export, or device test is claimed.


## Presence integrity review — 2026-12-14
- Review finding: the runtime accepted any non-empty observed location string. A fabricated ID could therefore be treated as verified co-presence and potentially authorize social facts.
- Fix: `HamsayeNpcSimulationRuntime.report_npc_observed_location` now requires non-empty IDs to exist in the actor's authored route graph; the empty string remains the explicit in-transit signal.
- Review finding: unregistering an actor previously left its last observed location in the world registry. This could preserve stale physical presence after the scene actor was removed.
- Fix: `unregister_actor` clears the NPC's observed location before dropping the actor reference.
- Follow-up review finding: re-registering the same scene actor could leave its local presence-report cache unchanged, suppressing the fresh physical observation after the world had been cleared.
- Fix: actor registration now resets that local cache before applying the initial snapshot, forcing a fresh route-graph-backed presence report.
- Regression coverage added to `shared_npc_simulation_runtime_test.gd` for fabricated location rejection, unchanged presence after rejection, and stale-presence clearing on actor removal.
- Commits: regression tests `6108cd5`, `d5bfc21`, and `1d7b050`; fixes `50c462e`, `57c39ae`, `4e178bb`, and `3b47d1a`.
- TDD evidence: RED [49166324510](https://github.com/ahora8019/hamsaye/actions/runs/49166324510) reproduced both invalid-location acceptance assertions; RED [49166377203](https://github.com/ahora8019/hamsaye/actions/runs/49166377203) reproduced stale presence after unregister; RED [49166604945](https://github.com/ahora8019/hamsaye/actions/runs/49166604945) reproduced the re-registration cache bug. GREEN [49166655236](https://github.com/ahora8019/hamsaye/actions/runs/49166655236) passed the full Core CI, including the shared runtime regression and all 24 Godot test scripts.
- No local Godot run or device test is claimed.


## Cross-cutting review — H-001 through H-006 and dialogue integration

- H-001 presence: verified that physical presence is independent of scheduled destinations; unverified/in-transit states fail closed, route-graph validation guards runtime reports, and actor removal/re-registration clears and restores presence safely.
- H-002 decision/commit separation: verified that decision and interrupt suggestions are advisory; only the explicit social interaction commit path writes events and memories. Blocked/invalid proposals do not create facts or cooldowns.
- H-003 fast-forward: verified minute-by-minute world advancement and runtime dispatch/proximity/autonomous-intent evaluation, with deterministic batched-versus-stepped regression coverage.
- H-004 snapshots: verified per-NPC snapshot equality and structural 2/10/50/100-NPC coverage. These are structural tests, not timing or FPS benchmarks.
- H-005 dialogue/conversation evidence: verified that accepted interactions do not imply completed conversations, completed-conversation facts have an explicit producer, and shared knowledge requires both NPCs to hold their own memory. Runtime dialogue context now also checks physical distance.
- H-006 validation: found and fixed an Event Log normalization mismatch. The log previously validated trimmed IDs/types but stored raw strings, so lookup by the normalized ID could fail. Stored values and lookup arguments now use the same normalized identifier contract.
- New regression tests reproduce both defects before fixes: Event Log RED [49167310523](https://github.com/ahora8019/hamsaye/actions/runs/49167310523); dialogue-proximity RED [49167430972](https://github.com/ahora8019/hamsaye/actions/runs/49167430972). Full Core CI GREEN [49167508289](https://github.com/ahora8019/hamsaye/actions/runs/49167508289).
- No local Godot, device, export, deployment, FPS, or real performance benchmark is claimed.


## Runtime authority and clock hardening — 2026-12-14

- Added an integration contract proving that `SimulationWorld.propose_npc_decision` returns an advisory suggestion without appending to the authoritative Event Log or creating participant memories. Mutating the returned dictionary does not mutate the Decision Agent's retained decision.
- Added a regression test for invalid real-time frame deltas. A non-finite delta previously entered `_minute_accumulator`, permanently poisoning it and preventing future valid frames from advancing simulation time.
- TDD RED: Core CI [49169206952](https://github.com/ahora8019/hamsaye/actions/runs/49169206952) failed only at the expected valid-frame-after-NaN assertion. The implementation now rejects non-finite and non-positive frame deltas before touching either real-time accumulator; it also rejects a non-finite configured seconds-per-minute value.
- GREEN: Core CI [49169299601](https://github.com/ahora8019/hamsaye/actions/runs/49169299601) passed after the runtime fix.
- Extended Runtime determinism coverage: five-minute batch advancement is compared with five one-minute calls across midnight, including the final authoritative snapshot and ordered event sequence. Core CI [49169394111](https://github.com/ahora8019/hamsaye/actions/runs/49169394111) passed with this test.
- These tests establish deterministic state/event parity and invalid-delta resilience; they do not establish frame-rate performance, hardware capacity, or real-device behavior.


## Deterministic NPC planner runtime — 2026-12-14

- Added a five-authoritative-minute planner cadence to `HamsayeNpcSimulationRuntime`. At each boundary, NPCs are evaluated in sorted ID order, using verified physical presence as optional location context.
- Added runtime APIs for registering goals, behavior options, interrupts and need stimuli, plus retrieving the latest planner suggestion. Each stored suggestion is a defensive copy tagged with authoritative day/minute.
- Planner output remains advisory. Evaluation does not execute movement/actions, append World Event Log entries, or create memories. The runtime only stores the suggestion snapshot.
- Added explicit `SimulationWorld.cancel_npc_goal` and `complete_npc_goal` transitions, surfaced through Runtime. Closing a goal immediately clears the matching stale goal suggestion; it does not fabricate a completion event or claim that the real-world action occurred.
- Interrupts are consumed only when they win at a planner evaluation; a high-priority teacher-call interrupt supersedes the prior goal suggestion at the next cadence. Lower-level agent tests continue to cover queueing, cancellation, and deterministic tie-breaking.
- Core CI for cadence integration: [49170164044](https://github.com/ahora8019/hamsaye/actions/runs/49170164044) passed. The goal-lifecycle additions are included in the later Core CI run for commit `88a95b3`; check the latest Actions status before treating that extended suite as green.
- Remaining: author meaningful Mina/Yui goals and behavior options, define action preconditions and execution/rollback semantics, add planner cadence/load measurements, and connect only validated actions to movement/world APIs. No autonomous action execution is claimed.


## Autonomous route-to-action vertical slice — 2026-12-14

- Added `tests/godot/npc_autonomous_route_action_test.gd` and wired it into Core CI.
- The test loads the real FirstSlice scene, freezes automatic wall-clock advancement, advances Mina's schedule from school to cafe, and waits for the real CharacterBody3D to traverse the authored school → residential → cafe waypoint route.
- The test verifies Mina is not teleported, the route contains intermediate waypoints, cafe presence is reported from the actor's physical position, no action commits before arrival, and the next five-minute planner boundary commits exactly one `eat_snack` action with performed memory and visible Eating feedback.
- The first RED run exposed a real scene-layout defect: Mina and Yui spawned at the same residential route anchor, so Yui's CharacterBody3D blocked Mina at the intermediate residential waypoint. The route diagnostic showed Mina stopped approximately 0.69 m from the anchor with zero horizontal velocity.
- Fixed FirstSlice NPC spawn placement by giving Yui a separate offset spawn point that remains inside the residential region. Added a regression assertion that NPC spawn bodies do not overlap/block one another.
- Core CI GREEN: [49189819685](https://github.com/ahora8019/hamsaye/actions/runs/49189819685), all 34 configured steps passed, including the new natural-route/action test.
- Current implementation HEAD at this update: `9e4d95a6a9032641bcda6d138a5c70696bb40006`. `main` remains unchanged at `5e9e501c756206168e379309d3fa6940e1367fa3`.
- Remaining limitations: movement is still waypoint-based rather than NavigationServer/NavMesh pathfinding or full obstacle avoidance; only `eat_snack` is an implemented gameplay action. No local Godot run, real-device test, FPS benchmark, successful Web Preview, or deployment is claimed.


## In-app Android update foundation — 2026-12-14

- Added an Android-only startup check against the official GitHub Releases latest endpoint through the UpdateManager autoload.
- Release parsing accepts only stable, non-draft releases from the exact Hamsaye repository, compares strict three-part numeric versions, and requires an APK asset whose download URL is under the matching release tag and whose GitHub asset digest is a valid SHA-256 value.
- A newer validated release opens an in-game notice with its changelog and SHA-256, then hands off to the official release page for Android-managed download/install.
- This is an update-notification and trust-validation foundation, not silent or fully in-app installation. No APK release asset, stable signing keystore, Android PackageInstaller bridge, or Android export preset is present yet. No APK build or device test is claimed.


## Player-to-NPC conversation foundation — 2026-12-14

- Added `HamsayePlayerConversationSessionAgent` as a separate transient session model; it does not misuse the NPC-vs-NPC authoritative conversation event contract.
- Player sessions require a matching `player` dialogue context, a valid target NPC, and one active session per target. The target's authored social availability and response policy are checked before start.
- Runtime resolves the player's physical region through the target actor's authored route graph and checks horizontal distance against the 2.5 m interaction radius. A scheduled destination or coarse shared district alone is insufficient.
- Player utterances are validated for non-blank content and a 1,000-character limit, but the original String is stored without trimming or rewriting. Turns alternate between player and target NPC; supported NPC response actions include answer, ask-back, disagree, decline, ignore, change-topic, disengage, and uncertainty.
- Sessions expire after 15 authoritative simulation minutes, are cancelled when the target actor unregisters, and can be ended by the player. Session turns do not create authoritative World Event Log entries or NPC memories.
- Added a player-facing conversation panel to the main scene. Desktop interaction uses E; mobile/web touch controls expose a TALK button. The player can enter and submit free text; after submission the UI explicitly reports that natural NPC response generation is not connected and disables further input until a future NPC response integration.
- Added unit, Runtime integration, and scene UI tests: `player_conversation_session_agent_test.gd`, `player_conversation_runtime_test.gd`, and `player_conversation_ui_test.gd`.
- Core CI GREEN: [49191139601](https://github.com/ahora8019/hamsaye/actions/runs/49191139601), all configured steps passed, including the three player-conversation tests and updater tests.
- Current implementation HEAD at this update: `15a875826aefd525a67ff49bdf4fe7608b7c8459`; `main` remains untouched at `5e9e501c756206168e379309d3fa6940e1367fa3`.
- Remaining: connect a genuine NPC dialogue response producer without inventing player intent or letting a model write authoritative state; add an explicit player/NPC conversation memory policy only after the exchange semantics are defined. No natural-language model, voice, device test, or FPS benchmark is claimed.


## Android compatibility foundation — 2026-12-14

- Added an Android export preset for ARM64, landscape orientation, immersive display, and Internet permission required by the GitHub updater. Package ID is com.ahora8019.hamsaye; keep it stable after distributing an installable build.
- Set handheld project orientation to landscape and hardened touch-control platform detection for Android/iOS/Web.
- Reworked touch-button sizing and positions so the movement pad, jump, and Talk controls remain inside the viewport on shorter landscape displays.
- Added tests/godot/android_export_configuration_test.gd and wired it into Core CI. The test checks Android preset, package identity, ARM64, Internet permission, landscape mode, touch platform detection, and touch overlay bounds.
- Added an Android APK GitHub Actions workflow. It provisions Java 17, Android SDK, matching Godot 4.4.1 export templates, a CI-only debug keystore, then exports and uploads a debug APK artifact.
- This is an Android-ready debug build path, not a production release. No release keystore is committed. A real-device test is still required for touch behavior, keyboard/IME, thermal load, frame pacing, and performance.


## Presentation camera input — 2026-12-14

- Desktop mouse motion and mobile touch drag use the same `HamsayeThirdPersonCamera.apply_look_delta()` method.
- Camera yaw/pitch math and pitch clamping are centralized; mouse and touch sensitivities are separate exported tuning values.
- Invalid/non-positive sensitivity values are ignored.
- CI includes `tests/godot/third_person_camera_test.gd`, covering yaw, pitch, zero movement, and minimum/maximum pitch clamping.
- **Verification boundary:** automated headless camera behavior is covered by the current CI run. Visual framing, camera collision in a rendered scene, touch behavior on physical Android/iOS hardware, and performance remain unverified.
- **Current implementation HEAD:** see the latest `development` branch head after this commit.


## Presentation camera milestone verification — 2026-12-14

- The shared camera rotation implementation and its automated test passed the complete configured Godot workflow at commit `a8dd262804ac44fe8ce6b48ff48d90e4cb825bc2`: [Core CI 49196162018](https://github.com/ahora8019/hamsaye/actions/runs/49196162018).
- The test covers yaw, pitch, zero-delta stability, and minimum/maximum pitch clamping. Desktop mouse and mobile touch call the same camera method.
- Current branch head is `ad3fdfd7af3778ec4acdbf17f9bd9556fe3b4d3b`. Its latest Core CI is intentionally RED in the separate Simulation Core schedule-aware-goal test; the failing step is `Run NPC goal agent tests`, not the camera test: [run 49196235384](https://github.com/ahora8019/hamsaye/actions/runs/49196235384).
- No physical-device touch test, rendered visual review, safe-area verification, animation integration, or performance profiling has been performed.


## Presentation UI — responsive touch layout — 2026-12-14

- Touch controls now use deterministic viewport-aware geometry with scale range 0.45–1.0, derived from viewport width and height.
- Four movement buttons form a left-side D-pad cluster. Jump and TALK remain stacked on the right, with geometry calculated from the same layout result.
- Added automated geometry coverage for 320×180, 568×320, 844×390, 1280×720, and 240×320 viewports, including bounds and overlap assertions.
- Core CI runs the focused mobile layout test immediately after the third-person camera test.
- Not yet verified on a physical phone: display cutout/safe-area insets, simultaneous multi-touch, thumb reach, font readability, and actual rendered appearance.
