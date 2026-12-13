extends SceneTree

const SimulationWorld = preload("res://scripts/simulation/simulation_world.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_initializes_npcs_at_world_time()
	_test_does_not_repeat_unchanged_activity()
	_test_advances_clock_and_agents_together()
	_test_processes_intermediate_schedule_transitions()
	_test_emits_transitions_in_stable_npc_order()
	_test_adds_day_to_transition_events()
	_test_rejects_invalid_deltas_without_mutation()
	_test_snapshots_npcs_in_stable_order()
	_test_memory_requires_explicit_event_observation()
	_test_same_event_can_be_remembered_differently()
	_test_rejects_unknown_memory_targets_and_events()
	_test_records_valid_social_encounters_for_both_participants()
	_test_rejects_invalid_social_encounter_proposals()
	_test_encounters_across_different_locations_are_rejected()
	_test_observed_locations_drive_encounter_presence()
	_test_npc_in_transit_is_not_present_at_a_location()
	_test_snapshot_exposes_presence_contract()
	_test_unverified_presence_cannot_create_social_facts()
	_test_records_accepted_and_declined_social_interactions()
	_test_blocked_interaction_is_never_a_committed_event()
	_test_rejects_non_finite_confidence_for_world_memories()
	_test_batch_advance_equals_single_minute_steps()
	_test_per_npc_snapshot_contract_scales()
	_test_records_explicit_completed_conversations()
	_test_internal_state_is_advanced_by_authoritative_world_ticks()
	_test_internal_state_sleep_uses_schedule_metadata()
	_test_internal_state_batch_matches_stepped_world_progression()
	_test_internal_state_stimuli_and_threshold_events_stay_separate()
	_test_world_owns_goal_ranking_from_live_needs()
	_test_world_decision_is_advisory_and_interruptible()
	_test_commits_typed_snack_action_only_at_cafe()

	if failures > 0:
		push_error("Hamsaye simulation world tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye simulation world tests passed.")
	quit(0)


func _test_initializes_npcs_at_world_time() -> void:
	var world = SimulationWorld.new([
		{
			"npc_id": "npc_a",
			"schedule": [
				{"activity_id": "morning_walk", "location_id": "park", "start_minute": 400, "end_minute": 450}
			]
		}
	])
	var state: Dictionary = world.snapshot()["npcs"][0]
	_expect(state.get("activity_id") == "morning_walk", "NPC should resolve its activity at the world's initial time.")
	_expect(state.get("location_id") == "park", "Initial NPC state should include its scheduled location.")


func _test_advances_clock_and_agents_together() -> void:
	var world = SimulationWorld.new([
		{
			"npc_id": "npc_a",
			"schedule": [
				{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 540}
			]
		}
	], 1, 479)
	var events: Array = world.advance_minutes(1)
	var snapshot: Dictionary = world.snapshot()
	_expect(snapshot["clock"] == {"day": 1, "minute_of_day": 480}, "World clock should advance by the requested delta.")
	_expect(snapshot["npcs"][0]["activity_id"] == "class", "NPC schedule should resolve against the advanced world time.")
	_expect(events.size() == 1, "Entering a scheduled activity should emit one transition.")


func _test_emits_transitions_in_stable_npc_order() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_z", "schedule": [
			{"activity_id": "study", "location_id": "library", "start_minute": 600, "end_minute": 700}
		]},
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "club", "location_id": "gym", "start_minute": 600, "end_minute": 700}
		]}
	], 1, 599)
	var events: Array = world.advance_minutes(1)
	_expect(events.size() == 2, "Both NPCs should emit a transition at the same world minute.")
	_expect(events[0].get("npc_id") == "npc_a", "Events should be ordered by NPC id, not input order.")
	_expect(events[1].get("npc_id") == "npc_z", "Stable ordering should include every transitioning NPC.")


func _test_adds_day_to_transition_events() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "night_shift", "location_id": "station", "start_minute": 0, "end_minute": 10}
		]}
	], 2, 23 * 60 + 59)
	var events: Array = world.advance_minutes(1)
	_expect(events.size() == 1, "Crossing midnight into a scheduled activity should emit a transition.")
	_expect(events[0].get("day") == 3, "Transition event should carry the new in-game day.")
	_expect(events[0].get("minute_of_day") == 0, "Transition event should carry the new minute of day.")


func _test_rejects_invalid_deltas_without_mutation() -> void:
	var world = SimulationWorld.new([], 4, 600)
	var before: Dictionary = world.snapshot()
	_expect(world.advance_minutes(0).is_empty(), "Zero-minute advance should emit no events.")
	_expect(world.advance_minutes(-10).is_empty(), "Negative-minute advance should emit no events.")
	_expect(world.snapshot() == before, "Rejected deltas must not change clock or NPC state.")


