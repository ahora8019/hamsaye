extends SceneTree

const ConversationAgent = preload("res://scripts/simulation/npc_conversation_session_agent.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_requires_an_accepted_interaction_and_matching_context()
	_test_enforces_alternating_turns_and_completes_only_after_both_speak()
	_test_decline_ignore_and_disengage_never_complete()
	_test_rejects_duplicate_active_pair_and_invalid_responses()
	_test_returns_defensive_session_snapshots()
	_test_expires_stale_sessions_and_releases_the_pair()
	if failures > 0:
		push_error("NPC conversation session agent tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC conversation session agent tests passed.")
	quit(0)


func _accepted_event() -> Dictionary:
	return {
		"event_id": "interaction_001",
		"event_type": "npc.social.interaction.accepted",
		"payload": {
			"initiator_id": "mina",
			"target_id": "yui",
			"location_id": "cafe"
		}
	}


func _context() -> Dictionary:
	return {
		"initiator_id": "mina",
		"target_id": "yui",
		"location_id": "cafe",
		"topic_id": "cafe_life",
		"opening_mode": "neutral"
	}


func _test_requires_an_accepted_interaction_and_matching_context() -> void:
	var agent = ConversationAgent.new()
	var rejected := _accepted_event()
	rejected["event_type"] = "npc.social.interaction.declined"
	_expect(agent.begin(rejected, _context(), 500).is_empty(), "A declined interaction must not start a conversation.")
	var wrong_context := _context()
	wrong_context["target_id"] = "other"
	_expect(agent.begin(_accepted_event(), wrong_context, 500).is_empty(), "Context participants must match the accepted interaction.")
	_expect(agent.begin(_accepted_event(), _context(), -1).is_empty(), "Negative simulation time must be rejected.")
	_expect(agent.active_session_count() == 0, "Rejected starts must not leave session state behind.")


func _test_enforces_alternating_turns_and_completes_only_after_both_speak() -> void:
	var agent = ConversationAgent.new()
	var session: Dictionary = agent.begin(_accepted_event(), _context(), 500)
	_expect(not session.is_empty(), "A valid accepted interaction should start a conversation session.")
	var session_id := str(session.get("session_id", ""))
	_expect(agent.complete(session_id).is_empty(), "A conversation cannot complete before both participants speak.")
	_expect(not agent.submit_turn(session_id, "mina", "answer").get("accepted", false), "The initiator cannot take the first reply turn.")
	var first := agent.submit_turn(session_id, "yui", "answer")
	_expect(first.get("accepted", false), "The target should be able to take the first turn.")
	var premature: Dictionary = agent.complete(session_id)
	_expect(premature.is_empty(), "A single response must not complete a conversation.")
	var second := agent.submit_turn(session_id, "mina", "ask_back")
	_expect(second.get("accepted", false), "The initiator should receive the next turn.")
	var completed: Dictionary = agent.complete(session_id)
	_expect(completed.get("status") == "completed", "Both participants speaking should permit explicit completion.")
	_expect(completed.get("completed_turn_count") == 2, "Completed session should preserve its two accepted turns.")
	_expect(agent.active_session_count() == 0, "Completed sessions must leave the active-session registry.")


func _test_decline_ignore_and_disengage_never_complete() -> void:
	for response_type in ["decline", "ignore", "disengage"]:
		var agent = ConversationAgent.new()
		var session: Dictionary = agent.begin(_accepted_event(), _context(), 500)
		var session_id := str(session.get("session_id", ""))
		var outcome: Dictionary = agent.submit_turn(session_id, "yui", response_type)
		_expect(outcome.get("accepted", false), "A valid terminal response must be recorded: " + response_type)
		_expect(outcome.get("status") != "active", "A terminal response must close the conversation: " + response_type)
		_expect(agent.complete(session_id).is_empty(), "A terminal response must never produce a completed conversation: " + response_type)


func _test_rejects_duplicate_active_pair_and_invalid_responses() -> void:
	var agent = ConversationAgent.new()
	var session: Dictionary = agent.begin(_accepted_event(), _context(), 500)
	_expect(agent.begin(_accepted_event(), _context(), 501).is_empty(), "A pair cannot hold two simultaneous active sessions.")
	var session_id := str(session.get("session_id", ""))
	_expect(not agent.submit_turn(session_id, "yui", "invented_action").get("accepted", false), "Unknown response actions must be rejected.")
	_expect(not agent.submit_turn(session_id, "outsider", "answer").get("accepted", false), "Non-participants must not submit turns.")
	_expect(agent.submit_turn(session_id, "yui", "answer").get("accepted", false), "A valid response must still be accepted after rejected attempts.")


func _test_expires_stale_sessions_and_releases_the_pair() -> void:
	var agent = ConversationAgent.new()
	var session: Dictionary = agent.begin(_accepted_event(), _context(), 500)
	var session_id := str(session.get("session_id", ""))
	_expect(agent.expire_sessions(515) == 0, "A session at the duration boundary must remain active.")
	_expect(agent.expire_sessions(516) == 1, "A session older than the maximum duration must expire.")
	_expect(agent.get_session(session_id).get("status") == "expired", "Expired sessions must expose an explicit expired status.")
	_expect(agent.active_session_count() == 0, "Expired sessions must release their participant pair.")
	var next_event := _accepted_event()
	next_event["event_id"] = "interaction_002"
	_expect(not agent.begin(next_event, _context(), 516).is_empty(), "An expired pair must be allowed to start a new conversation from a distinct accepted interaction.")


func _test_returns_defensive_session_snapshots() -> void:
	var agent = ConversationAgent.new()
	var session: Dictionary = agent.begin(_accepted_event(), _context(), 500)
	var session_id := str(session.get("session_id", ""))
	session["turns"].append({"speaker_id": "fake"})
	var fresh: Dictionary = agent.get_session(session_id)
	_expect(fresh.get("turns", []).is_empty(), "Mutating a returned session snapshot must not alter stored turns.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
