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
	_test_rejects_cross_location_encounters()
	_test_records_accepted_and_declined_social_interactions()
	_test_busy_npc_cannot_be_interrupted()
	_test_blocked_interaction_returns_decision_not_event()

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
	var event: Dictionary = world.record_social_encounter(["yui", "mina"], 1.25)
	_expect(not event.is_empty(), "A valid nearby pair should create a social encounter event.")
	_expect(event.get("event_type") == "npc.social.encounter", "Social encounter should use its dedicated event type.")
	_expect(event.get("payload", {}).get("participant_ids", []) == ["mina", "yui"], "Encounter participants should be stored in stable order.")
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


func _test_rejects_cross_location_encounters() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "class", "location_id": "school", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "study", "location_id": "park", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	var event: Dictionary = world.record_social_encounter(["mina", "yui"], 1.0)
	_expect(event.is_empty(), "Encounters must not be recorded across different scheduled locations.")
	_expect(world.event_log.size() == 0, "Cross-location encounter proposals must not mutate the event log.")


func _test_records_accepted_and_declined_social_interactions() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "walk", "location_id": "park", "start_minute": 400, "end_minute": 600}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "walk", "location_id": "park", "start_minute": 400, "end_minute": 600}], "social_profile": {"response_policy": "decline"}}
	], 1, 420)
	var declined: Dictionary = world.attempt_social_interaction("mina", "yui", "greeting", 1.0)
	_expect(str(declined.get("kind", "")) == "event", "A valid refusal should be returned as a committed event result.")
	_expect(str(declined.get("status", "")) == "declined", "Committed refusals must carry their outcome status.")
	_expect(declined.get("event", {}).get("event_type") == "npc.social.interaction.declined", "A valid refusal should be recorded as a social event.")
	_expect(world.snapshot()["npcs"][0]["memories"].size() == 1 and world.snapshot()["npcs"][1]["memories"].size() == 1, "Both participants should remember a direct interaction outcome.")
	world.social_profiles["yui"] = {"response_policy": "accept"}
	var accepted: Dictionary = world.attempt_social_interaction("mina", "yui", "brief_question", 0.8)
	_expect(str(accepted.get("kind", "")) == "event" and str(accepted.get("status", "")) == "accepted", "A permitted interaction may be accepted as a committed event.")
	_expect(str(accepted.get("event", {}).get("event_id", "")) != "", "Committed events must carry their event id.")
	_expect(world.event_log.size() == 2, "Accepted and declined outcomes should both be preserved in the event log.")


func _test_busy_npc_cannot_be_interrupted() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "exam", "location_id": "school", "start_minute": 400, "end_minute": 600, "social_availability": "busy"}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "wait", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	var result: Dictionary = world.attempt_social_interaction("yui", "mina", "greeting", 1.0)
	_expect(str(result.get("kind", "")) == "decision", "Busy NPCs must return a decision, not a committed event.")
	_expect(str(result.get("status", "")) == "blocked", "Busy NPCs must reject new interaction attempts with a blocked decision.")
	_expect(not result.has("event"), "Blocked decisions must not carry a committed event.")
	_expect(world.event_log.size() == 0, "Blocked interaction attempts must not mutate authoritative event history.")
	_expect(world.snapshot()["npcs"][0]["memories"].is_empty() and world.snapshot()["npcs"][1]["memories"].is_empty(), "Blocked decisions must not create memories.")


func _test_blocked_interaction_returns_decision_not_event() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "mina", "schedule": [{"activity_id": "exam", "location_id": "school", "start_minute": 400, "end_minute": 600, "social_availability": "busy"}]},
		{"npc_id": "yui", "schedule": [{"activity_id": "wait", "location_id": "school", "start_minute": 400, "end_minute": 600}]}
	], 1, 420)
	var boundary: Dictionary = world.attempt_social_interaction("missing", "mina", "greeting", 1.0)
	_expect(boundary.is_empty(), "Invalid participants must still return nothing at all.")
	var result: Dictionary = world.attempt_social_interaction("yui", "mina", "greeting", 1.0)
	_expect(str(result.get("kind", "")) == "decision", "Blocked attempts must be returned as decisions.")
	_expect(str(result.get("status", "")) == "blocked", "The decision must carry its blocked status.")
	_expect(not result.has("event"), "Blocked decisions must never carry a committed event.")
	_expect(world.event_log.size() == 0, "Blocked decisions must not mutate the event log.")