func _test_snapshots_npcs_in_stable_order() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_c", "schedule": []},
		{"npc_id": "npc_a", "schedule": []},
		{"npc_id": "npc_b", "schedule": []}
	])
	var npcs: Array = world.snapshot()["npcs"]
	_expect(npcs[0]["npc_id"] == "npc_a", "Snapshots should sort NPCs by id.")
	_expect(npcs[1]["npc_id"] == "npc_b", "Snapshots should keep deterministic order.")
	_expect(npcs[2]["npc_id"] == "npc_c", "Snapshots should include all registered NPCs.")



func _test_unverified_presence_cannot_create_social_facts() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	_expect(world.get_npc_presence("mina").get("status") == "unverified", "A schedule destination without scene observation must remain unverified.")
	_expect(str(world.get_npc_presence("mina").get("location_id", "")) == "", "Unverified presence must not expose the scheduled destination as a physical location.")
	_expect(world.record_social_encounter(["mina", "yui"], 1.0).is_empty(), "Unverified co-scheduled NPCs must not create an encounter.")
	_expect(world.record_completed_conversation(["mina", "yui"], "unsupported").is_empty(), "Unverified co-scheduled NPCs must not create a completed conversation.")
	var interaction: Dictionary = world.attempt_social_interaction("mina", "yui", "greeting", 1.0)
	_expect(interaction.get("committed_event", {}).is_empty(), "Unverified co-scheduled NPCs must not commit an interaction.")
	_expect(world.event_log.size() == 0, "Unverified presence must not create authoritative social events.")


func _test_commits_typed_snack_action_only_at_cafe() -> void:
	var world = SimulationWorld.new([{"npc_id": "mina"}], 1, 420)
	var before: Dictionary = world.get_npc_internal_state_snapshot("mina")
	_expect(world.commit_npc_action("mina", "eat_snack").get("committed") == false, "A snack action must reject unverified physical presence.")
	_expect(world.event_log.size() == 0, "Rejected snack actions must not create world events.")
	_expect(world.get_npc_internal_state_snapshot("mina") == before, "Rejected snack actions must not change internal needs.")
	_expect(world.report_npc_observed_location("mina", "park"), "The test should be able to report a physical location.")
	_expect(world.commit_npc_action("mina", "eat_snack").get("committed") == false, "A snack action must reject locations other than the cafe.")
	_expect(world.event_log.size() == 0, "Wrong-location rejection must not create world events.")
	_expect(world.report_npc_observed_location("mina", "cafe"), "Mina should be observed at the cafe.")
	_expect(world.commit_npc_action("mina", "drink_coffee").get("committed") == false, "The world must reject unregistered action IDs.")
	var committed: Dictionary = world.commit_npc_action("mina", "eat_snack")
	_expect(committed.get("committed") == true, "The typed snack action should commit for an NPC at the cafe.")
	_expect(world.event_log.size() == 1, "A successful typed action should create exactly one world event.")
	_expect(world.get_npc_internal_state_snapshot("mina").get("needs", {}).get("hunger", 1.0) < before.get("needs", {}).get("hunger", 0.0), "A snack action should reduce hunger.")
	var memories: Array = world.snapshot_npc("mina").get("memories", [])
	_expect(memories.size() == 1 and memories[0].get("source") == "performed", "The acting NPC should remember its own action with performed provenance.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _test_does_not_repeat_unchanged_activity() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "study", "location_id": "library", "start_minute": 400, "end_minute": 500}
		]}
	], 1, 420)
	var events: Array = world.advance_minutes(1)
	_expect(events.is_empty(), "World should not repeat an activity event while an NPC remains in the same activity.")


func _test_processes_intermediate_schedule_transitions() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 500},
			{"activity_id": "club", "location_id": "gym", "start_minute": 520, "end_minute": 540}
		]}
	], 1, 479)
	var events: Array = world.advance_minutes(61)
	_expect(events.size() == 4, "Large time advances should preserve every intermediate activity transition.")
	if events.size() == 4:
		_expect(events[0]["minute_of_day"] == 480, "First transition should occur at the class start.")
		_expect(events[0]["activity_id"] == "class", "First transition should enter class.")
		_expect(events[1]["minute_of_day"] == 500, "Second transition should occur when class ends.")
		_expect(events[1]["activity_id"] == "idle", "Second transition should enter idle fallback.")
		_expect(events[2]["minute_of_day"] == 520, "Third transition should occur at club start.")
		_expect(events[2]["activity_id"] == "club", "Third transition should enter club.")
		_expect(events[3]["minute_of_day"] == 540, "Fourth transition should occur when club ends.")
		_expect(events[3]["activity_id"] == "idle", "Fourth transition should return to idle.")



