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


## iPhone Safari PWA preview — 2026-12-13

- Added export_presets.cfg with a Godot Web preset: single-threaded WebAssembly export, Compatibility renderer, PWA enabled, standalone display, landscape orientation, and web/offline.html as the offline fallback page. Godot's PWA export generates the service worker and caches the game after the first successful load.
- Added scripts/ui/mobile_controls.gd and attached MobileControls to scenes/main.tscn: touch D-pad, jump button, and right-side swipe camera look for mobile/web builds. Controls are hidden on desktop builds.
- Added web/offline.html for the first-load/cache-missing fallback.
- Added tests/godot/web_export_configuration_test.gd and wired it into core CI. Workflow run 49024125105 completed successfully: all 13 Godot validation and test steps passed.
- Added .github/workflows/web-preview.yml to export the Web PWA with Godot 4.4.1 templates, verify the expected files, zip the bundle, and upload a 14-day Actions artifact. Workflow run 49024125011 completed successfully. The PWA export, offline worker/manifest checks, ZIP packaging, and artifact upload all passed. Artifact: hamsaye-iphone-pwa, 9,684,251 bytes, expires 2026-12-26.
- Important delivery constraint: a PWA must be served from HTTPS to install/use its service worker. A ZIP opened as a local file:// page on iOS is not an equivalent offline installation. Hosting has not been configured or deployed. Cloudflare connection exposes two accounts, so choose the intended account before creating a Pages project or publishing a public URL.
- Compatibility caution: Godot documents WebAssembly + WebGL 2.0 requirements and notes Safari-specific WebGL 2 issues; the Web export is slower than native iOS. This build is a test preview, not a performance-certified iPhone release. Verify on the user's actual iPhone before calling it supported.
- Next: confirm the export workflow artifact; then ask which Cloudflare account (Not play or Project) may host the preview, and obtain explicit approval before making a public URL reachable. After HTTPS hosting, user opens it once, adds it to Home Screen, waits for service-worker caching, then tests offline.


## Temporary public Cloudflare Pages project — 2026-12-13

- User selected the Cloudflare account named Project and explicitly approved a public URL for temporary testing, with the intention to delete it afterward.
- Cloudflare account selected: profile `Project`; account ID `e47b60737a4663198bc9440fcf908134`.
- Created Pages project `hamsaye-iphone-test`, subdomain `hamsaye-iphone-test.pages.dev`, production branch `development`. The project currently has no deployment; the URL is not yet serving the game.
- Updated `.github/workflows/web-preview.yml` to deploy `build/web` using Wrangler when the repository Actions secret `CLOUDFLARE_API_TOKEN` exists. The workflow run triggered by commit `2e786271dc84e444796838048d0c7263cc0bbed3` failed; the cause has not yet been diagnosed. Do not claim a live public game link until a successful deployment is verified.
- Next blocker: create a Cloudflare API token scoped to this account with Cloudflare Pages edit permission, add it to GitHub repository `ahora8019/hamsaye` → Settings → Secrets and variables → Actions as `CLOUDFLARE_API_TOKEN`, then rerun the web-preview workflow. This requires the user to create/copy the token; never request that they paste the secret into chat.
- Temporary test deployment is public. Once user confirms testing is finished, delete the Pages project `hamsaye-iphone-test` and verify deletion. Do not delete the whole Cloudflare account or any unrelated Pages project.


## Shared NPC simulation runtime — 2026-12-13

