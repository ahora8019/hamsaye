extends SceneTree

const ResponseAgent = preload("res://scripts/simulation/npc_response_proposal_agent.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_requires_a_live_player_turn_and_matching_context()
	_test_uses_authored_preferences_in_stable_order()
	_test_uses_contextual_question_without_inventing_facts()
	_test_defaults_to_answer_and_is_advisory()
	_test_rejects_unsupported_preferences_and_returns_defensive_data()
	if failures > 0:
		push_error("NPC response proposal agent tests failed: %d" % failures)
		quit(1)
		return
	print("NPC response proposal agent tests passed.")
	quit(0)


func _session() -> Dictionary:
	return {
		"session_id": "player_conversation_000001",
		"target_id": "yui",
		"location_id": "cafe",
		"status": "active",
		"next_speaker_id": "yui",
		"turns": [{"speaker_id": "player", "response_type": "utterance", "text": "سلام"}],
	}


func _context() -> Dictionary:
	return {"target_id": "yui", "location_id": "cafe", "topic_id": "cafe_life", "opening_mode": "neutral"}


func _test_requires_a_live_player_turn_and_matching_context() -> void:
	var agent = ResponseAgent.new()
	_expect(agent.propose({}, _context()).is_empty(), "An empty session must be rejected.")
	var wrong_turn := _session()
	wrong_turn["next_speaker_id"] = "player"
	_expect(agent.propose(wrong_turn, _context()).is_empty(), "A proposal must only be made on the NPC turn.")
	var wrong_target := _context()
	wrong_target["target_id"] = "mina"
	_expect(agent.propose(_session(), wrong_target).is_empty(), "A proposal must match the session target.")
	var wrong_location := _context()
	wrong_location["location_id"] = "school"
	_expect(agent.propose(_session(), wrong_location).is_empty(), "A proposal must match the session location.")


func _test_uses_authored_preferences_in_stable_order() -> void:
	var agent = ResponseAgent.new()
	var proposal: Dictionary = agent.propose(_session(), _context(), {"response_preferences": ["ask_back", "answer"]})
	_expect(proposal.get("response_type") == "ask_back", "The first supported authored response preference must win.")
	_expect(proposal.get("source") == "deterministic_dialogue_policy", "The proposal source must be explicit.")


func _test_uses_contextual_question_without_inventing_facts() -> void:
	var agent = ResponseAgent.new()
	var context := _context()
	context["opening_mode"] = "ask"
	var proposal: Dictionary = agent.propose(_session(), context)
	_expect(proposal.get("response_type") == "ask_back", "An ask-mode context should propose a clarification question.")
	_expect(proposal.get("reason") == "dialogue_context_requests_clarification", "The reason must describe context, not invent an event.")
	context["topic_id"] = "recent_sound"
	proposal = agent.propose(_session(), context)
	_expect(proposal.get("reason") == "auditory_observation_supports_a_question_only", "Auditory evidence may support a question only.")


func _test_defaults_to_answer_and_is_advisory() -> void:
	var agent = ResponseAgent.new()
	var proposal: Dictionary = agent.propose(_session(), _context())
	_expect(proposal.get("response_type") == "answer", "Neutral contexts should use the conservative answer action.")
	_expect(proposal.get("authoritative") == false, "A proposal must never be authoritative.")
	_expect(proposal.get("confidence") == 0.5, "The prototype confidence must remain explicitly conservative.")


func _test_rejects_unsupported_preferences_and_returns_defensive_data() -> void:
	var agent = ResponseAgent.new()
	var proposal: Dictionary = agent.propose(_session(), _context(), {"response_preferences": ["execute_world_change", "decline"]})
	_expect(proposal.get("response_type") == "decline", "Unsupported authored values must be ignored.")
	proposal["response_type"] = "execute_world_change"
	var second: Dictionary = agent.propose(_session(), _context(), {"response_preferences": ["decline"]})
	_expect(second.get("response_type") == "decline", "Mutating one proposal must not affect later proposals.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