func _test_memory_requires_explicit_event_observation() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 540}
		]},
		{"npc_id": "npc_b", "schedule": []}
	], 1, 479)
	var events: Array = world.advance_minutes(1)
	_expect(events.size() == 1, "World should create a real activity event.")
	var event_id: String = events[0]["event_id"]
	_expect(world.has_method("observe_event_for_npc"), "World should expose explicit per-NPC event observation.")
	if not world.has_method("observe_event_for_npc"):
		return
	_expect(world.observe_event_for_npc("npc_a", event_id, "witnessed", 0.95), "An NPC should be able to record an event it witnessed.")
	var snapshot: Dictionary = world.snapshot()
	_expect(snapshot["npcs"][0]["memories"].size() == 1, "Observing NPC should receive one personal memory.")
	_expect(snapshot["npcs"][1]["memories"].is_empty(), "Other NPC must not learn the event automatically.")
	_expect(snapshot["npcs"][0]["memories"][0]["source"] == "witnessed", "Personal memory should retain its provenance.")


func _test_same_event_can_be_remembered_differently() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 540}
		]},
		{"npc_id": "npc_b", "schedule": []}
	], 1, 479)
	var events: Array = world.advance_minutes(1)
	var event_id: String = events[0]["event_id"]
	_expect(world.has_method("observe_event_for_npc"), "World should expose explicit per-NPC event observation.")
	if not world.has_method("observe_event_for_npc"):
		return
	_expect(world.observe_event_for_npc("npc_a", event_id, "witnessed", 0.95), "Witness should remember the event.")
	_expect(world.observe_event_for_npc("npc_b", event_id, "told", 0.55), "Listener should remember what they were told.")
	var snapshot: Dictionary = world.snapshot()
	var memory_a: Dictionary = snapshot["npcs"][0]["memories"][0]
	var memory_b: Dictionary = snapshot["npcs"][1]["memories"][0]
	_expect(memory_a["source"] == "witnessed" and memory_b["source"] == "told", "The same event should retain different personal perspectives.")
	_expect(memory_a["confidence"] != memory_b["confidence"], "Confidence should belong to each NPC's memory, not the world event.")


func _test_rejects_unknown_memory_targets_and_events() -> void:
	var world = SimulationWorld.new([{"npc_id": "npc_a", "schedule": []}])
	_expect(world.has_method("observe_event_for_npc"), "World should expose explicit per-NPC event observation.")
	if world.has_method("observe_event_for_npc"):
		_expect(not world.observe_event_for_npc("missing_npc", "missing_event", "told"), "Unknown NPC should not receive memories.")
		_expect(not world.observe_event_for_npc("npc_a", "missing_event", "told"), "Unknown world event should not be remembered.")


func _test_records_valid_social_encounters_for_both_participants() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "study", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	world.report_npc_observed_location("mina", "school")
	world.report_npc_observed_location("yui", "school")
	var event: Dictionary = world.record_social_encounter(["yui", "mina"], 1.25)
	_expect(not event.is_empty(), "A valid nearby pair at one shared location should create a social encounter event.")
	_expect(event.get("event_type") == "npc.social.encounter", "Social encounter should use its dedicated event type.")
	_expect(event.get("payload", {}).get("participant_ids", []) == ["mina", "yui"], "Encounter participants should be stored in stable order.")
	_expect(event.get("payload", {}).get("location_ids", []) == ["school", "school"], "A shared-location encounter should record one matching location for both participants.")
	var npcs: Array = world.snapshot().get("npcs", [])
	_expect(npcs[0].get("memories", []).size() == 1 and npcs[1].get("memories", []).size() == 1, "Both participants should remember their shared encounter.")
	_expect(npcs[0]["memories"][0].get("source") == "witnessed", "Participant memory should record direct experience provenance.")


func _test_rejects_invalid_social_encounter_proposals() -> void:
	var world = SimulationWorld.new([{"npc_id": "mina", "schedule": []}, {"npc_id": "yui", "schedule": []}])
	_expect(world.record_social_encounter(["mina", "missing"], 1.0).is_empty(), "Unknown participants must be rejected.")
	_expect(world.record_social_encounter(["mina", "mina"], 1.0).is_empty(), "Self-encounters must be rejected.")
	_expect(world.record_social_encounter(["mina", "yui"], 3.0).is_empty(), "Encounters outside the allowed radius must be rejected.")
	_expect(world.record_social_encounter(["mina", "yui"], -1.0).is_empty(), "Negative distances must be rejected.")
	_expect(world.record_social_encounter(["mina", "yui"], INF).is_empty(), "Non-finite distances must be rejected.")
	_expect(world.event_log.size() == 0, "Rejected encounter proposals must not mutate the event log.")


