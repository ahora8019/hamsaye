extends SceneTree

const DialogueContextAgent = preload("res://scripts/simulation/npc_dialogue_context_agent.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_uses_recent_relevant_memory_with_provenance()
	_test_marks_shared_knowledge_only_when_target_remembers_event()
	_test_uses_activity_fallback_without_inventing_evidence()
	_test_ignores_low_confidence_inference_and_unknown_events()
	_test_rejects_invalid_conversation_context()
	_test_distinguishes_recent_interactions_from_completed_conversations()
	_test_uses_unexpired_heard_evidence_as_a_question_only()
	_test_ignores_expired_or_foreign_heard_evidence()
	if failures > 0:
		push_error("NPC dialogue context agent tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC dialogue context agent tests passed.")
	quit(0)


func _state(activity: String = "studying", location: String = "school", memories: Array = []) -> Dictionary:
	return {
		"activity_id": activity,
		"location_id": location,
		"social_availability": "available",
		"memories": memories,
	}


func _memory(event_id: String, event_type: String, day: int, minute: int, source: String, confidence: float, details: Dictionary = {}) -> Dictionary:
	return {
		"event_id": event_id,
		"event_type": event_type,
		"event_day": day,
		"event_minute": minute,
		"source": source,
		"confidence": confidence,
		"details": details,
	}


func _heard_evidence(observer_id: String = "mina") -> Dictionary:
	return {
		"evidence_type": "auditory_observation",
		"observer_id": observer_id,
		"sound_id": "sound_001",
		"source_id": "npc_c",
		"sound_type": "footstep",
		"distance_m": 3.5,
		"received_loudness": 0.42,
		"occluded": false,
		"observed_at_seconds": 18.0,
		"expires_at_seconds": 30.0,
	}


func _test_uses_recent_relevant_memory_with_provenance() -> void:
	var agent = DialogueContextAgent.new()
	var memories := [
		_memory("old", "npc.activity.changed", 1, 400, "witnessed", 1.0, {"activity_id": "walking", "location_id": "park"}),
		_memory("recent", "npc.activity.changed", 1, 510, "witnessed", 0.9, {"activity_id": "studying", "location_id": "school"})
	]
	var context: Dictionary = agent.build_context("mina", _state("studying", "school", memories), "yui", _state(), "greeting", 515)
	_expect(context.get("topic_id") == "school_day", "The most recent relevant witnessed activity should guide the topic.")
	_expect(context.get("evidence_event_id") == "recent", "The context should retain the exact supporting event.")
	_expect(context.get("opening_mode") == "mention", "Witnessed evidence should use a direct, non-speculative opening.")


func _test_marks_shared_knowledge_only_when_target_remembers_event() -> void:
	var agent = DialogueContextAgent.new()
	var event_memory := _memory("shared_1", "npc.social.encounter", 1, 510, "witnessed", 1.0, {"location_ids": ["school", "school"]})
	var context: Dictionary = agent.build_context("mina", _state("walking", "school", [event_memory]), "yui", _state("walking", "school", [event_memory]), "brief_question", 515)
	_expect(context.get("shared_knowledge") == true, "An event is shared knowledge only when both NPCs have their own memory of it.")
	var private_context: Dictionary = agent.build_context("mina", _state("walking", "school", [event_memory]), "yui", _state(), "brief_question", 515)
	_expect(private_context.get("shared_knowledge") == false, "The initiator must not assume the target remembers a private event.")


func _test_uses_activity_fallback_without_inventing_evidence() -> void:
	var agent = DialogueContextAgent.new()
	var context: Dictionary = agent.build_context("mina", _state("having_lunch", "cafe"), "yui", _state("reading", "cafe"), "greeting", 600)
	_expect(context.get("topic_id") == "cafe_life", "Current activity should provide a neutral fallback topic.")
	_expect(str(context.get("evidence_event_id", "")).is_empty(), "A fallback topic must not fabricate a remembered event.")
	_expect(context.get("opening_mode") == "neutral", "Fallback topics should use neutral phrasing.")


func _test_ignores_low_confidence_inference_and_unknown_events() -> void:
	var agent = DialogueContextAgent.new()
	var memories := [
		_memory("guess", "npc.activity.changed", 1, 514, "inferred", 0.2, {"activity_id": "studying", "location_id": "school"}),
		_memory("unknown", "secret.private_event", 1, 514, "witnessed", 1.0, {"location_id": "school"})
	]
	var context: Dictionary = agent.build_context("mina", _state("studying", "school", memories), "yui", _state(), "greeting", 515)
	_expect(str(context.get("evidence_event_id", "")).is_empty(), "Low-confidence inference and unsupported event types must not become dialogue evidence.")
	_expect(context.get("topic_id") == "school_day", "The agent should fall back to a safe current-activity topic.")


func _test_rejects_invalid_conversation_context() -> void:
	var agent = DialogueContextAgent.new()
	_expect(agent.build_context("mina", _state(), "mina", _state(), "greeting", 515).is_empty(), "Self-conversation must be rejected.")
	_expect(agent.build_context("mina", _state(), "yui", _state("walking", "park"), "greeting", 515).is_empty(), "Different scheduled locations must be rejected.")
	_expect(agent.build_context("mina", _state(), "yui", _state(), "unsupported_intent", 515).is_empty(), "Unavailable conversation intent must be rejected.")
	var busy := _state()
	busy["social_availability"] = "busy"
	_expect(agent.build_context("mina", busy, "yui", _state(), "greeting", 515).is_empty(), "Busy participants must not receive a dialogue context.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _test_distinguishes_recent_interactions_from_completed_conversations() -> void:
	var agent = DialogueContextAgent.new()
	var accepted := _memory("acc_1", "npc.social.interaction.accepted", 1, 510, "witnessed", 1.0, {"location_id": "school"})
	var context: Dictionary = agent.build_context("mina", _state("studying", "school", [accepted]), "yui", _state("studying", "school"), "greeting", 515)
	_expect(context.get("topic_id") == "recent_interaction", "An accepted interaction is evidence of a recent interaction, not of a completed conversation.")
	_expect(context.get("evidence_event_id") == "acc_1", "The accepted interaction should stay the supporting evidence.")

	var completed := _memory("done_1", "npc.social.conversation.completed", 1, 510, "witnessed", 1.0, {"location_id": "school"})
	var shared_context: Dictionary = agent.build_context("mina", _state("studying", "school", [completed]), "yui", _state("studying", "school", [completed]), "brief_question", 515)
	_expect(shared_context.get("topic_id") == "shared_conversation", "Only an explicitly recorded completed conversation may use the shared_conversation topic.")
	_expect(shared_context.get("shared_knowledge") == true, "A recorded completed conversation remembered by both NPCs is shared knowledge.")

	var private_context: Dictionary = agent.build_context("mina", _state("studying", "school", [completed]), "yui", _state("studying", "school"), "brief_question", 515)
	_expect(private_context.get("topic_id") == "shared_conversation", "The topic stays grounded in the initiator's own memory.")
	_expect(private_context.get("shared_knowledge") == false, "The initiator must not assume the target remembers the completed conversation.")


func _test_uses_unexpired_heard_evidence_as_a_question_only() -> void:
	var agent = DialogueContextAgent.new()
	var context: Dictionary = agent.build_context(
		"mina", _state(), "yui", _state(), "greeting", 515, [_heard_evidence()], 20.0
	)
	_expect(context.get("topic_id") == "recent_sound", "A recent sound may provide a cautious conversation topic.")
	_expect(context.get("evidence_type") == "auditory_observation", "The context must preserve that this is sensory evidence, not a world event.")
	_expect(context.get("evidence_event_id", "") == "", "A sound observation must not invent an authoritative event id.")
	_expect(context.get("shared_knowledge") == false, "The target must not be assumed to have heard the same sound.")
	_expect(context.get("opening_mode") == "ask", "A sound observation must prompt a question rather than an assertion.")
	_expect(context.get("heard_sound_type") == "footstep", "The sound category should remain available to dialogue.")
	_expect(context.get("heard_sound_loudness") == 0.42, "Received loudness should be retained as signal strength, not confidence.")


func _test_ignores_expired_or_foreign_heard_evidence() -> void:
	var agent = DialogueContextAgent.new()
	var expired := _heard_evidence()
	expired["expires_at_seconds"] = 20.0
	var foreign := _heard_evidence("yui")
	var self_sound := _heard_evidence()
	self_sound["source_id"] = "mina"
	var malformed := _heard_evidence()
	malformed["received_loudness"] = NAN
	for evidence in [expired, foreign, self_sound, malformed]:
		var context: Dictionary = agent.build_context(
			"mina", _state(), "yui", _state(), "greeting", 515, [evidence], 20.0
		)
		_expect(context.get("topic_id") == "school_day", "Expired, foreign, self-originated, or malformed sound evidence must be ignored.")
		_expect(context.get("evidence_type", "") == "", "Rejected auditory evidence must not leak into dialogue context.")
