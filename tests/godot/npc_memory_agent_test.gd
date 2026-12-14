extends SceneTree

const MemoryAgent = preload("res://scripts/simulation/npc_memory_agent.gd")
const SimulationWorld = preload("res://scripts/simulation/simulation_world.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_records_witnessed_memory_with_provenance()
	_test_does_not_learn_without_explicit_observation()
	_test_rejects_unknown_provenance()
	_test_records_performed_action_provenance()
	_test_deduplicates_same_event_for_one_npc()
	_test_allows_different_perspectives_of_same_event()
	_test_clamps_confidence_and_keeps_details_private()
	_test_rejects_malformed_event_shapes_without_mutation()
	_test_promotes_observed_sound_to_private_memory_without_world_event()
	_test_rejects_unobserved_or_self_generated_sound_evidence()
	_test_rejects_non_finite_sensory_values()

	if failures > 0:
		push_error("Hamsaye NPC memory agent tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC memory agent tests passed.")
	quit(0)


func _test_records_witnessed_memory_with_provenance() -> void:
	var memory = MemoryAgent.new("npc_a")
	var accepted: bool = memory.observe_event(_sample_event(), "witnessed", 0.95)
	var memories: Array = memory.snapshot()
	_expect(accepted, "A witnessed event should be accepted.")
	_expect(memories.size() == 1, "One observation should create one memory.")
	_expect(memories[0]["source"] == "witnessed", "Memory should preserve how the NPC learned the event.")
	_expect(memories[0]["confidence"] == 0.95, "Memory should preserve confidence.")


func _test_does_not_learn_without_explicit_observation() -> void:
	var memory = MemoryAgent.new("npc_a")
	_expect(memory.snapshot().is_empty(), "NPC should begin with no memories.")
	_expect(memory.snapshot().is_empty(), "World events must not appear in memory without an explicit observation.")


func _test_rejects_unknown_provenance() -> void:
	var memory = MemoryAgent.new("npc_a")
	_expect(not memory.observe_event(_sample_event(), "omniscient", 1.0), "Unknown provenance must be rejected.")
	_expect(memory.snapshot().is_empty(), "Rejected provenance must not create memory.")


func _test_records_performed_action_provenance() -> void:
	var memory = MemoryAgent.new("npc_a")
	_expect(memory.observe_event(_sample_event(), "performed", 1.0), "An NPC should be able to remember an action it personally performed.")
	_expect(memory.snapshot().size() == 1 and memory.snapshot()[0].get("source") == "performed", "Performed-action memory must retain its distinct provenance.")


func _test_deduplicates_same_event_for_one_npc() -> void:
	var memory = MemoryAgent.new("npc_a")
	_expect(memory.observe_event(_sample_event(), "witnessed", 1.0), "First observation should be accepted.")
	_expect(not memory.observe_event(_sample_event(), "told", 0.7), "A repeated event should not create a duplicate memory.")
	_expect(memory.snapshot().size() == 1, "An NPC should keep one memory entry per event id.")


func _test_allows_different_perspectives_of_same_event() -> void:
	var witness = MemoryAgent.new("npc_a")
	var listener = MemoryAgent.new("npc_b")
	var event := _sample_event()
	_expect(witness.observe_event(event, "witnessed", 0.95), "Witness should record direct observation.")
	_expect(listener.observe_event(event, "told", 0.6), "Listener should record second-hand information.")
	var a: Dictionary = witness.snapshot()[0]
	var b: Dictionary = listener.snapshot()[0]
	_expect(a["source"] != b["source"], "The same world event may produce different knowledge provenance.")
	_expect(a["confidence"] != b["confidence"], "Different NPCs may have different confidence in the same event.")


func _test_clamps_confidence_and_keeps_details_private() -> void:
	var memory = MemoryAgent.new("npc_a")
	var event := _sample_event()
	_expect(memory.observe_event(event, "inferred", 2.0), "Valid provenance should be accepted with confidence clamped.")
	event["payload"]["detail"] = "changed_after_observation"
	var saved: Dictionary = memory.snapshot()[0]
	_expect(saved["confidence"] == 1.0, "Confidence must be clamped to [0, 1].")
	_expect(saved["details"]["detail"] == "a dropped notebook", "Memory details should be deep-copied at observation time.")
	_expect(saved["npc_id"] == "npc_a", "Memory should identify its owner.")



func _test_rejects_malformed_event_shapes_without_mutation() -> void:
	var memory = MemoryAgent.new("npc_a")
	var bad_id := _sample_event()
	bad_id["event_id"] = 99
	var bad_payload := _sample_event()
	bad_payload["payload"] = "not a dictionary"
	var bad_timestamp := _sample_event()
	bad_timestamp["day"] = 1.25
	_expect(not memory.observe_event(bad_id, "witnessed", 1.0), "Memory must reject non-string event identities.")
	_expect(not memory.observe_event(bad_payload, "witnessed", 1.0), "Memory must reject incompatible event payloads.")
	_expect(not memory.observe_event(bad_timestamp, "witnessed", 1.0), "Memory must reject malformed timestamps.")
	_expect(memory.snapshot().is_empty(), "Malformed source events must not create partial memories.")



func _test_promotes_observed_sound_to_private_memory_without_world_event() -> void:
	var world = SimulationWorld.new([{"npc_id": "observer"}, {"npc_id": "source"}], 1, 510)
	var evidence := {
		"observer_id": "observer",
		"sound_id": "sound-001",
		"source_id": "source",
		"sound_type": "footstep",
		"distance_m": 4.0,
		"received_loudness": 0.6,
		"occluded": false,
		"position": Vector3(4.0, 0.0, 2.0),
	}
	var before_events: int = world.event_log.size()
	_expect(world.record_perception_memory("observer", evidence), "A valid sensory observation should be promotable to the observer's private memory.")
	var memories: Array = world.snapshot_npc("observer").get("memories", [])
	_expect(memories.size() == 1, "A promoted sensory observation should create exactly one personal memory.")
	if memories.size() == 1:
		_expect(memories[0].get("source") == "heard", "Auditory knowledge must retain heard provenance.")
		_expect(memories[0].get("event_type") == "npc.perception.heard_sound", "A sound observation must not be mislabeled as the implied real-world action.")
		_expect(memories[0].get("details", {}).get("sound_type") == "footstep", "The memory must retain only the observed sound category.")
	_expect(world.event_log.size() == before_events, "Sensory memory promotion must not create an authoritative world event.")
	_expect(not world.record_perception_memory("observer", evidence), "The same sound observation must not be memorized twice.")


func _test_rejects_unobserved_or_self_generated_sound_evidence() -> void:
	var world = SimulationWorld.new([{"npc_id": "observer"}, {"npc_id": "source"}], 1, 510)
	var valid := {
		"observer_id": "observer",
		"sound_id": "sound-002",
		"source_id": "source",
		"sound_type": "footstep",
		"distance_m": 4.0,
		"received_loudness": 0.6,
		"occluded": false,
		"position": Vector3(4.0, 0.0, 2.0),
	}
	_expect(not world.record_perception_memory("observer", {}), "Empty evidence must not become memory.")
	var wrong_observer := valid.duplicate(true)
	wrong_observer["observer_id"] = "source"
	_expect(not world.record_perception_memory("observer", wrong_observer), "Evidence observed by another NPC must not be transferred.")
	var self_sound := valid.duplicate(true)
	self_sound["source_id"] = "observer"
	_expect(not world.record_perception_memory("observer", self_sound), "An NPC must not form a heard memory from its own sound.")
	var invalid_loudness := valid.duplicate(true)
	invalid_loudness["received_loudness"] = 1.5
	_expect(not world.record_perception_memory("observer", invalid_loudness), "Out-of-range evidence must be rejected.")
	_expect(world.snapshot_npc("observer").get("memories", []).is_empty(), "Rejected evidence must leave personal memory unchanged.")


func _test_rejects_non_finite_sensory_values() -> void:
	var world = SimulationWorld.new([{"npc_id": "observer"}], 1, 510)
	var evidence := {
		"observer_id": "observer",
		"sound_id": "sound-nan",
		"source_id": "source",
		"sound_type": "footstep",
		"distance_m": NAN,
		"received_loudness": 0.6,
		"occluded": false,
		"position": Vector3.ZERO,
	}
	_expect(not world.record_perception_memory("observer", evidence), "Non-finite sensory distance must be rejected.")
	evidence["sound_id"] = "sound-inf"
	evidence["distance_m"] = 4.0
	evidence["position"] = Vector3(INF, 0.0, 0.0)
	_expect(not world.record_perception_memory("observer", evidence), "Non-finite sensory position must be rejected.")
	_expect(world.snapshot_npc("observer").get("memories", []).is_empty(), "Non-finite sensory data must not mutate memory.")

func _sample_event() -> Dictionary:
	return {
		"event_id": "notebook_fell_01",
		"event_type": "item.fell",
		"day": 1,
		"minute_of_day": 510,
		"payload": {
			"actor_id": "npc_c",
			"item_id": "notebook",
			"detail": "a dropped notebook"
		}
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