func _test_encounters_across_different_locations_are_rejected() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "study", "location_id": "park", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	_expect(world.record_social_encounter(["mina", "yui"], 1.0).is_empty(), "Two NPCs whose presence locations differ must not record an encounter.")
	_expect(world.event_log.size() == 0, "A cross-location encounter must never enter the event log.")
	_expect(world.snapshot()["npcs"][0]["memories"].is_empty() and world.snapshot()["npcs"][1]["memories"].is_empty(), "Neither participant may remember a rejected encounter.")


func _test_observed_locations_drive_encounter_presence() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "study", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	if not world.has_method("report_npc_observed_location"):
		_expect(false, "SimulationWorld must expose the observed-location reporting API for the presence contract.")
		quit(1)
		return
	_expect(not world.report_npc_observed_location("missing_npc", "school"), "Unknown NPCs must not receive observed locations.")
	_expect(world.report_npc_observed_location("mina", "school"), "The world must accept observed locations for known NPCs.")
	_expect(world.report_npc_observed_location("yui", "school"), "The world must accept observed locations for known NPCs.")
	var event: Dictionary = world.record_social_encounter(["yui", "mina"], 1.1)
	_expect(not event.is_empty(), "NPCs observed at one shared location may record an encounter.")
	if not event.is_empty():
		_expect(event.get("payload", {}).get("location_ids", []) == ["school", "school"], "The encounter must record the shared presence location.")
		_expect(event.get("payload", {}).get("presence_statuses", []) == ["observed_at_location", "observed_at_location"], "The encounter payload must expose the presence basis of the validation.")
	world.report_npc_observed_location("yui", "park")
	_expect(world.record_social_encounter(["yui", "mina"], 1.1).is_empty(), "NPCs observed at different locations must not record an encounter.")
	_expect(world.event_log.size() == 1, "A rejected second encounter must not mutate the event log.")


func _test_npc_in_transit_is_not_present_at_a_location() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "study", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	if not world.has_method("report_npc_observed_location"):
		_expect(false, "SimulationWorld must expose the observed-location reporting API for the presence contract.")
		quit(1)
		return
	_expect(world.report_npc_observed_location("mina", "school"), "The world must accept observed locations.")
	_expect(world.report_npc_observed_location("yui", ""), "Reporting an empty observed location must mark the NPC as in transit.")
	_expect(world.record_social_encounter(["mina", "yui"], 1.0).is_empty(), "An NPC that is moving between locations is not present at any location.")
	_expect(world.event_log.size() == 0, "An in-transit encounter must not enter the event log.")
	world.report_npc_observed_location("yui", "school")
	_expect(not world.record_social_encounter(["mina", "yui"], 1.0).is_empty(), "Once both NPCs are present at the same location the encounter is valid.")


func _test_snapshot_exposes_presence_contract() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	if not world.has_method("report_npc_observed_location"):
		_expect(false, "SimulationWorld must expose the observed-location reporting API for the presence contract.")
		quit(1)
		return
	var snapshot: Dictionary = world.snapshot()["npcs"][0]
	_expect(snapshot.get("presence", {}) == {"status": "unverified", "location_id": ""}, "Without scene observations the NPC must have no verified physical location.")
	world.report_npc_observed_location("npc_a", "school")
	snapshot = world.snapshot()["npcs"][0]
	_expect(snapshot.get("presence", {}) == {"status": "observed_at_location", "location_id": "school"}, "An observed NPC must expose its observed presence.")
	world.report_npc_observed_location("npc_a", "")
	snapshot = world.snapshot()["npcs"][0]
	_expect(snapshot.get("presence", {}) == {"status": "in_transit", "location_id": ""}, "A moving NPC must be distinguishable from an NPC present at its scheduled destination.")
	_expect(snapshot.get("location_id", "") == "school", "The scheduled destination must stay visible next to the presence state.")