- Added `scripts/world/npc_simulation_runtime.gd` as the single scene-level owner of the `SimulationWorld`, deterministic simulation clock, and automatic schedule advancement.
- Refactored `scripts/world/npc_actor.gd`: actors no longer construct or advance private `SimulationWorld` instances. Each actor registers by stable `npc_id`, receives its initial snapshot, and applies central runtime snapshots to the location adapter and movement controller.
- Updated `scripts/world/first_slice_builder.gd` to configure one shared runtime with two NPC definitions and spawn Mina and Yui as separate scene actors. Mina transitions school → cafe at 07:01; Yui stays home until 07:02, then transitions to the park.
- Added `tests/godot/shared_npc_simulation_runtime_test.gd` covering one shared world, two registered actors, independent schedules, central transition events, and physical movement for both actors. Updated the existing NPC actor integration test to advance the shared runtime.
- Added the shared-runtime test to `.github/workflows/core-checks.yml`.
- GitHub Actions run [49024810363](https://github.com/ahora8019/hamsaye/actions/runs/49024810363): import/validation and all 14 Godot test steps completed successfully, including NPC actor integration and shared NPC runtime integration. No local Godot editor or iPhone visual/device test was performed.
- **Next engineering step:** introduce a small deterministic social interaction/event layer between nearby NPCs (proximity eligibility + interaction proposals + authoritative event validation), without adding cloud AI or hidden relationship scores yet. First add tests for proximity eligibility and event validity, then connect it to the shared runtime.


## NPC social proximity and encounter events — 2026-12-13

- Added `scripts/simulation/npc_social_interaction_agent.gd`. It deterministically proposes a pair encounter only for two distinct NPC IDs with finite world positions within a 2.5 m horizontal radius. Participant IDs are sorted; the agent does not mutate world state.
- Added `SimulationWorld.record_social_encounter` as the authoritative validation/commit path. It rejects malformed pairs, unknown/self participants, invalid/non-finite distances, distances outside 2.5 m, and NPCs without an active scheduled location. Accepted encounters enter the central event log with a stable day/minute/pair ID.
- The central runtime now evaluates registered actor pairs after simulation advancement, applies a 30 in-game-minute cooldown per pair, and asks the SimulationWorld to validate/record each proposal. Both participants receive a personal memory with `witnessed` provenance.
- Added unit tests for proximity proposals and validation, plus a real-scene integration test covering nearby detection, event creation, both personal memories, cooldown behavior, and rejection when actors are far apart. Wired both tests into `.github/workflows/core-checks.yml`.
- GitHub Actions run [49025324279](https://github.com/ahora8019/hamsaye/actions/runs/49025324279) completed successfully. Godot import and all 15 test steps passed, including the new social agent and runtime integration tests.
- A first integration-test attempt incorrectly checked for an event after calling `advance_minutes`, even though the runtime emits the event inside that call. The test was corrected to inspect the returned event array; implementation behavior was not changed to hide the failure.
- **Scope/limitations:** this is proximity-based encounter recording, not conversation, gaze/attention, animation, body-language, social intent, refusal, or relationship progression. No dialogue text is generated and no relationship score exists. The 2.5 m radius and 30-minute cooldown are provisional tuning values.
- **Next task:** build a deterministic social interaction proposal layer with intent/context (e.g. greeting, brief question, ignore/decline) and a validation policy that respects NPC activity and boundaries. Keep proposals separate from authoritative world mutation; record an interaction event only after both eligibility and acceptance rules pass. Add tests for busy NPCs, invalid intents, and refusal before adding any dialogue generator.


## NPC social decision and availability layer — 2026-12-13

- Added schedule-derived `social_availability` to `npc_schedule_agent.gd`. Active schedule blocks may declare `available`, `busy`, or `unavailable`; omitted values preserve backward-compatible `available` behavior, while unknown values fail closed to `unavailable`. Availability changes are reflected in snapshots and transitions even if activity/location stay the same.
- Expanded `npc_social_interaction_agent.gd` with deterministic intent evaluation for `greeting`, `brief_question`, and `invite_to_talk`. It validates participant IDs, shared non-empty scheduled location, proximity, and availability; enforces both initiator and target `blocked_intents`; and supports target response policies `accept`, `decline`, and `ignore`. Blocked/invalid proposals do not mutate world state.
- `SimulationWorld` now stores optional per-NPC `social_profile` data from definitions and exposes `attempt_social_interaction`. Valid accepted, declined, and ignored outcomes are written to the central event log and projected into both participants' memories with witnessed provenance. Busy/boundary-blocked attempts are not logged as completed interactions.
- The shared runtime exposes `request_social_interaction`, which verifies registered actors, body positions, proximity, and a five-simulation-minute per-pair/intent cooldown before calling the authoritative world method.
- Added tests for accepted/declined/ignored decisions, invalid intents and contexts, participant boundaries, busy/unavailable states, schedule availability defaults and transitions, event log outcomes, two-sided memories, runtime proximity, and cooldown. Wired the new tests into core CI.
- TDD red phase was observed: the new decision test failed on missing `evaluate_interaction`, and the schedule availability tests failed because the snapshot field was absent. After implementation, GitHub Actions run [49026106624](https://github.com/ahora8019/hamsaye/actions/runs/49026106624) completed successfully; import and all 18 Godot test steps passed.
- **Scope/limitations:** this is a deterministic interaction decision/recording layer, not autonomous social cognition. The runtime exposes an interaction request API but does not yet autonomously decide when an NPC initiates a greeting. Profiles are data-driven and optional; no per-character personality values have been authored yet. There is no dialogue generation, facial/body animation, gaze, relationship score, or persistent memory save system.
- **Next task:** add a minimal autonomous social-intent scheduler driven by per-NPC initiative and temperament parameters, with explicit refusal cooldowns and event-derived memory context. Keep it deterministic/offline first; only after that add dialogue content and animation hooks.


## Autonomous NPC social intent scheduler — 2026-12-13

- Added `scripts/simulation/npc_social_intent_scheduler.gd`, a deterministic proposal-only component. It uses per-NPC `initiative` (0–1), `temperament` (`reserved`, `balanced`, `outgoing`), and optional `preferred_intents` to choose a supported social intent without random-number state or world mutation.
- The scheduler only proposes when both NPCs have the same non-empty scheduled location and are socially available. It uses a stable string/minute hash so identical inputs produce identical proposals. Zero initiative preserves opt-out/backward-compatible behavior.
- Recent declined/ignored events are read from the initiating NPC's own event-derived memories. A remembered refusal suppresses another autonomous approach to that same target for 30 simulation minutes. This is a behavioral cooldown, not a relationship score.
- Integrated autonomous proposals into `NpcSimulationRuntime.advance_minutes`; every eligible pair is considered in stable NPC-ID order, at most one participant can be engaged by the autonomous pass in a simulation minute, and every proposal still passes through the existing proximity check, five-minute interaction cooldown, social decision agent, and authoritative SimulationWorld event validation.
- Added provisional profiles for the first two NPCs: Mina (`initiative: 0.35`, balanced) and Yui (`initiative: 0.25`, reserved). These are tuning defaults, not final character canon.
- Added `tests/godot/npc_social_intent_scheduler_test.gd` for zero initiative, deterministic proposal output, reserved temperament, refusal-memory cooldown, invalid initiative, busy state, and location mismatch. Extended the real-scene social runtime integration test to verify an autonomous Yui-initiated interaction.
- TDD red phase: CI run [49027041260](https://github.com/ahora8019/hamsaye/actions/runs/49027041260) failed at the new scheduler test before the scheduler implementation existed. The scheduler-only green run [49027105575](https://github.com/ahora8019/hamsaye/actions/runs/49027105575) passed after implementation. The full integration run after runtime/profile wiring, [49027158573](https://github.com/ahora8019/hamsaye/actions/runs/49027158573), completed successfully; both the NPC social runtime integration test and autonomous scheduler test passed, along with the rest of the Godot suite.
- **Scope/limitations:** autonomous initiation currently runs at simulation-minute cadence and only when actor bodies are already within 2.5 m and their schedule snapshots name the same location. There is no perception, gaze, conversation/dialogue, animation, relationship model, or persistence. Initiative/temperament values are hand-authored provisional parameters; no machine learning or cloud AI is involved.
- **Next:** add deterministic context-sensitive interaction selection using activity and event history, then implement a minimal dialogue exchange contract (NPC response intent, not generated prose) before facial/body animation. Keep all authoritative state changes in SimulationWorld and retain refusal/boundary semantics.


## Evidence-aware NPC dialogue context foundation — 2026-12-13

- Added `scripts/simulation/npc_dialogue_context_agent.gd`, a deterministic, proposal-only context builder. It requires two distinct NPCs at the same non-empty scheduled location, both socially available, and a supported intent.
- The context builder selects the newest eligible event from the initiator's own event-derived memories, within a 180-minute window and matching the current location. It currently recognizes activity changes, social encounters, and accepted social interactions. Unsupported event types, invalid provenance/confidence, future events, stale events, and low-confidence inferences are excluded.
- Topic IDs are derived from supported evidence or a neutral current-activity fallback (`school_day`, `cafe_life`, `surroundings`, `everyday_life`). Evidence metadata is retained: event ID, source, confidence, opening mode, and whether the target independently remembers the same event. No memory is copied between NPCs and no prose is fabricated.
- Integrated `build_dialogue_context(initiator_id, target_id, intent)` into `NpcSimulationRuntime`. It reads current snapshots and simulation time and delegates to the context agent; it does not mutate the world or event log.
- Added `tests/godot/npc_dialogue_context_agent_test.gd` for recency/location filtering, provenance-aware opening modes, shared-knowledge detection, neutral fallback, low-confidence inference rejection, and invalid contexts. Extended the real-scene social runtime integration test to verify an accepted interaction becomes a shared evidence-backed topic.
- TDD red phase: CI run [49027612228](https://github.com/ahora8019/hamsaye/actions/runs/49027612228) reached the new dialogue-context test and failed because the context agent did not yet exist. First green candidate exposed an incorrect test assumption: `invite_to_talk` is already a supported intent. The test was corrected to use an unsupported intent, without changing production behavior.
- Full Godot CI run [49027721015](https://github.com/ahora8019/hamsaye/actions/runs/49027721015) completed successfully, including import/validation, scene and layout checks, existing simulation/social tests, the new dialogue-context test, and memory/event-log tests.
- **Scope/limitations:** this is a dialogue context/evidence contract, not generated dialogue or a full turn-taking conversation system. It does not create natural-language lines, voice, gaze, facial/body animation, or persistent memory. The context topic taxonomy and 180-minute recency window are initial tuning values.
- **Next task:** add a deterministic dialogue-response contract (response intent, tone, and whether the NPC answers, asks back, declines, or disengages), with boundaries and memory provenance preserved. Keep authored/template content separate from context selection; do not introduce cloud AI or a hidden relationship score.


## H-001..H-006 simulation contract completion — 2026-12-14

Prepared red-phase acceptance tests for all six contract tasks were committed earlier (e7f5a8e); H-001 (scene-layer presence reporting: observed_at_location / in_transit / unverified; scheduled destinations never prove arrival) and H-002 (decision/committed-event outcome contract; blocked decisions never commit events, memories, or cooldown) were completed in commits 203709f..02e1c53. This session verified the full suite locally against those commits, then completed the remaining four tasks via TDD, each with its own implementation and acceptance-test commits:

- **H-003 (commits 5b7c0c6 impl, 35dc0a1 tests):** new acceptance test proves a batched N-minute advance produces the exact same authoritative snapshot as N single-minute advances across schedule boundaries and midnight rollover, with zero/negative deltas staying no-ops. `advance_minutes` was refactored into an explicit one-minute tick pipeline (`_tick_one_minute` + `_ordered_npc_ids`) so batched and stepped progression share one code path. Red-phase note: the existing per-minute loop already satisfied parity, so the pipeline extraction is the implementation step.
- **H-004 (commits 04fcbac impl, 3b55766 tests):** `snapshot_npc(npc_id)` returns one NPC's authoritative snapshot, exactly equal to its full-snapshot entry (unknown ids return empty); `snapshot_metrics()` reports npc_count, event_count, memory_count, and max_memories_per_npc as structural counts only. The acceptance test exercises 2/10/50/100 NPCs; no timing or performance claims are made because no measurement harness exists.
- **H-005 (commits 3ad1f77 impl, 68f5994 tests):** an accepted interaction is evidence of a `recent_interaction`, not a completed conversation; the `shared_conversation` topic is reserved for `npc.social.conversation.completed` events. `SimulationWorld.record_completed_conversation` is the only producer of that event type: it commits for two known, distinct, co-present NPCs (presence contract enforced, per-minute dedupe, transactional on rejection) and gives both participants a witnessed memory. Dialogue contexts keep exact evidence ids and only mark `shared_knowledge` when the target holds its own memory.
- **H-006 (commit e29604c impl):** `MemoryAgent.observe_event` rejects NaN/±inf confidence outright before any state change instead of letting `clampf` store them; finite confidence keeps the [0, 1] clamp. Duplicate event ids and invalid timestamps were already covered by the event log and memory agent suites.
- Local verification: all 19 Godot suites pass (import, scene smoke, layout, routing, adapters, movement, actor/runtime integration, clock, schedules, world, social decision/interaction/availability/intent, dialogue context, event log, memory). GitHub Actions Core checks run on every push to development; the H-005 interim commits failed as expected while the prepared H-006 red tests were still in place, and the final H-006 commit e29604c completed successfully (Core checks run 148), matching a local scratch-worktree rerun of all 19 suites.
- **Scope/limitations:** structural metrics are counts, not profiling; the completed-conversation recording path is authoritative but not yet wired to any scene-level conversation flow; no dialogue prose, animation, relationship scoring, persistence, or cloud AI is involved.
- **Next task:** wire conversation flow to the recording path, then perception/location resolution to retire the "unverified" fallback documented on `observed_locations`.


## Runtime consistency and validation hardening — 2026-12-14

- **H-001 follow-up:** removed the scheduled-destination fallback from physical presence. Unobserved NPCs now expose `unverified` with an empty physical location; social interactions, encounters, and completed conversations require `observed_at_location`. A route-anchor resolver and actor-side reporting mark schedule transitions as transit and report arrival only when the physical body reaches a location anchor.
- **H-003 follow-up:** moved runtime dispatch, proximity evaluation, and autonomous social intent evaluation into the one-minute loop. A batched runtime advance now evaluates every intermediate social opportunity in the same order as repeated one-minute advances.
- **H-004 follow-up:** runtime `get_npc_snapshot` delegates directly to `SimulationWorld.snapshot_npc`, avoiding repeated full-world snapshots in pair loops.
- **H-006 follow-up:** Event Log and Memory Agent reject wrong-typed IDs/types/timestamps and non-dictionary payloads before mutation; identifiers are trimmed and validated as non-empty strings.
- Regression tests now cover unverified presence, physical arrival, batched-vs-stepped runtime parity, direct per-NPC snapshot consistency, and malformed event/memory shapes.
- Test-first history: regression tests were committed before implementation in `2139bc2`; implementation follow-ups are `a8fe602` and `a527549`. The current CI run must pass before this follow-up is considered complete.
- No FPS, device-performance, NavMesh, or full-perception claim is made.


## Presence, runtime tick, and validation hardening — 2026-12-13

- Removed the schedule-destination fallback from authoritative NPC presence. Unobserved actors are `unverified` with an empty physical location; social events require verified presence.
- Connected scene actors to physical location reporting: schedule changes mark transit, and arrival is reported only when the body reaches a route-graph location anchor.
- Runtime fast-forward now executes world advancement, actor dispatch, proximity encounters, and autonomous intent evaluation once per simulation minute. A dedicated integration test compares a ten-minute batch with ten one-minute calls.
- Runtime snapshots now delegate to `snapshot_npc`; dispatch and autonomous pair evaluation reuse per-NPC snapshots. Presence pre-checks use the lightweight presence API rather than copying memories.
- Event Log and Memory Agent reject malformed ID/type/timestamp fields and incompatible payloads before mutation.
- RED regression tests landed at `2139bc2`; implementation and follow-up commits include `a8fe602`, `a527549`, `e0c927b`. A duplicate test declaration introduced during test consolidation was removed in `bb394ef`.
- Final Core CI: [run 49149802132](https://github.com/ahora8019/hamsaye/actions/runs/49149802132) passed all 19 Godot validation/test steps, including the new runtime parity, physical presence, strict Event Log, and Memory Agent tests.
- Web Preview remains failed/unverified; no export, deploy, iOS, or device test is claimed.
- No FPS or maximum-NPC performance claim is made. Structural snapshot tests and reuse are not substitutes for profiling.

 
## NPC visual awareness foundation (P-002) — 2026-12-13

- Added `NpcPerceptionSystem` as a shared scene service. Each NPC actor refreshes its own awareness snapshot every 0.25 seconds rather than raycasting every physics frame.
- The scan is omnidirectional and uses horizontal world distance with a configurable maximum range (default 12 m). A physics ray tests for intervening colliders; observer and target bodies are excluded from the occlusion query so only intervening geometry blocks sight.
- Visible results are deterministic: NPC ids are sorted, and each observation records horizontal distance and explicit line-of-sight evidence.
- NPC actors now expose `current_perception`; the system does not mutate SimulationWorld, create events, or write memories. This keeps perception as a read-only observation layer.
- RED proof: Core CI run on `da0631c` failed at the new perception test because the perception system file did not exist.
- Initial GREEN proof: Core CI [49152817852](https://github.com/ahora8019/hamsaye/actions/runs/49152817852) passed the direct range/occlusion tests. The actor-level awareness refresh was then added and verified in the follow-up below.
- Limitations: no directional FOV, hearing, light/stealth, non-NPC object sensing, semantic event recognition, memory write, or hardware performance profiling. Web Preview remains failed/unverified.
- Active development head at this log entry: `2b714feda5dd235d6d6c82c8c0643afbb69831ff`; `main` remains untouched.

- **P-002 actor-integration follow-up:** wired each `HamsayeNpcActor` to refresh its own `current_perception` snapshot every 0.25 seconds, and expanded the perception test to verify Mina and Yui independently detect one another in an unobstructed test area. The ray query excludes observer and target colliders and treats any intervening physics body on collision mask 1 as an occluder.
- Final P-002 Core CI: [run 49153166336](https://github.com/ahora8019/hamsaye/actions/runs/49153166336) passed all 20 Godot test scripts. Web Preview remains failed/unverified; `main` was not modified.


## Directional NPC visual awareness — P-003 — 2026-12-13

- Added an explicit `scan_directional` contract to the shared perception system. It evaluates a horizontal facing cone against the observer body's forward axis, with a default 120-degree field of view and fail-closed validation for invalid FOV values.
- Kept the previous `scan` API as a 360-degree omnidirectional wrapper for compatibility; scene NPC actors now call the directional scan.
- Updated NPC locomotion to rotate the body toward horizontal travel direction with interpolated yaw. This makes the visual facing axis follow route movement.
- Expanded perception tests to cover forward detection, side/rear rejection, invalid zero and over-360-degree FOV, and independent actor awareness after explicitly orienting Mina and Yui toward each other. Movement tests also assert that the body's forward axis turns toward travel.
- RED proof: Core CI [49154784775](https://github.com/ahora8019/hamsaye/actions/runs/49154784775) failed at the expected missing directional-scan assertion before implementation. The first implementation CI exposed a test-only GDScript type-inference issue; an explicit Vector3 annotation fixed it.
- GREEN proof: Core CI [49155014707](https://github.com/ahora8019/hamsaye/actions/runs/49155014707) passed all 20 Godot test scripts plus import validation.
- No hearing, acoustic obstruction, semantic event recognition, memory writes, device profiling, or real-device validation is claimed. The perception layer remains read-only.
- Next: implement hearing independently, with range/attenuation/occlusion tests. Keep auditory evidence separate from visual observations until provenance and memory integration are designed.


## Short-lived auditory evidence buffer — P-006 — 2026-12-13

- Added `HamsayeNpcPerceptionEvidenceAgent`, instantiated per known NPC by the shared runtime.
- The agent stores validated auditory observations separately from long-term memories and authoritative world events. Records are explicitly typed `auditory_observation`; they preserve sound/source IDs, sound category, distance, received loudness, occlusion, position, observation time, and expiry.
- Self-originated sounds, duplicate sound IDs, malformed types, non-finite values, invalid positions, and invalid TTL values are rejected without mutation.
- Evidence expires after 12 seconds by default, is bounded to 64 entries per NPC, and returns isolated snapshots in stable sound-ID order.
- Actor hearing refreshes submit observations to the runtime's per-NPC evidence buffer. This does not increment the NPC's long-term memory count.
- TDD red phase: Core CI [49160969903](https://github.com/ahora8019/hamsaye/actions/runs/49160969903) failed at the expected missing evidence-agent preload. Implementation commit: `7f58544`.
- Core CI [49161168024](https://github.com/ahora8019/hamsaye/actions/runs/49161168024) passed all 22 Godot suites after implementation.

## NPC goal and priority foundation — 2026-12-13

- GLM added `HamsayeNpcGoalAgent` as a standalone proposal/ranking component. It supports validated short-term and long-term goals, active/cancelled/completed transitions, and validated priority updates.
- `prioritize(needs, context)` combines base priority with need urgency (energy is inverted) and a small preferred-location match boost. Effective priority is clamped to [0, 1]; ties resolve by ascending goal ID.
- Ranking returns copies and never mutates stored goal state. The agent has no player, scene, world, relationship-score, or random-number dependency.
- Contract tests: `ede6be7`; implementation: `8a05d78`. We wired the goal-agent test into Core CI in `a61ee52`; [49161297552](https://github.com/ahora8019/hamsaye/actions/runs/49161297552) passed all 23 Godot test scripts.
- Scope limit: goal ranking is not yet a planner. Goals are not yet driven by the live internal-state runtime, and no action execution/interrupt layer exists.


## Auditory evidence in dialogue context — 2026-12-14

- Extended `HamsayeNpcDialogueContextAgent.build_context` with optional short-lived auditory evidence and an explicit monotonic-seconds clock input. Existing callers remain compatible.
- Durable, location-matched personal memories retain precedence. When no relevant memory exists, the initiator's own unexpired hearing observation may supply a `recent_sound` topic.
- Auditory context preserves sound category, received loudness, distance, and occlusion, but does not expose emitter identity as a dialogue fact. It sets `evidence_type=auditory_observation`, leaves `evidence_event_id` empty, and always uses question-only opening with `shared_knowledge=false`.
- Validation rejects malformed observations, non-finite/out-of-range signal values, invalid TTL (maximum 60 seconds), expired/future evidence, self-originated sounds, and evidence owned by another NPC. Newest observation wins with deterministic sound-ID tie-breaking.
- Runtime now supplies only the initiator's own active evidence buffer and current audio clock to dialogue context. Integration test verifies this path before a social encounter is recorded.
- TDD RED: [49161888126](https://github.com/ahora8019/hamsaye/actions/runs/49161888126) failed at the expected new method signature (too many arguments). Context GREEN: [49162030758](https://github.com/ahora8019/hamsaye/actions/runs/49162030758) passed all 23 Godot test scripts. Runtime integration GREEN: [49162177199](https://github.com/ahora8019/hamsaye/actions/runs/49162177199) passed import validation, smoke/layout checks, and all 23 Godot test scripts.
- Commits: contract test `cded8ec`; dialogue-context implementation `a2a047a`; runtime wiring and integration coverage `92ba4f5`.
- Limitations: no sound playback, speech recognition, semantic inference, long-term memory promotion, natural-language generation, or actual conversation flow. Web Preview remains failed; no local Godot, FPS, or device test is claimed.


## World-driven NPC internal state — 2026-12-14

- Added one `HamsayeNpcInternalState` instance per registered NPC inside `HamsayeSimulationWorld`. Need drift now advances exactly once per authoritative world minute, after the schedule resolves for that minute.
- Added explicit schedule metadata `sleeping: true/false`. For compatibility with existing schedules, `sleep`, `sleeping`, and `asleep` activity IDs infer sleep only when explicit metadata is absent. The schedule snapshot exposes `is_sleeping`; changes in sleep state participate in schedule-state transitions.
- Awake/sleep drift retains the existing tuning constants from the standalone internal-state model. Stress relaxes toward its baseline. No random state, relationship score, or affection meter was introduced.
- Per-NPC snapshots now include `internal_state` alongside the existing schedule/presence/memory data. Added world APIs for validated need stimuli, read-only internal-state snapshots, and consuming threshold-crossing observations.
- Threshold crossings are internal observations only; they do not append to the authoritative World Event Log. The world test verifies this separation, validation, and one-time consumption.
- Determinism: the existing batched-versus-stepped world parity test now also compares internal-state snapshots; a dedicated test covers awake-to-sleep-to-awake schedule transitions.
- TDD RED: [49164283570](https://github.com/ahora8019/hamsaye/actions/runs/49164283570) failed on the missing world-owned internal state and schedule sleep state. GREEN: [49164369814](https://github.com/ahora8019/hamsaye/actions/runs/49164369814) passed after implementation. Extended API/threshold tests: [49164495286](https://github.com/ahora8019/hamsaye/actions/runs/49164495286) passed import validation, smoke/layout checks, and all 24 Godot test scripts.
- Commits: implementation `e69af24`; need stimulus/threshold isolation tests `0db2306`.
- Limitations: needs currently affect snapshots and expose validated stimulus/threshold APIs, but do not yet drive goal selection, planner interruption, navigation, or animation. Need tuning is prototype-level, not a validated human-behavior model. No local Godot, FPS, or device test is claimed.

## Live NPC needs → goals → decision proposals — 2026-12-14

- Added per-NPC Goal Agent and Decision Agent ownership to `SimulationWorld`.
- Added world APIs to register goals and behavior options, retrieve deterministic goal rankings from the NPC's live internal-needs snapshot, queue interrupts, and request a decision proposal.
- The proposal path passes ranked goals to the Decision Agent and returns its advisory record. It does not execute actions, alter actor movement, write memories, or append to the authoritative Event Log.
- Added SimulationWorld integration coverage for need-sensitive ranking, unknown-NPC rejection, behavior-option fit bonus, interrupt supersession, and no event-log mutation.
- Core CI [49165725778](https://github.com/ahora8019/hamsaye/actions/runs/49165725778) passed all 24 validation/test steps.
- TDD note: the first test-only CI attempt was blocked by a malformed test-file boundary introduced during remote chunked editing (parse error, not a product assertion). The test file was reconstructed from the clean baseline, the contract tests were re-added, and the complete suite passed. The intended missing-behavior RED assertion was therefore not independently observed.
- Limitations: no initial goals/options are authored for Mina/Yui, no decision cadence or planner execution exists, and suggestions remain non-authoritative. No local Godot, device, FPS, export, or deployment validation is claimed.
- Implementation commit: `6609fef`; formatting repair/reconstruction: `8b4ee15`; final integration tests: `ef7b7e8`.


## Presence integrity review and runtime hardening — 2026-12-14

- Reviewed the live `development` code and H-001 presence flow.
- Found that `NpcSimulationRuntime.report_npc_observed_location` accepted any non-empty location ID. This could allow a fabricated location to be treated as verified co-presence.
- Added regression coverage for rejecting an unknown route-graph location and ensuring rejected reports do not mutate presence.
- Added route-graph validation for non-empty location reports. Empty location remains the explicit in-transit report.
- Found that `unregister_actor` removed the actor reference but retained its last observed location. This could leave stale physical presence after actor removal.
- Added regression coverage and fixed actor unregistration to clear the world presence to in-transit before removing the actor.
- Test commits: `6108cd5` (unknown location) and `d5bfc21` (stale presence).
- Fix commits: `50c462e` (route graph validation) and `57c39ae` (unregister cleanup).
- TDD RED: [49166324510](https://github.com/ahora8019/hamsaye/actions/runs/49166324510) failed on the two fabricated-location assertions; [49166377203](https://github.com/ahora8019/hamsaye/actions/runs/49166377203) failed on stale presence after unregister. GREEN: [49166385916](https://github.com/ahora8019/hamsaye/actions/runs/49166385916) passed the shared runtime regression plus all 24 Godot test scripts on implementation commit `57c39ae`.
- Web Preview continues to fail; no local Godot, export, device, FPS, or deployment validation is claimed.

- Follow-up review found a re-registration edge case: after runtime unregistration cleared world presence, the actor's cached last-reported location could suppress a new report when the same actor was registered again. Added `reset_presence_report_cache` and call it during registration before the initial snapshot.
- Re-registration regression: RED [49166604945](https://github.com/ahora8019/hamsaye/actions/runs/49166604945) failed on the missing fresh-presence report; GREEN [49166655236](https://github.com/ahora8019/hamsaye/actions/runs/49166655236) passed the full Core CI on commit `3b47d1a`, including all 24 Godot test scripts.

## H-001–H-006 integrated review and dialogue hardening — 2026-12-14

- Reviewed the live development implementation and existing regression suites for all six hardening tracks.
- H-001: confirmed physical presence is independent of schedule destinations, non-empty runtime location reports must resolve in the actor route graph, and unregister/re-register lifecycle resets both world presence and actor report cache.
- H-002: confirmed decision outputs and interrupts are advisory only; only explicit social interaction commit APIs append authoritative events and participant memories. Blocked/invalid attempts do not create facts or cooldowns.
- H-003: confirmed NpcSimulationRuntime.advance_minutes performs world ticks, snapshot dispatch, proximity checks, and autonomous social intent evaluation at every intermediate minute. Batched-versus-stepped coverage exists at world and runtime levels.
- H-004: confirmed per-NPC snapshot equality and structural 2/10/50/100-NPC test coverage. No timing/FPS claims are supported by this test.
- H-005: confirmed an accepted interaction is not a completed conversation; only record_completed_conversation creates the completed-conversation event, and shared knowledge requires both NPCs to hold their own memory. Found an integration gap: runtime dialogue context did not enforce physical distance within the shared district.
- H-006: found a normalization defect in WorldEventLog.append_event: validation and deduplication used trimmed identifiers, but stored records retained untrimmed values. get_event could therefore fail for a successfully accepted event. Added a regression test, observed RED [49167310523](https://github.com/ahora8019/hamsaye/actions/runs/49167310523), normalized stored event ID/type and lookup input, then observed GREEN [49167400380](https://github.com/ahora8019/hamsaye/actions/runs/49167400380).
- Assistant-owned dialogue integration: added a runtime physical-proximity check before constructing dialogue context. Both actors must have Body nodes and be within the same 2.5 m horizontal radius used by social interactions. Same-district but distant NPCs now receive no dialogue context. Added integration regression coverage; RED [49167430972](https://github.com/ahora8019/hamsaye/actions/runs/49167430972), GREEN/full Core CI [49167508289](https://github.com/ahora8019/hamsaye/actions/runs/49167508289).
- Implementation commits: Event Log normalization 7574809; dialogue proximity 4381ebc. Test commits: dbf084f; f7e7cca.
- Core CI [49167508289](https://github.com/ahora8019/hamsaye/actions/runs/49167508289) passed import validation, scene smoke, layout and all 24 Godot test scripts.
- Web Preview remains failed/unverified. No local Godot, export, deployment, device, FPS, or real performance benchmark is claimed.

## NPC multi-turn conversation sessions — 2026-12-14

- Added `scripts/simulation/npc_conversation_session_agent.gd` as a deterministic, in-memory conversation state machine. It has no authority to append world events or memories.
- A session starts only from a committed `npc.social.interaction.accepted` event and a matching live dialogue context (participant IDs and physical location must match). One active session per participant pair.
- The target replies first; turns alternate. Allowed actions: answer, ask_back, disagree, decline, ignore, change_topic, disengage, uncertainty.
- Decline, ignore, and disengage close the session without completed-conversation facts. Unsupported responses, wrong speakers, out-of-turn replies, malformed context, and duplicate active pair sessions are rejected.
- Sessions expire after 15 authoritative simulation minutes; runtime expires them on every minute tick. Unregistering either actor cancels its active session. Terminal history is bounded to 64 retained sessions.
- Integrated Runtime methods: `begin_conversation`, `submit_conversation_response`, `complete_conversation`, `get_conversation_session`.
- Explicit completion requires at least two turns and at least one turn from each participant, then revalidates live co-presence, physical range, availability, and original location. Only after `SimulationWorld.record_completed_conversation` commits does the session become completed and each participant receive a personal memory.
- Added unit coverage for accepted-event/context validation, alternating turns, explicit completion, terminal responses, duplicate sessions, invalid actions/speakers, defensive snapshots, and expiry.
- Added shared-runtime integration coverage proving that starting a session and taking turns do not create completed-conversation events or memories; explicit completion creates exactly one event and one personal memory for each NPC.
- TDD test history: initial test run exposed an assertion naming mismatch for `completed_turn_count`; corrected to the actual contract. Expiry test exposed an invalid fixture reusing one accepted event ID; corrected to use a distinct accepted event. Final Core CI [49168638688](https://github.com/ahora8019/hamsaye/actions/runs/49168638688) passed.
- Key commits: session state machine `7b62af4`; active-pair guard `4e08ae4`; runtime integration `9515c2b`; runtime test `a347e40`; session expiry `4542591` / `4f93e9b`; completion commit-boundary test `71f6e77`; corrected expiry fixture `83881e4`.
- No natural-language generation, speech playback, player-facing conversation UI, or player-typed dialogue input is claimed. Web Preview remains failed/unverified; no local Godot, device, export, or FPS profiling is claimed.


## Runtime authority and clock hardening — 2026-12-14

- Added `tests/godot/npc_runtime_authority_test.gd` and wired it into Core CI. The test verifies that NPC decision proposals remain advisory: no authoritative Event Log writes, no memory writes, and caller mutation of the returned proposal cannot mutate the agent's retained decision.
- The same test reproduced a real-time clock bug: `_process(NAN)` contaminated `_minute_accumulator`, so later valid frame deltas could never advance the simulation clock. RED: [49169206952](https://github.com/ahora8019/hamsaye/actions/runs/49169206952), failing only at the expected valid-frame recovery assertion.
- Fixed `_process` to reject non-finite/non-positive frame deltas before changing either real-time accumulator, and to reject a non-finite configured seconds-per-minute value. GREEN: [49169299601](https://github.com/ahora8019/hamsaye/actions/runs/49169299601).
- Added Runtime-level batch/step parity coverage: five-minute fast-forward versus five one-minute calls across midnight, comparing both authoritative snapshots and ordered emitted events. Full Core CI: [49169394111](https://github.com/ahora8019/hamsaye/actions/runs/49169394111) passed.
- Commits: authority test + CI wiring `9ebf67a`; runtime frame-delta fix `f864c3d`; runtime batch/step parity test `ed670b7`.
- No local Godot, device, export, Web Preview, FPS, or real performance benchmark is claimed. Web Preview remains failed/unverified.


## Deterministic NPC planner runtime — 2026-12-14

- Added `tests/godot/npc_planner_runtime_test.gd` and wired it into Core CI. The test verifies no early evaluation, five-minute cadence, ranked goal selection, timestamped advisory output, no event/memory side effects, queued interrupt timing, supersession, and goal cancellation invalidating stale suggestions.
- Implemented five-minute evaluation in `npc_simulation_runtime.gd`; each tick evaluates registered NPCs in stable ID order. Physical presence, not merely a scheduled destination, supplies optional location context.
- Exposed Runtime goal/behavior/interrupt/need registration APIs and latest-suggestion snapshots. Suggestions are copied and remain advisory.
- Added world/runtime goal cancel and complete APIs. A cancelled/completed goal cannot leave its old suggestion presented as current; no world event or memory is fabricated by a goal status transition.
- Core CI on cadence implementation `b2d4533`: [49170164044](https://github.com/ahora8019/hamsaye/actions/runs/49170164044) passed, including the new planner cadence integration test.
- Extended goal lifecycle test and implementation are in `88a95b3`; final full-suite result is pending at the time of this log update.
- No action executor, NPC-specific authored goals, movement integration, device test, or performance benchmark is claimed.


## NPC action execution boundary — 2026-12-14

- Added `tests/godot/npc_action_execution_runtime_test.gd` and wired it into Core CI. Coverage includes valid registered no-op dispatch, duplicate request rejection, unknown NPC, missing goal, cancelled/completed goal, superseded decision, unregistered action, failed precondition, and no Event Log/Memory side effects on rejection.
- TDD RED: the first contract run was initially not conclusive because the test did not explicitly assert API presence. Added a direct `has_method` guard. The resulting RED run [49172424341](https://github.com/ahora8019/hamsaye/actions/runs/49172424341) failed with “NPC action execution runtime API is not implemented yet.”
- Added `scripts/simulation/npc_action_executor.gd`: explicit action-ID registry, mandatory precondition and handler Callables, defensive context copies, in-flight duplicate protection, and successful request-ID retention for replay prevention.
- Integrated Runtime methods `register_npc_action_handler` and `execute_npc_action`. Runtime validates known NPC, request shape, current decision ID, current decision status, suggestion freshness, goal source, active goal/action match, and registered action before dispatch. A successful dispatch clears the consumed planner suggestion.
- The executor has no direct world/scene reference. The current test handler is intentionally a no-op returning a committed test result; it creates no Event Log or Memory entry. No gameplay action, NPC movement, need mutation, or authoritative action event is implemented yet.
- GREEN: Core CI [49172567775](https://github.com/ahora8019/hamsaye/actions/runs/49172567775) passed import validation and the complete configured Godot test suite, including the new action-execution test.
- Commits: test contract `163eeb0`; CI wiring `84baa97`; explicit RED guard `2ff1132`; executor `9c19afd`; Runtime integration `b057451`.
- Updated README and `docs/PROJECT_STATE.md` to reflect the live planner cadence and the limited scope of action dispatch.
- Web Preview [49172566686](https://github.com/ahora8019/hamsaye/actions/runs/49172566686) failed. No local Godot, real-device, export, FPS, or deployment validation is claimed.
- Next: author a small Mina/Yui goal, add one typed gameplay action with a matching SimulationWorld validation/commit API, and connect it to a visible response in the greybox. Do not register free-form or arbitrary world-mutating handlers.



## First autonomous gameplay action — 2026-12-14

- Added authoritative scripts/simulation/simulation_world.gd::commit_npc_action for one code-defined action: eat_snack. It requires the NPC to be physically observed at cafe; arbitrary action IDs, unknown NPCs, wrong/unverified presence, and hunger below the action threshold reject without side effects.
- Successful commit reduces hunger by 0.25 (clamped at zero), appends npc.need.action.committed with before/after values and location, and stores the same event in the actor's personal memory with new performed provenance. Added unit coverage for valid commit, wrong location, unverified presence, unsupported action, need change, Event Log, and performed memory.
- Runtime auto-registers the eat_snack handler and opts it into automatic execution. At each five-minute planner boundary, only explicitly automatic, goal-sourced handlers are attempted, in stable NPC ID order. Failed preconditions do not consume the request or goal; successful goal-backed commits complete the linked goal.
- FirstSliceBuilder now authors Mina's eat_lunch goal and matching eat_snack behavior option, with cafe as the preferred location. Yui has no authored gameplay goal yet.
- Added a temporary Eating Label3D feedback cue for two seconds after a successful Runtime action commit. Runtime notifies the registered actor only after the authoritative world action succeeds.
- RED/GREEN evidence: typed action + event/memory integration GREEN [49173645968](https://github.com/ahora8019/hamsaye/actions/runs/49173645968); automatic dispatch RED [49173726384](https://github.com/ahora8019/hamsaye/actions/runs/49173726384), GREEN [49173822148](https://github.com/ahora8019/hamsaye/actions/runs/49173822148); actor feedback RED [49173982481](https://github.com/ahora8019/hamsaye/actions/runs/49173982481), GREEN [49174023181](https://github.com/ahora8019/hamsaye/actions/runs/49174023181); additional Runtime-to-Actor integration GREEN [49174162787](https://github.com/ahora8019/hamsaye/actions/runs/49174162787).
- Commits include 7a3f784 (world commit), ba1949e (performed provenance), e420013 (Runtime handler), 1f312a9 (automatic cadence), fc3245a (Mina authored goal), 3fef2f0 (decision source validation), 3581feb (Actor feedback), 40bddeb (Runtime notification), 79c8955 (scene goal assertion), and 5a7f171 (Runtime/Actor integration test).
- Core CI [49174162787](https://github.com/ahora8019/hamsaye/actions/runs/49174162787) passed all 34 configured steps.
- Web Preview [49174161406](https://github.com/ahora8019/hamsaye/actions/runs/49174161406) failed. No local Godot, real-device, export, FPS, or deployment validation is claimed.
- Remaining: full timed scene validation of Mina naturally walking from school to cafe and then autonomously eating; only one gameplay Action exists, and no eating animation, food inventory, player action, save/load, or replay exists.


## Scene-level autonomous action verification — 2026-12-14

- Extended tests/godot/npc_actor_integration_test.gd to exercise the live FirstSlice scene's actual Runtime and Mina Actor. The test verifies physical presence via the Actor's route-graph refresh, confirms no action is committed before the next five-minute boundary, then advances to the boundary and asserts the snack event, performed memory, and visible Eating Label3D.
- This test uses an explicit test placement of Mina's body in the cafe region; it does not yet prove the full natural waypoint route from school to cafe in one uninterrupted timed scene.
- Core CI [49174454611](https://github.com/ahora8019/hamsaye/actions/runs/49174454611) passed all 34 configured steps, including scene layout, actor integration, action execution, and SimulationWorld tests.
- Current implementation/test commit: 2af7777ab179597dbc6a9783b6b756738ffeeacb. main remains untouched.


## Final scene cadence check — 2026-12-14

- Confirmed the real FirstSlice runtime auto-executes Mina's eat_snack action only at the five-minute planner boundary after the Actor reports physical presence in cafe.
- The integration test checks the action is not committed at minute 424, then is committed at minute 425, and verifies the performed memory and visible Eating feedback on the same scene Actor.
- Full Core CI [49174454611](https://github.com/ahora8019/hamsaye/actions/runs/49174454611) passed all 34 configured steps. The test deliberately positions the Actor in cafe; the natural school-to-cafe waypoint journey plus action remains the next full vertical-slice verification.


## Natural route-to-action integration — 2026-12-14

- Added `tests/godot/npc_autonomous_route_action_test.gd` and a dedicated Core CI step. It loads the real FirstSlice scene and verifies Mina's uninterrupted CharacterBody3D route from school through residential to cafe without teleporting.
- The test freezes automatic clock advancement, triggers the 07:01 schedule transition, checks authored intermediate waypoints, waits for route-graph-backed physical cafe presence, and then advances to the next five-minute planner boundary.
- On successful arrival, the runtime commits exactly one `eat_snack` action; the test verifies the authoritative action event, Mina's performed memory, and the Actor's visible Eating feedback.
- Initial RED run [49189357279](https://github.com/ahora8019/hamsaye/actions/runs/49189357279) exposed a real spawn collision: Mina and Yui shared the residential route anchor. Diagnostic position showed Mina stopped just outside the waypoint while Yui's CharacterBody3D occupied the target.
- Fixed spawn placement in `first_slice_builder.gd`: Yui now starts offset from the residential anchor while remaining inside the authored residential region. Added a regression assertion for non-overlapping NPC spawn bodies.
- Final GREEN Core CI [49189819685](https://github.com/ahora8019/hamsaye/actions/runs/49189819685) passed all 34 configured steps, including the new natural-route/action scenario.
- Implementation commits: test + CI `5d50595`, diagnostic `a7f5e0b`, spawn separation `1e69783`, final regression assertion/test `9e4d95a`.
- Current `development` HEAD: `9e4d95a6a9032641bcda6d138a5c70696bb40006`. `main` remains untouched at `5e9e501c756206168e379309d3fa6940e1367fa3`.
- Limitations: the graph still uses waypoint locomotion, not NavMesh/NavigationServer or full obstacle avoidance; only one gameplay Action is implemented. No local Godot run, real-device test, FPS benchmark, successful Web Preview, or deployment is claimed.


## In-app Android update foundation — 2026-12-14

- Added tests/godot/update_manager_test.gd with semantic-version ordering, stable-release validation, official repository URL checks, APK asset validation, and SHA-256 digest requirements. Wired it into Core CI. Contract/test commit: 49f499ffa6e79c049c36f9898f8459a680cc8f7c.
- Added scripts/update/update_manager.gd as an Android-only autoload. It checks GitHub Releases on startup, validates the official stable release, requires a tag-matched APK asset and SHA-256 digest, and shows changelog/checksum in an in-game AcceptDialog. The dialog opens only the official release page.
- project.godot now declares app version 0.2.0 and registers the updater autoload. README and Project State describe the actual scope.
- Validation: Core CI [49190796266](https://github.com/ahora8019/hamsaye/actions/runs/49190796266) passed Import and all configured Godot tests, including the updater contract. The first run [49190607110](https://github.com/ahora8019/hamsaye/actions/runs/49190607110) failed earlier in the unrelated player-conversation runtime test, so it did not reach the updater test; the later run passed after that test was corrected.
- Implementation commit: `f76a61a419eb0850433e3322e70789fd9a814e1e`.
- Limitations: this does not silently install or yet download/install the APK inside the app. A published signed APK, stable signing key, Android Internet export permission, and native PackageInstaller handoff remain required. No local Godot binary, Android export, or physical-device test is claimed.


## Player-to-NPC free-text conversation foundation — 2026-12-14

- TDD contract added for a separate player conversation session agent. It validates player/target context, starts with the player's turn, preserves exact free-text strings (including whitespace and Unicode), enforces alternating turns, rejects blank/oversized input, supports NPC terminal responses, player disengagement, expiry, and defensive snapshots.
- Runtime integration validates target actor registration, route-graph-backed player and NPC co-presence, physical range (2.5 m), target social availability, and authored response policy before opening a session. Each submitted turn revalidates physical proximity and location; loss of context cancels the session.
- The player is not added to the NPC registry. Player turns remain transient and do not write World Event Log facts or NPC memories. Target actor unregister and simulation expiry release the session.
- Added scene UI with free-text LineEdit, send/close controls, desktop E shortcut, and mobile/web TALK button. After a successful player turn, the panel preserves/displays the exact text and clearly states that natural NPC response generation is not yet connected; the composer waits for a response rather than fabricating one.
- Regression tests: `player_conversation_session_agent_test.gd`, `player_conversation_runtime_test.gd`, and `player_conversation_ui_test.gd`; Core CI step wiring included.
- Initial CI RED [49190474898](https://github.com/ahora8019/hamsaye/actions/runs/49190474898) exposed a test-script type-inference parse issue; fixed with explicit integer types. Core CI GREEN for runtime integration [49190796266](https://github.com/ahora8019/hamsaye/actions/runs/49190796266) passed all configured steps. UI integration Core CI GREEN [49191139601](https://github.com/ahora8019/hamsaye/actions/runs/49191139601) passed all configured steps, including the updater test added by the parallel Android update work.
- Implementation commits: session agent `715fa55`, runtime bridge `cf87951`, UI `c2d96af`, scene hookup `4836e24`, mobile TALK button `fc75adc`, UI regression test `c0a6e86`, CI `15a8758`.
- Current `development` HEAD at this update: `15a875826aefd525a67ff49bdf4fe7608b7c8459`. `main` remains unchanged at `5e9e501c756206168e379309d3fa6940e1367fa3`.
- Limitations: no natural NPC text generation, voice, player/NPC memory commit policy, device validation, or FPS benchmark. The UI currently submits the player's first turn and waits; a real response producer is the next dependency.


## Android compatibility and APK pipeline — 2026-12-14

- Live starting development HEAD: 2aa164dbdae8c74af85210e2ea9036adb0dc34c0.
- Confirmed the main scene already contains the touch overlay and Talk button, but no Android export preset existed. The updater also requires Android Internet permission.
- Added Android export preset (ARM64, landscape, immersive, Internet permission) with stable package ID com.ahora8019.hamsaye and project handheld orientation set to landscape.
- Updated mobile touch controls to detect Android explicitly and calculate scaled, bottom-safe positions for movement, jump and Talk buttons.
- Added Android export configuration tests and connected them to Core CI.
- Added a manual/push-triggered Android APK workflow that installs Godot 4.4.1 templates, Java 17 and Android SDK, signs with a temporary CI-only debug key, and uploads a 14-day debug APK artifact. It does not publish to GitHub Releases or use a production signing key.
- Real-device touch, keyboard/IME, performance, thermal and sustained-session testing remain required before calling the Android build release-ready.


## Android touch platform detection fix — 2026-12-14

- Core CI run 49191409550 caught a Godot 4.4.1 API mismatch: OS.get_features() is not available. The touch-control script now builds its feature list using OS.has_feature() and passes that list to the tested platform classifier.
- The previous CI run failed in the pre-existing web export configuration test while loading the shared mobile-controls script; the new Android-specific test was therefore skipped. Re-run Core CI after this correction.


## Android SDK workflow compatibility fix — 2026-12-14

- First Android APK workflow attempt failed in android-actions/setup-android because its default package list still requested the retired SDK package named tools.
- Restricted the setup action's initial package list to platform-tools; the workflow installs the required platform and build-tools packages explicitly in the next step.


## NPC response proposal foundation — 2026-12-14

- Added `HamsayeNpcResponseProposalAgent`, a deterministic, read-only policy that proposes one supported response action for a live player-to-NPC turn.
- Proposal requires an active session, the NPC to own the next turn, the last accepted turn to be the player's utterance, and matching target/location dialogue context.
- Authored `response_preferences` are considered in order; absent a preference, ask-mode and recent-sound contexts propose `ask_back`, otherwise the conservative default is `answer`.
- Proposals are explicitly non-authoritative and include source, reason, and conservative confidence. They do not append turns, world events, or memories.
- Runtime exposes `propose_npc_conversation_response(player_body, session_id)`; the caller must explicitly submit the chosen response through the existing validated response API.
- Added standalone agent tests and runtime assertions; Core CI run triggered by these commits is still being checked.
- This is response-action selection only: no natural-language generation, speech, model integration, or response text exists yet.

## Simulation Core execution plan — 2026-12-14

- Owner: Simulation Core workstream. Scope is NPC schedules, world/runtime authority, navigation/action execution, perception evidence, dialogue-memory integration, and performance measurement. Presentation work remains a separate workstream.
- Baseline inspected on branch `development` at `5af2518b46f29ba1b967466d462fba78bc84c329`; a separate Presentation test commit subsequently advanced the branch to `80618b34f39a98593152e89c44330d2a504662b1`. Re-read the live branch ref before every later code write. `main` is out of scope.
- Existing foundation confirmed in the tree: shared simulation runtime; schedule, needs, goals and advisory decision pipeline; visual/acoustic perception evidence; event-derived memory; dialogue context/session agents; waypoint-based NPC movement; one implemented `eat_snack` action; player conversation UI/session infrastructure.
- Important gap: existing movement is waypoint-based, not NavigationServer/NavMesh pathfinding. The planner is advisory and only the snack action is committed. Player conversation currently records input but has no genuine natural-language NPC response producer. Existing 2/10/50/100-NPC coverage is structural snapshot coverage, not a timing/FPS benchmark.
- S0 — Baseline and contracts: inspect live runtime, action executor, actor, route graph, perception, dialogue and CI; map authority boundaries; identify missing regression coverage. Exit: written dependency map and green baseline Core CI.
- S1 — Schedule-to-goal authoring: give Mina and Yui explicit, data-driven daily activities/goals and behavior options; preserve deterministic clock semantics and availability/boundary rules. Exit: tests prove schedule transitions yield valid goal context without fabricating world events.
- S2 — Navigation integration: replace/extend graph-only locomotion with NavigationAgent3D/NavigationServer path following, navigation-map readiness handling, arrival/stuck/repath behavior, and collision-safe movement. Keep route graph as semantic destination routing. Exit: scene integration test proves NPC travels school → cafe using a baked/runtime navigation map without teleporting or getting stuck; do not claim this until tested.
- S3 — Authoritative action execution: connect advisory planner suggestions to validated action proposals and explicit preconditions/commit outcomes. Expand beyond `eat_snack` only with authored, testable actions; ensure rejected actions have no event/memory side effects. Exit: end-to-end tests cover valid commit, invalid preconditions, interruption, cancellation and idempotency.
- S4 — Perception-to-decision: connect current visual/acoustic evidence to bounded, time-aware context for goals and social decisions; distinguish observation from verified world fact and prevent stale evidence from authorizing actions. Exit: tests cover visibility/occlusion, hearing expiry, confidence/provenance and deterministic decisions.
- S5 — Dialogue and memory: create a response pipeline that retrieves only relevant NPC-owned memories, respects limited knowledge and boundaries, and maps response intents to the existing answer/ask-back/disagree/decline/ignore/change-topic/disengage/uncertainty contract. Keep generated text advisory; only explicit validated conversation outcomes may update memory. Exit: integration tests prove grounding, refusal, uncertainty, privacy/knowledge boundaries and no invented facts.
- S6 — Resilience and simulation integrity: test schedule changes, interruption, actor removal/re-registration, fast-forward, save/load design constraints and deterministic replay boundaries. Persistence is not considered implemented until round-trip tests pass.
- S7 — Performance and language comparison: establish repeatable benchmark scenarios for 1/10/50/100 NPCs; measure simulation-only CPU time, frame/update cost, allocations where available, memory, and determinism separately from rendering. Compare GDScript and C# only on equivalent workloads and the actual target Godot version/platform; no language migration based on assumptions. Report Android ARM64 constraints and distinguish CI timing from device profiling.
- Delivery rules: each behavior change follows RED → GREEN → REFACTOR; run focused tests and the repository Core CI before marking a stage complete. Never claim real-device, FPS, NavMesh, natural-dialogue, persistence or C# performance results without corresponding evidence.
- Worklog rule: every implementation commit must append a dated entry describing changed files, behavior, tests/CI with run links, limitations, and next step. Documentation-only planning entries must be labelled as such.
- Initial next step: S0 audit of the live Simulation Core and CI, then select the smallest missing integration contract for S1. Do not edit Presentation-owned camera/UI/visual files; coordinate before touching shared scene-builder or project configuration files.


## Presentation camera input unification — 2026-12-14

- Updated `scripts/camera/third_person_camera.gd` with `apply_look_delta()`, a shared yaw/pitch path used by desktop mouse and mobile touch input.
- Added exported `touch_sensitivity`; mouse and touch remain independently tunable while pitch limits are shared. Invalid or non-positive sensitivity is ignored.
- Updated `scripts/ui/mobile_controls.gd` to call the camera's shared method rather than maintaining duplicate yaw/pitch math and hard-coded pitch limits.
- Added `tests/godot/third_person_camera_test.gd` and wired it into Core CI. The red-phase run [49195819316](https://github.com/ahora8019/hamsaye/actions/runs/49195819316) failed explicitly because the shared method was missing; the preceding scene smoke test passed.
- This change does not touch NPC simulation or the shared world builder. No visual editor review, real-device touch test, FPS profiling, or animation asset verification is claimed.
- Next: verify the green Core CI run, then audit responsive touch layout and the current player visual/animation hooks without changing Simulation Core-owned files.


## S1 schedule-aware goal ranking — RED contract — 2026-12-14

- Workstream: Simulation Core. Live starting branch head: a8dd262804ac44fe8ce6b48ff48d90e4cb825bc2. Presentation changes from the parallel workstream are present and were left untouched.
- Added regression contracts requiring goals to declare an optional `preferred_activity`, receive a deterministic +0.1 effective-priority boost when it matches the NPC's active schedule activity, and have the runtime pass the live schedule activity into planner context.
- Expected RED: current GoalAgent ignores `preferred_activity`, and Runtime planner context currently contains only observed physical location. Implementation is intentionally not included in this test-only commit.
- CI baseline at starting HEAD: Godot checks run [49195997047](https://github.com/ahora8019/hamsaye/actions/runs/49195997047) failed in the Presentation-owned third-person camera test (two pitch/orientation assertions); import and smoke test passed, remaining steps skipped. The Presentation stream subsequently pushed a camera-test correction; its CI result will be inspected separately.
- No production behavior changed in this RED commit. Next: implement schedule-aware goal validation/ranking and feed current activity into the planner, then add authored Mina/Yui schedule goals.


## Presentation camera milestone — GREEN — 2026-12-14

- The camera test's first implementation run exposed two incorrect test expectations: one requested a pitch beyond the configured -25° clamp, and the zero-delta assertion retained the old pre-clamp value. The test fixture was corrected; production camera behavior did not need a follow-up change.
- Camera-specific test and the complete configured Godot Core CI passed at presentation commit `a8dd262804ac44fe8ce6b48ff48d90e4cb825bc2`: [run 49196162018](https://github.com/ahora8019/hamsaye/actions/runs/49196162018).
- A later Simulation Core test-only commit `ad3fdfd7af3778ec4acdbf17f9bd9556fe3b4d3b` intentionally introduced a RED contract for schedule-aware goal ranking. Its current Core CI run fails only at `Run NPC goal agent tests` ([run 49196235384](https://github.com/ahora8019/hamsaye/actions/runs/49196235384)); the camera test had already passed on the preceding complete green run.
- Current camera acceptance: shared desktop/touch rotation API, separate sensitivities, shared pitch clamp, headless yaw/pitch/zero-delta/boundary tests.
- Still unverified: rendered camera framing and collision, multi-touch interaction on a physical phone, safe-area behavior across device aspect ratios, animation assets, and FPS/memory profiling.
- Next Presentation task: add responsive-layout regression coverage for the existing mobile movement/jump/TALK controls, then audit the player visual/animation extension point. Avoid Simulation Core-owned files.


## S1 schedule-aware goal ranking — implementation — 2026-12-14

- Implementation starting HEAD: dc0be7bf41cf23ad2fc73285e5e5a35ca77a32b7; Presentation stream files were not modified. A limited edit to the shared first-slice builder was necessary only to author NPC simulation profiles; no scene geometry, camera, lighting, or UI content was touched.
- `HamsayeNpcGoalAgent` now validates and stores optional `preferred_activity`; prioritization adds a deterministic +0.1 boost when the current schedule activity matches, in addition to the existing need and physical-location scoring.
- `HamsayeNpcSimulationRuntime.evaluate_npc_planners()` now passes each NPC's live `activity_id` from its authoritative schedule snapshot into goal-ranking context.
- First-slice profiles: Mina's `eat_lunch` goal is explicitly tied to `visit_cafe`; Yui now has `quiet_park_break` / `rest_in_park`, tied to `morning_at_park` and energy. The Yui behavior is deliberately advisory only: no action handler was added and no world action can be committed from this goal.
- Added first-slice integration assertions that Yui transitions to `morning_at_park`, receives the matching planner suggestion, and does not commit an unsupported action. Updated planner runtime regression expectations.
- TDD: RED contract commit `ad3fdfd`; implementation commit is awaiting CI evidence. The RED CI run [49196235384](https://github.com/ahora8019/hamsaye/actions/runs/49196235384) is queued at the time of this log update.
- Tests: Core CI will validate import, schedule-aware GoalAgent ranking, runtime planner integration, first-slice profile wiring, and the rest of the configured suite. No local Godot binary or physical-device validation is claimed.
- Next: inspect the RED/GREEN CI outcomes; if green, mark S1 complete and begin S2 NavigationAgent3D architecture with a test-first path-following contract. If red, fix only the failing Simulation Core test or coordinate any Presentation-owned failure.


## S1 schedule-to-goal integration — verified complete — 2026-12-14

- Core CI GREEN: [49196495596](https://github.com/ahora8019/hamsaye/actions/runs/49196495596) completed successfully on implementation commit `ec04c114440d029f2f4b4a00fbb69f07a22f95c9`. Import validation and every configured Godot test step passed, including first-slice layout, NPC GoalAgent, NPC planner runtime, autonomous route/action, perception, social, dialogue, memory, and Android export configuration tests.
- The Presentation-owned third-person camera test also passed in this run; the earlier failure at [49195997047](https://github.com/ahora8019/hamsaye/actions/runs/49195997047) was corrected by the parallel Presentation commit.
- S1 exit criteria met: current schedule activity is supplied to planner context; matching preferred-activity goals receive deterministic ranking preference; Mina's cafe goal and Yui's park-rest intent are authored; integration tests verify schedule transition and suggestion.
- Scope boundary: Yui's `rest_in_park` remains a suggestion only. No rest action handler or need mutation was introduced. Mina's existing `eat_snack` remains the only committed NPC gameplay action.
- No local Godot, physical Android device, FPS, or NavMesh validation is claimed.
- Next: S2 NavigationAgent3D. Preserve the semantic route graph as destination routing, add a navigation path-following layer with map readiness, arrival, stuck detection and repath handling. Before implementation, prove a navigation map can be built from the current first-slice geometry; do not silently fall back to waypoints and claim NavMesh success.


## S2 NavigationAgent3D — RED integration contract — 2026-12-14

- Starting branch HEAD: ca981321fd4d69b608c0a12a59566394e52ebcaa. The current controller is waypoint-only; no NavigationRegion3D exists in the live main scene.
- Added an integration contract for a runtime-baked NavigationRegion3D using the first-slice static collision geometry, navigation-map synchronization, a real NavigationAgent3D controller, and uninterrupted school-to-cafe physical movement.
- The semantic LocationRouteGraph remains responsible for schedule destinations and high-level route anchors; NavigationAgent3D must calculate local paths between those anchors. The existing waypoint controller remains only as an explicitly isolated test fallback, not as production success evidence.
- Godot 4.4 docs confirm NavigationAgent3D requires `get_next_path_position()` once per physics frame and requires valid navigation data; NavigationRegion3D supports runtime `bake_navigation_mesh()` and `bake_finished`. Avoidance is disabled initially because its documented per-agent cost is significant and must be justified by profiling. Sources: [NavigationAgent3D](https://docs.godotengine.org/en/4.4/classes/class_navigationagent3d.html), [NavigationRegion3D](https://docs.godotengine.org/en/4.4/classes/class_navigationregion3d.html), [NavigationMesh](https://docs.godotengine.org/en/4.4/classes/class_navigationmesh.html).
- Expected RED: the current scene has no `NpcNavigationRegion`, and the movement controller has no NavigationAgent3D integration. No production code is included in this contract commit.
- Next: add the region as a world-root sibling after FirstSlice geometry is built, bake static colliders (ground + building obstacles), wait for bake and physics-map synchronization, then implement NavigationAgent3D segment following, bounded stuck/repath behavior, and scene-level green coverage.


## S2 NavigationAgent3D — initial implementation — 2026-12-14

- Implementation starting HEAD: f67c61049c0e9bc6026131272c8e4f2a2a3c958d.
- Added a world-root sibling `NpcNavigationRegion` after FirstSlice collision geometry is generated. It runtime-bakes a NavigationMesh from static colliders only (world ground + building collision), with NPC-sized agent radius/height and bounded voxel resolution; it waits for a physics-frame synchronization before advertising readiness.
- NPC movement now creates a NavigationAgent3D. In the live world, semantic route-graph anchors are followed segment-by-segment through NavigationAgent3D path queries; the controller does not silently fall back to waypoints when a navigation region is configured. Isolated controller unit tests without a region retain the legacy waypoint mode.
- Added navigation map readiness gating, first-query handling, reachable/unreachable distinction, arrival progression, bounded stuck repaths, and explicit failure reason/state. RVO avoidance remains disabled pending crowd performance evidence.
- NPC Actor binds its movement controller to the world-root navigation region. Existing natural route/action test continues to assert authored route anchors and physical presence; new NavigationAgent3D integration test checks baked polygons and actual school-to-cafe movement.
- RED contract: `f67c610`; GREEN evidence is pending Core CI [run not yet available at log authoring time].
- Limitations: no dynamic crowd avoidance, off-mesh links, NavMesh rebaking on runtime world edits, or device performance validation. No real-device testing is claimed.
- Next: inspect Core CI; fix any baking, pathing, or scene-integration failures before marking S2 complete. Then add obstacle/stuck regression coverage and benchmark the 1/10/50/100 NPC path update cost.


## S2 deferred world-root navigation registration fix — 2026-12-14

- Core CI on initial implementation [49196948817](https://github.com/ahora8019/hamsaye/actions/runs/49196948817) passed import, camera, layout, route-graph, adapter and waypoint-controller checks, then failed the new NavigationAgent3D integration test.
- Root cause from CI logs: FirstSlice attempted to add its NavigationRegion3D sibling while the parent world root was still setting up children; Godot rejected the immediate `add_child()`, so the required region was absent. The region RID was also left unregistered at test exit.
- Corrected region registration to use `add_child.call_deferred()`. NPC actors now discover the deferred world-root region during snapshot application/physics processing. If a schedule destination was already assigned before the region appears, the movement controller upgrades that existing route to NavigationAgent3D instead of continuing on waypoint fallback.
- No changes to Presentation camera, mobile UI, materials, or lighting. Next CI must confirm region creation, bake completion, non-empty polygons, and physical school-to-cafe pathing.


## S2 navigation bake source-geometry correction — 2026-12-14

- Core CI on deferred-registration commit [49197047532](https://github.com/ahora8019/hamsaye/actions/runs/49197047532) passed project import, smoke, camera, layout, route graph, adapter, and waypoint controller tests, but the NavigationAgent3D integration test failed because the runtime bake produced zero polygons.
- Root cause: relying on implicit root-child geometry discovery did not capture the procedurally generated collider geometry in this runtime-created NavigationRegion3D.
- Changed to explicit `SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN` with the `npc_navigation_geometry` group. The world Ground collider and generated static building colliders are now explicitly tagged as navigation bake sources. The navigation bake still parses static colliders only; dynamic NPC/player bodies and decorative meshes are excluded.
- Next CI must confirm non-empty polygons and actual route traversal. If the bake remains empty, inspect the NavigationServer source-geometry parser directly rather than weakening the integration assertion.


## S2 NavigationAgent3D path diagnostics — 2026-12-14

- Core CI on collider-group bake commit [49197164930](https://github.com/ahora8019/hamsaye/actions/runs/49197164930) confirmed that the runtime bake now completes without the previous empty-mesh error, but Mina still does not reach cafe within 3000 physics frames.
- Added temporary integration-test diagnostics for region polygon count, NavigationServer map iteration, direct start-to-residential path query, NavigationAgent map/path state, route index, movement velocity, and controller failure state. Reduced the diagnostic movement window to 180 physics frames so a non-moving agent fails quickly with useful evidence.
- The NavigationAgent3D target vertical offset is also being reviewed: NPC CharacterBody origins sit 0.9 m above the ground-plane route anchors, so target-distance thresholds must account for horizontal arrival separately from vertical body offset.
- This is diagnostic test work only; no new success claim. Next: use the CI diagnostics to identify whether the issue is map registration, path query, target projection, or movement integration.


## S2 NavigationAgent3D target and diagnostic refinement — 2026-12-14

- Core CI on collider-group commit [49197164930](https://github.com/ahora8019/hamsaye/actions/runs/49197164930) produced a non-empty baked mesh but no physical cafe arrival within the original 3000-frame test window.
- The next diagnostic run [49197374554](https://github.com/ahora8019/hamsaye/actions/runs/49197374554) remained in the NavigationAgent3D integration step longer than expected. Removed the additional direct `NavigationServer3D.map_get_path()` call from the test to avoid an extra synchronous path query; retained map iteration and NavigationAgent state diagnostics.
- NPC body origins are 0.9 m above ground-level route anchors. Raised `target_desired_distance` to at least 1.0 m and made segment advancement require horizontal arrival within `arrival_radius`; a finished path outside that horizontal radius now fails explicitly instead of silently advancing the route.
- Added explicit empty-path detection after the first path query so an agent cannot remain stationary indefinitely while claiming an active route.
- Next: CI evidence must show map registration and movement state. No S2 completion claim until school-to-cafe physical movement passes.


## P-002 responsive mobile controls — 2026-12-14

- Added a deterministic `calculate_control_layout(viewport_size)` geometry function and routed the live touch overlay through it.
- Replaced the previous hard 0.8 minimum scale with viewport-aware scaling (0.45–1.0), based on both width and height. The movement cluster remains left-aligned; jump and TALK remain right-aligned and vertically stacked.
- Added layout contracts for compact landscape, common phone landscape, wide landscape, desktop-sized, and portrait viewports. Tests assert viewport bounds, no movement-button overlap, no movement/action overlap, and compact-vs-large scale behavior.
- Added the focused test to Core CI immediately after the camera test so Presentation validation runs before unrelated Simulation Core tests.
- Scope is limited to Presentation UI and its tests; no NPC runtime, planner, schedule, or world simulation files changed.
- Physical-device safe-area, multi-touch, readability, and real-frame visual verification remain pending.


## Repository hygiene and state reconciliation — 2026-12-14

- Reviewed the live `development` source HEAD `b2189364db75ab1440b2ef6ff8f357c242c85c3e`, its recursive tree, recent commits, branch comparison, README, project-state document, workflows and current Actions runs.
- The repository has only `main` and `development`. Their histories are divergent; no merge, rebase, reset, force update, branch creation or branch deletion was attempted. `main` was not modified.
- Kept the React/Three.js/Vite prototype and its small TypeScript test in place: repository policy explicitly preserves them as historical reference pending separate review. Kept `web/offline.html` because it is used by the active Godot Web/PWA export preset.
- Removed `export_presets.cfg` from `.gitignore` because the tracked Godot Web and Android presets are required configuration, not generated output.
- Fixed the Web Preview workflow credential gate. GitHub Actions does not permit direct `secrets.*` references in step `if` expressions; a short credential-check step now exposes only an `available=true/false` output, and deployment/skipped-deployment steps branch on that output. Token contents are not printed.
- Reconciled README and `docs/PROJECT_STATE.md` with the current architecture: schedule-aware Mina/Yui goals, the real `eat_snack` commit path, player conversation UI and response-proposal limitation, and the NavigationAgent3D status. The docs no longer claim that an old waypoint test proves NavMesh integration.
- Verification at the time of review: Android APK run [49247148601](https://github.com/ahora8019/hamsaye/actions/runs/49247148601) succeeded. Core CI run [49247148306](https://github.com/ahora8019/hamsaye/actions/runs/49247148306) had reached the NavigationAgent3D integration test but had not completed. The previous Web Preview run [49247145784](https://github.com/ahora8019/hamsaye/actions/runs/49247145784) failed before a runner job was created; the corrected workflow must be verified by its next run.
- Scope: documentation, tracked-export ignore hygiene and CI workflow credential gating only. No NPC gameplay logic, player movement, camera, controls or world simulation code changed.


## S2 NavigationAgent3D — grounded agent anchor regression — RED — 2026-12-14

- The corrected scene integration run [49368824177](https://github.com/ahora8019/hamsaye/actions/runs/49368824177) confirmed the NavigationRegion bake (109 polygons), shared world map and reachable two-point path. Mina nevertheless stayed at its initial body position with zero velocity for the full 3000-frame route window.
- Root cause narrowed to the navigation query origin: NPC CharacterBody origin is 0.9 m above the ground because the 1.8 m capsule is centered at the body origin. NavigationAgent3D is a Node and uses its parent Node3D position; it therefore begins above the navmesh by 0.9 m. The first path point remains at the actor's current horizontal position and the controller never receives a non-zero horizontal direction.
- Added a regression contract requiring a dedicated NavigationAnchor Node3D at ground height and a NavigationAgent3D child under that anchor. RED is expected until the controller provides this anchor.
- No production code changed in this RED commit. Next: add the anchor as a child of the CharacterBody with its local Y offset derived from the capsule bottom, then verify the real school → residential → cafe traversal.


## S2 NavigationAgent3D — grounded path origin implementation — 2026-12-14

- TDD RED: the new navigation-anchor contract at test commit `7032555d35e2a36eb7ed9e2e300d96fb9f9af985` requires the NavigationAgent3D to be parented beneath a Node3D at ground height. The prior full-route test showed a valid 109-polygon bake, synchronized shared map and reachable path but zero horizontal movement because the agent query origin was 0.9 m above the NavMesh.
- Implementation: `HamsayeNpcMovementController` now creates a `NavigationAnchor` Node3D under the CharacterBody3D. Its local offset is derived from the collision shape's lower extent (capsule, box, sphere or cylinder), with a conservative -0.9 m fallback. The CharacterBody origin and collision/perception positions remain unchanged.
- The NavigationAgent3D is now parented beneath the ground-aligned anchor. Its target desired distance matches the controller's arrival radius instead of the previous vertical-offset workaround of 1.0 m.
- The integration test now resolves the nested agent under `NavigationAnchor`, asserts ground-plane alignment, and continues to require real school → residential → cafe traversal using the same world navigation map.
- Next: use Core CI evidence to confirm the capsule feet align with the baked ground and that Mina physically reaches cafe. If this passes, add obstacle/unreachable-route tests before closing S2.


## S2 NavigationAgent3D — CharacterBody parent contract — RED — 2026-12-14

- Review of the official Godot 4.4 NavigationAgent tutorial showed the agent is a helper for its immediate parent actor: the caller must move that parent node after each `get_next_path_position()` update. The attempted intermediate `NavigationAnchor` therefore violated the API's parent-actor contract: navigation steered the anchor while the simulation moved the CharacterBody3D.
- Replaced the anchor contract with a RED scene contract: NPC CharacterBody origin must be at ground height; its capsule stays centered via a +0.9 m CollisionShape3D offset; NavigationAgent3D must be a direct Body child.
- No production code changed in this RED test commit. Next: align the NPC Body/capsule scene exactly like the player scene and restore direct NavigationAgent parenting.
- Source: Godot 4.4 “Using NavigationAgents” (https://docs.godotengine.org/en/4.4/tutorials/navigation/navigation_using_navigationagents.html).


## S4 Action Execution — Yui park-rest acceptance contract — RED — 2026-12-14

- Added a Runtime acceptance test for Yui's existing `quiet_park_break` / `rest_in_park` goal.
- The test requires the action to fail closed when schedule destination says park but observed physical presence remains residential, and when energy is sufficient. It then requires one automatic planner-boundary commit after Yui is physically observed at park and her energy is low.
- The committed result must raise energy within [0, 1], append exactly one typed `npc.need.action.committed` event at park, create Yui's individual `performed` memory, and complete her linked goal.
- This is a test-only RED contract; the runtime currently registers only `eat_snack`, so `rest_in_park` is expected to remain unregistered and the action acceptance assertion should fail.


## S2 NavigationAgent3D — direct parent actor correction — implementation — 2026-12-14

- TDD RED: Core CI [49370396560](https://github.com/ahora8019/hamsaye/actions/runs/49370396560) failed at the newly added direct-parent contract. The previous NavigationAnchor was present at y=0, but Godot's NavigationAgent3D helper controls its immediate parent; the test confirmed the CharacterBody was still at y=0.9 and no direct-child Agent existed.
- Rebuilt the NPC scene like the Player scene: CharacterBody origin at the floor, capsule CollisionShape3D and Visual offset upward by 0.9 m, NavigationAgent3D directly under Body. NPC actor initialization no longer raises the Body by 0.9 m.
- This preserves capsule height and visible placement while aligning navigation queries and body motion to the baked ground plane.
- S2 is still open until the physical school → residential → cafe integration test and full Core CI pass.


## S4 Action Execution — Yui park-rest implementation — implementation — 2026-12-14

- Added `rest_in_park` as a code-owned SimulationWorld action: it accepts only a registered NPC physically observed at park with energy at or below 0.65, recovers energy by 0.30 (clamped to 1.0), appends one typed action event and writes a personal performed memory.
- Registered the action in Runtime through ActionExecutor with a separate read-only park/energy precondition and an authoritative World handler. It participates in the existing five-minute automatic goal cadence; rejected attempts do not complete the goal or create side effects.
- Actor feedback now displays Eating for `eat_snack` and Resting for `rest_in_park`.
- Expanded actor integration coverage for the Resting feedback hook and aligned its test teleport with the new ground-level Body origin.
- New Runtime test already added in the preceding RED commit verifies schedule-vs-presence separation, sufficient-energy rejection, one automatic park-rest commit, energy recovery, a typed event, performed memory and goal completion.
- The Core CI workflow will move ActionExecutor tests before the longer NavigationAgent integration gate so the two failing slices are independently diagnosable.
- CI verification is pending; no S4 or S2 completion claim is made until the new run passes.


## S2 diagnostics and independent action CI gate — 2026-12-14

- Core CI on direct-body layout commit `3e65ce7c38df7cb04f99c3a099f7a610df34b372` passed import, smoke, presentation, first-slice, route graph, adapter and waypoint-controller checks. NavigationAgent integration still failed: region polygons=109, map valid/iteration=1, direct Agent parent=Body, Body origin=(0,0,-8), but Mina remained stationary. S2 remains open.
- Added per-physics diagnostic capture of the actual next path position and desired horizontal velocity. The scene test now also reports NavigationAgent path index and full path, floor state and collision count. This distinguishes a path-progress issue from CharacterBody collision or a zero steering vector.
- Moved the focused ActionExecutor Runtime test before the longer NavigationAgent integration step in Core CI. This ensures the new Yui park-rest acceptance test runs and reports its own outcome even while S2 is still under investigation.
- Corrected the First Slice test message: schedule-matched Yui must not rest while physical presence remains residential.


## Simulation Core roadmap and status reconciliation — 2026-12-14

- Added `docs/SIMULATION_CORE_ROADMAP.md` as the execution contract for S1–S6. Each milestone includes implemented foundation, remaining work and testable exit criteria. The roadmap preserves the project's authority, provenance, presence and determinism invariants.
- Updated README and `docs/PROJECT_STATE.md` to reflect the two action types. The Yui park-rest Runtime acceptance test passed in Core CI run [49372396905](https://github.com/ahora8019/hamsaye/actions/runs/49372396905) before the NavigationAgent integration step.
- Current CI evidence at authoring: import, smoke, camera, mobile controls, first-slice, route graph, adapter, waypoint controller and ActionExecutor passed; NavigationAgent3D physical movement test remained in progress. Web/PWA export [49372396753](https://github.com/ahora8019/hamsaye/actions/runs/49372396753) succeeded. Android debug APK run [49372396810](https://github.com/ahora8019/hamsaye/actions/runs/49372396810) remained in progress.
- No S2 completion, real-device validation, FPS benchmark, production release or natural-language dialogue capability is claimed.


## S2 NavigationAgent3D — initial voxel waypoint tolerance — implementation — 2026-12-14

- Core CI on diagnostic commit `4a0d1c0a910d47a6e167f354e810353fbc9abd9a` confirmed: the baked surface has 109 polygons, NavigationServer map and Agent map are synchronized, and the path is reachable. The start path point returned at `(0.0, 0.5, -8.0)` while the CharacterBody is at `(0.0, 0.0, -8.0)`; this 0.5 m vertical bake/voxel offset became a zero horizontal steering vector, so the Agent never advanced past its first path point.
- Raised `path_desired_distance` from 0.35 m to `max(arrival_radius, 0.75)` so the Agent can consume the initial projected start waypoint despite the observed half-metre vertical offset. The final target threshold remains the tighter arrival radius; the controller still checks horizontal physical arrival before advancing semantic route anchors.
- The full school → residential → cafe physical-movement test remains the acceptance gate. This is not a completion claim until that test and the full Core CI pass.


## S2 NavigationAgent3D — actor integration assertion alignment — 2026-12-14

- NavigationAgent3D integration test passed on commit `0f76c8804fc62b331dc64a3986729c7e8a8f4959`: Mina traversed the baked route and reached cafe presence. This confirms S2's core physical-travel behavior; overall Core CI then exposed one stale assertion in the separate NPC Actor integration test.
- The stale assertion queried `get_desired_velocity()` immediately after schedule destination assignment. In navigation mode this API intentionally returns the currently applied Body velocity, which is still zero until the first physics tick; it does not synchronously calculate the next NavigationServer steering vector.
- Updated the Actor integration test to assert the navigation request is accepted/pending or active immediately, while retaining the existing 30-physics-frame assertion that the CharacterBody actually moves. This preserves the physical behavior gate instead of weakening it.
- Re-run the full Core CI; S2 is not reported fully closed until all later Actor, autonomous route/action and simulation tests pass.


## S2 NavigationAgent3D — COMPLETE — 2026-12-14

- Root cause: the baked NavigationMesh start point was projected to `(0.0, 0.5, -8.0)` while the CharacterBody floor origin was `(0.0, 0.0, -8.0)`. The 0.5 m vertical-only start offset flattened to zero horizontal steering, leaving the Agent at path index 0.
- Fix: raised `path_desired_distance` to `max(arrival_radius, 0.75)` to consume the projected start waypoint while keeping the final target threshold and horizontal physical-arrival check strict. The Agent is a direct child of the ground-level CharacterBody; the collision capsule and visual remain offset +0.9 m.
- The NavigationAgent3D scene test passed on commit `0f76c8804fc62b331dc64a3986729c7e8a8f4959`: 109 polygon bake, synchronized shared map, physical movement across school → residential → cafe and verified cafe presence.
- A later full Core CI exposed a stale Actor integration assertion that queried applied velocity synchronously before the first physics tick. Updated the test to assert the navigation request was accepted and retained the real 30-physics-frame CharacterBody displacement requirement.
- Final GREEN: Core CI [49373348163](https://github.com/ahora8019/hamsaye/actions/runs/49373348163) passed all 44 configured steps on verified head `daf3aa81e5846c4a0911e4b994f381f5ff30dff7`, including NavigationAgent3D, autonomous route/action and NPC Actor integration.
- Web/PWA export [49373348180](https://github.com/ahora8019/hamsaye/actions/runs/49373348180) succeeded on the same head. Android debug APK [49373022685](https://github.com/ahora8019/hamsaye/actions/runs/49373022685) succeeded on the immediately preceding code head `0f76c880`; the remaining commit only changes a test assertion and Worklog.
- S2 is complete. Remaining nav limitations: RVO/crowd avoidance is disabled pending profiling; runtime NavMesh rebaking and obstacle-dynamic updates are not implemented. No physical-device test or FPS benchmark is claimed.

## S4 Action Execution — first two NPC actions verified — 2026-12-14

- `eat_snack` and `rest_in_park` now share the same validated ActionExecutor → SimulationWorld commit boundary.
- Yui's `rest_in_park` test proves schedule destination does not substitute for physical presence, sufficient energy rejects the action, and only a tired NPC observed at park can recover energy and create one typed authoritative event plus a personal performed memory.
- NPC Actor integration verifies the Resting cue as well as the existing Eating cue. Both Runtime and Actor tests passed in Core CI [49373348163](https://github.com/ahora8019/hamsaye/actions/runs/49373348163).
- Two tested action vertical slices are complete; additional reversible activities and interrupt/cancellation rules remain in S4.


## S3 — sensory evidence promotion contract — RED test — 2026-12-14

- Added memory-agent acceptance tests for promoting one NPC's validated auditory observation into private personal knowledge with explicit `heard` provenance.
- The contract requires observer identity, external source, finite bounded loudness/distance and a stable sound ID; duplicate observations are rejected.
- The promoted record is explicitly `npc.perception.heard_sound`, not a claim that the implied physical event occurred. It must not append to the authoritative World Event Log.
- RED expected on this test-only commit: the world promotion API and `heard` provenance are not implemented yet.


## S3 — sensory evidence promotion — GREEN implementation — 2026-12-14

- Added explicit `heard` memory provenance and a validated `SimulationWorld.record_perception_memory` boundary. It checks observer ownership, external source identity, stable sound ID, semantic sound category, finite distance/position and loudness in (0, 1].
- A promoted record is named `npc.perception.heard_sound`; it stores the observed category/source/range/loudness/occlusion/position and a bounded confidence estimate. It does not claim the source actually performed an implied action and does not append a World Event.
- Added `NpcSimulationRuntime.promote_heard_evidence_to_memory`: a caller must explicitly request promotion by sound ID, and the runtime can promote only still-active evidence already captured for that same NPC. Expired or another NPC's evidence cannot be promoted.
- Tests cover accepted personal memory, explicit provenance, no world-event side effect, deduplication, wrong observer, self-generated sound, malformed loudness, NaN distance and non-finite position.
- Full Core CI is required before calling this slice complete. The first test-only commit was pushed as `e368303`; GitHub did not return a workflow run for that SHA at the first query, so RED execution was not independently observed. GREEN will be judged by the resulting CI run.