func _test_records_accepted_and_declined_social_interactions() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "walk", "location_id": "park", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "walk", "location_id": "park", "start_minute": 400, "end_minute": 600}], "social_profile": {"response_policy": "decline"}}
	], 1, 420)
	world.report_npc_observed_location("mina", "park")
	world.report_npc_observed_location("yui", "park")
	var declined_outcome: Dictionary = world.attempt_social_interaction("mina", "yui", "greeting", 1.0)
	var declined_event: Dictionary = declined_outcome.get("committed_event", {})
	_expect(declined_event.get("event_type") == "npc.social.interaction.declined", "A valid refusal must be committed as a social event.")
	_expect(bool(declined_outcome.get("cooldown_required", false)), "A committed refusal requires cooldown.")
	_expect(world.snapshot()["npcs"][0]["memories"].size() == 1 and world.snapshot()["npcs"][1]["memories"].size() == 1, "Both participants should remember a direct interaction outcome.")
	world.social_profiles["yui"] = {"response_policy": "accept"}
	var accepted_outcome: Dictionary = world.attempt_social_interaction("mina", "yui", "brief_question", 0.8)
	_expect(accepted_outcome.get("committed_event", {}).get("event_type") == "npc.social.interaction.accepted", "A permitted interaction may be accepted.")
	_expect(bool(accepted_outcome.get("cooldown_required", false)), "A committed acceptance requires cooldown.")
	_expect(world.event_log.size() == 2, "Accepted and declined outcomes should both be preserved in the event log.")


func _test_blocked_interaction_is_never_a_committed_event() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "exam", "location_id": "school", "start_minute": 400, "end_minute": 600, "social_availability": "busy"}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "wait", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	world.report_npc_observed_location("mina", "school")
	world.report_npc_observed_location("yui", "school")
	var outcome: Dictionary = world.attempt_social_interaction("yui", "mina", "greeting", 1.0)
	_expect(str(outcome.get("decision_status", "")) == "blocked", "Busy NPCs must produce a blocked decision status.")
	_expect(str(outcome.get("decision", {}).get("reason", "")) == "participant_busy", "The blocked decision must keep its reason.")
	_expect(outcome.get("committed_event", {}).is_empty(), "A blocked attempt must never be reported as a committed event.")
	_expect(not bool(outcome.get("cooldown_required", true)), "A blocked attempt must not require cooldown.")
	_expect(world.event_log.size() == 0, "Blocked interaction attempts must not mutate authoritative event history.")
	_expect(world.snapshot()["npcs"][0]["memories"].is_empty() and world.snapshot()["npcs"][1]["memories"].is_empty(), "Blocked attempts must not create memories.")


func _test_rejects_non_finite_confidence_for_world_memories() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 540}
		]}
	], 1, 479)
	var events: Array = world.advance_minutes(1)
	var event_id: String = events[0]["event_id"]
	_expect(not world.observe_event_for_npc("npc_a", event_id, "witnessed", NAN), "NaN confidence must be rejected.")
	_expect(not world.observe_event_for_npc("npc_a", event_id, "witnessed", INF), "Infinite confidence must be rejected.")
	_expect(not world.observe_event_for_npc("npc_a", event_id, "witnessed", -INF), "Negative infinite confidence must be rejected.")
	_expect(world.snapshot()["npcs"][0]["memories"].is_empty(), "Non-finite confidence must not enter authoritative memory.")
	_expect(world.observe_event_for_npc("npc_a", event_id, "witnessed", 0.9), "A finite confidence stays acceptable after rejections.")


func _test_batch_advance_equals_single_minute_steps() -> void:
	# H-003 determinism contract: advancing N minutes in one batch must produce
	# exactly the same authoritative state as N single-minute advances, across
	# schedule boundaries and midnight rollover. The event log, memories, and
	# clock must all agree, event id for event id.
	var schedule := [
		{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 560},
		{"activity_id": "lunch", "location_id": "cafeteria", "start_minute": 0, "end_minute": 60},
	]
	var batched = SimulationWorld.new([{"npc_id": "npc_a", "schedule": schedule}], 1, 540)
	var stepped = SimulationWorld.new([{"npc_id": "npc_a", "schedule": schedule}], 1, 540)
	batched.advance_minutes(120)
	for _minute in range(120):
		stepped.advance_minutes(1)
	_expect(batched.snapshot() == stepped.snapshot(), "A 120-minute batch must equal 120 single-minute steps (schedule boundary crossing).")

	var night_schedule := [
		{"activity_id": "evening_walk", "location_id": "park", "start_minute": 1400, "end_minute": 1439},
		{"activity_id": "sleep", "location_id": "home", "start_minute": 0, "end_minute": 120},
	]
	var batched_night = SimulationWorld.new([{"npc_id": "npc_a", "schedule": night_schedule}], 1, 1430)
	var stepped_night = SimulationWorld.new([{"npc_id": "npc_a", "schedule": night_schedule}], 1, 1430)
	batched_night.advance_minutes(90)
	for _minute in range(90):
		stepped_night.advance_minutes(1)
	_expect(batched_night.snapshot() == stepped_night.snapshot(), "A batch crossing midnight must equal single-minute steps.")
	_expect(batched_night.snapshot()["clock"]["day"] == 2, "Crossing midnight must advance the day exactly once.")

	var rejected = SimulationWorld.new([{"npc_id": "npc_a", "schedule": [{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 560}]}], 1, 540)
	var before_rejected: Dictionary = rejected.snapshot()
	_expect(rejected.advance_minutes(0).is_empty() and rejected.snapshot() == before_rejected, "A zero delta must not mutate world state.")
	_expect(rejected.advance_minutes(-30).is_empty() and rejected.snapshot() == before_rejected, "A negative delta must not mutate world state.")


func _test_per_npc_snapshot_contract_scales() -> void:
	# H-004 scalability contract: per-NPC snapshots and structural world
	# metrics must hold at 2/10/50/100 NPCs. Structural assertions only; no
	# timing claims are made without measurement.
	for npc_count in [2, 10, 50, 100]:
		if not SimulationWorld.new([]).has_method("snapshot_npc"):
			_expect(false, "SimulationWorld must expose per-NPC snapshots (snapshot_npc).")
			break
		if not SimulationWorld.new([]).has_method("snapshot_metrics"):
			_expect(false, "SimulationWorld must expose structural snapshot metrics (snapshot_metrics).")
			break

		var definitions: Array = []
		for index in range(npc_count):
			definitions.append({
				"npc_id": "npc_%02d" % index,
				"schedule": [
					{"activity_id": "class", "location_id": "room_1", "start_minute": 400, "end_minute": 425},
					{"activity_id": "walk", "location_id": "park", "start_minute": 425, "end_minute": 600},
				],
			})
		var world = SimulationWorld.new(definitions, 1, 420)
		var events: Array = world.advance_minutes(10)
		var full_snapshot: Dictionary = world.snapshot()

		_expect(full_snapshot["npcs"].size() == npc_count, "The full snapshot must list every NPC at scale %d." % npc_count)
		_expect(events.size() > 0, "Scaled worlds must still commit activity events (N=%d)." % npc_count)

		var per_npc: Dictionary = world.snapshot_npc("npc_00")
		_expect(not per_npc.is_empty(), "snapshot_npc must return a snapshot for npc_00 at scale %d." % npc_count)
		_expect(per_npc == full_snapshot["npcs"][0], "The per-NPC snapshot must match the full snapshot entry exactly (N=%d)." % npc_count)
		_expect(world.snapshot_npc("missing_npc").is_empty(), "snapshot_npc must return an empty snapshot for unknown NPC ids (N=%d)." % npc_count)

		var metrics: Dictionary = world.snapshot_metrics()
		_expect(int(metrics.get("npc_count", -1)) == npc_count, "Metrics must report the NPC count (N=%d)." % npc_count)
		_expect(int(metrics.get("event_count", -1)) == world.event_log.size(), "Metrics must report the committed event count (N=%d)." % npc_count)
		var memory_total: int = 0
		var memory_max: int = 0
		for npc_snapshot in full_snapshot["npcs"]:
			var count: int = npc_snapshot["memories"].size()
			memory_total += count
			memory_max = maxi(memory_max, count)
		_expect(int(metrics.get("memory_count", -1)) == memory_total, "Metrics must report total memories across NPCs (N=%d)." % npc_count)
		_expect(int(metrics.get("max_memories_per_npc", -1)) == memory_max, "Metrics must report the largest per-NPC memory count (N=%d)." % npc_count)

func _test_records_explicit_completed_conversations() -> void:
	# H-005 contract: the shared_conversation topic may only be grounded in an
	# explicitly recorded completed conversation, committed by the world.
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "studying", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "studying", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
	], 1, 420)
	world.report_npc_observed_location("mina", "school")
	world.report_npc_observed_location("yui", "school")
	var event: Dictionary = world.record_completed_conversation(["mina", "yui"], "library_study")
	_expect(str(event.get("event_type", "")) == "npc.social.conversation.completed", "A completed conversation must be committed as its own event type.")
	_expect(world.event_log.size() == 1, "The completed conversation must enter the authoritative event log exactly once.")
	_expect(world.snapshot()["npcs"][0]["memories"].size() == 1 and world.snapshot()["npcs"][1]["memories"].size() == 1, "Both participants must remember the completed conversation.")

	var log_size: int = world.event_log.size()
	_expect(world.record_completed_conversation(["mina", "mina"], "self_talk").is_empty(), "A single-participant conversation must be rejected.")
	_expect(world.record_completed_conversation(["mina", "ghost"], "unknown").is_empty(), "Unknown participants must be rejected.")
	_expect(world.record_completed_conversation(["mina"], "alone").is_empty(), "Malformed participant lists must be rejected.")
	_expect(world.event_log.size() == log_size, "Rejected completed conversations must not mutate the event log.")


func _test_internal_state_is_advanced_by_authoritative_world_ticks() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": []}
	], 1, 600)
	var before: Dictionary = world.snapshot_npc("npc_a").get("internal_state", {})
	_expect(not before.is_empty(), "Every world NPC snapshot must expose its owned internal needs state.")
	world.advance_minutes(10)
	var after: Dictionary = world.snapshot_npc("npc_a").get("internal_state", {})
	_expect(float(after.get("needs", {}).get("hunger", -1.0)) > float(before.get("needs", {}).get("hunger", 1.0)), "World ticks must advance awake hunger without a separate caller.")
	_expect(float(after.get("needs", {}).get("energy", 1.0)) < float(before.get("needs", {}).get("energy", 0.0)), "World ticks must drain awake energy.")
	_expect(float(after.get("needs", {}).get("social_need", -1.0)) > float(before.get("needs", {}).get("social_need", 1.0)), "World ticks must advance awake social need.")
	_expect(world.snapshot_npc("missing_npc").is_empty(), "Unknown NPCs must not receive internal state snapshots.")


func _test_internal_state_sleep_uses_schedule_metadata() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "sleep", "location_id": "home", "start_minute": 600, "end_minute": 720, "sleeping": true}
		]}
	], 1, 600)
	var before: Dictionary = world.snapshot_npc("npc_a").get("internal_state", {})
	world.advance_minutes(10)
	var after: Dictionary = world.snapshot_npc("npc_a").get("internal_state", {})
	_expect(world.snapshot_npc("npc_a").get("is_sleeping") == true, "Schedule metadata must identify sleeping NPCs.")
	_expect(float(after.get("needs", {}).get("energy", 0.0)) > float(before.get("needs", {}).get("energy", 1.0)), "Sleeping NPCs must recover energy through world ticks.")
	_expect(float(after.get("needs", {}).get("hunger", 0.0)) > float(before.get("needs", {}).get("hunger", 0.0)), "Hunger must still rise while sleeping.")
	_expect(is_equal_approx(float(after.get("needs", {}).get("hunger", 0.0)) - float(before.get("needs", {}).get("hunger", 0.0)), 0.004), "Sleeping hunger drift must use the documented per-minute rate.")
	_expect(is_equal_approx(float(after.get("needs", {}).get("social_need", 0.0)), float(before.get("needs", {}).get("social_need", 0.0))), "Social need must not accumulate during sleep.")


func _test_internal_state_batch_matches_stepped_world_progression() -> void:
	var schedule := [
		{"activity_id": "awake", "location_id": "school", "start_minute": 400, "end_minute": 610},
		{"activity_id": "sleep", "location_id": "home", "start_minute": 610, "end_minute": 700, "sleeping": true},
		{"activity_id": "awake", "location_id": "school", "start_minute": 700, "end_minute": 900},
	]
	var batched = SimulationWorld.new([{"npc_id": "npc_a", "schedule": schedule}], 1, 590)
	var stepped = SimulationWorld.new([{"npc_id": "npc_a", "schedule": schedule}], 1, 590)
	batched.advance_minutes(330)
	for _minute in range(330):
		stepped.advance_minutes(1)
	_expect(batched.snapshot() == stepped.snapshot(), "Internal needs, sleep transitions, threshold observations, and clock must match across batched and stepped world ticks.")


func _test_internal_state_stimuli_and_threshold_events_stay_separate() -> void:
	var world = SimulationWorld.new([{"npc_id": "npc_a", "schedule": []}], 1, 600)
	var initial_event_count: int = world.event_log.size()
	_expect(world.set_npc_need("npc_a", "stress", 0.95), "World should expose validated need writes for gameplay stimuli.")
	_expect(not world.set_npc_need("npc_a", "stress", INF), "World must reject non-finite need stimuli.")
	_expect(not world.set_npc_need("missing_npc", "stress", 0.5), "World must reject stimuli for unknown NPCs.")
	world.advance_minutes(400)
	var threshold_events: Array = world.pop_npc_internal_state_events("npc_a")
	var stress_relaxed := false
	for event in threshold_events:
		if event.get("need") == "stress" and event.get("threshold") == 0.8 and event.get("direction") == "down":
			stress_relaxed = true
	_expect(stress_relaxed, "World-owned internal state must expose its threshold-crossing observations.")
	_expect(world.pop_npc_internal_state_events("npc_a").is_empty(), "Popping threshold observations must consume them exactly once.")
	_expect(world.pop_npc_internal_state_events("missing_npc").is_empty(), "Unknown NPCs must not expose threshold observations.")
	_expect(world.event_log.size() == initial_event_count, "Internal-state threshold observations must never become authoritative world events.")

func _test_world_owns_goal_ranking_from_live_needs() -> void:
	var world = SimulationWorld.new([{"npc_id": "mina", "schedule": []}])
	_expect(world.has_method("add_npc_goal"), "SimulationWorld must own a per-NPC goal registration API.")
	_expect(world.has_method("get_npc_ranked_goals"), "SimulationWorld must rank goals using its own current need snapshot.")
	if not world.has_method("add_npc_goal") or not world.has_method("get_npc_ranked_goals"):
		return
	_expect(world.add_npc_goal("mina", {
		"goal_id": "eat", "kind": "short_term", "action": "eat_lunch",
		"need": "hunger", "priority": 0.2
	}), "A valid goal must register with the NPC-owned goal agent.")
	_expect(world.add_npc_goal("mina", {
		"goal_id": "rest", "kind": "short_term", "action": "take_a_break",
		"need": "energy", "priority": 0.2
	}), "A second valid goal must register.")
	_expect(world.set_npc_need("mina", "hunger", 0.95), "The world must accept a valid hunger stimulus.")
	_expect(world.set_npc_need("mina", "energy", 0.9), "The world must accept a valid energy stimulus.")
	var ranked: Array = world.get_npc_ranked_goals("mina", {"location_id": "school"})
	_expect(ranked.size() == 2, "Both active goals must be ranked.")
	_expect(ranked[0].get("goal_id") == "eat", "Live hunger must raise the matching goal above the low-urgency rest goal.")
	_expect(world.get_npc_ranked_goals("missing").is_empty(), "Unknown NPCs must not expose ranked goals.")
	_expect(not world.add_npc_goal("missing", {
		"goal_id": "bad", "kind": "short_term", "action": "noop", "priority": 0.5
	}), "Unknown NPCs must reject goal registration.")


func _test_world_decision_is_advisory_and_interruptible() -> void:
	var world = SimulationWorld.new([{"npc_id": "mina", "schedule": []}])
	_expect(world.has_method("register_npc_behavior_option"), "SimulationWorld must expose NPC behavior-option registration.")
	_expect(world.has_method("propose_npc_decision"), "SimulationWorld must connect live goal ranking to the decision agent.")
	_expect(world.has_method("submit_npc_interrupt"), "SimulationWorld must expose deterministic decision interrupts.")
	if not world.has_method("register_npc_behavior_option") or not world.has_method("propose_npc_decision") or not world.has_method("submit_npc_interrupt"):
		return
	world.add_npc_goal("mina", {
		"goal_id": "eat", "kind": "short_term", "action": "eat_lunch",
		"need": "hunger", "priority": 0.4
	})
	_expect(world.register_npc_behavior_option("mina", {
		"option_id": "eat_option", "action": "eat_lunch", "serves_needs": ["hunger"]
	}), "A valid behavior option must register.")
	world.set_npc_need("mina", "hunger", 0.9)
	var first: Dictionary = world.propose_npc_decision("mina")
	_expect(first.get("kind") == "suggestion", "World decisions must remain explicitly advisory.")
	_expect(first.get("source") == "goal" and first.get("source_id") == "eat", "The decision agent must consume the live ranked goal.")
	_expect(first.get("action") == "eat_lunch", "The decision must preserve the selected goal action.")
	_expect(first.get("fit_bonus_applied") == true, "A matching registered behavior option must contribute its fit bonus.")
	_expect(world.event_log.size() == 0, "A decision proposal must never create an authoritative world event.")
	_expect(world.submit_npc_interrupt("mina", {
		"interrupt_id": "teacher_call", "reason": "teacher_calls",
		"action": "answer_teacher", "priority": 1.0
	}), "A valid interrupt must be accepted.")
	var interrupted: Dictionary = world.propose_npc_decision("mina")
	_expect(interrupted.get("source") == "interrupt", "A winning interrupt must supersede the current goal suggestion.")
	_expect(interrupted.get("action") == "answer_teacher", "The interrupt action must be returned as a suggestion.")
	_expect(interrupted.get("superseded_previous") == true, "The result must disclose that the previous suggestion was superseded.")
	_expect(world.event_log.size() == 0, "Interrupt evaluation must not execute or commit the suggested action.")
