extends SceneTree

const PlayerConversationAgent = preload("res://scripts/simulation/player_conversation_session_agent.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_requires_player_context_and_one_active_target()
	_test_preserves_player_text_exactly_and_enforces_turns()
	_test_rejects_invalid_or_oversized_player_text()
	_test_npc_terminal_responses_close_without_completion()
	_test_player_can_disengage_without_creating_world_facts()
	_test_expiry_and_defensive_snapshots()

	if failures > 0:
		push_error("Player conversation session agent tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye player conversation session agent tests passed.")
	quit(0)


func _context(target_id: String = "yui") -> Dictionary:
	return {
		"initiator_id": "player",
		"target_id": target_id,
		"location_id": "cafe",
		"topic_id": "cafe_life",
		"opening_mode": "neutral",
	}


func _test_requires_player_context_and_one_active_target() -> void:
	var agent = PlayerConversationAgent.new()
	_expect(agent.begin("yui", _context(), -1).is_empty(), "Negative simulation time must be rejected.")
	var wrong_context := _context()
	wrong_context["initiator_id"] = "mina"
	_expect(agent.begin("yui", wrong_context, 500).is_empty(), "The context must identify the player as initiator.")
	_expect(agent.begin("", _context(""), 500).is_empty(), "An empty NPC target must be rejected.")
	var session: Dictionary = agent.begin("yui", _context(), 500)
	_expect(not session.is_empty(), "A valid player-to-NPC context should start a session.")
	_expect(session.get("next_speaker_id") == "player", "The player must own the first turn.")
	_expect(agent.begin("yui", _context(), 501).is_empty(), "The player cannot open a second active session with the same NPC.")
	_expect(agent.active_session_count() == 1, "Rejected duplicate sessions must not change active-session count.")


func _test_preserves_player_text_exactly_and_enforces_turns() -> void:
	var agent = PlayerConversationAgent.new()
	var session: Dictionary = agent.begin("yui", _context(), 500)
	var session_id := str(session.get("session_id", ""))
	var utterance := "  سلام Yui!  
من امروز مدرسه نبودم. 🌸  "
	var player_turn: Dictionary = agent.submit_player_utterance(session_id, utterance, 501)
	_expect(player_turn.get("accepted", false), "A non-empty player utterance should be accepted.")
	_expect(player_turn.get("turn", {}).get("text", "") == utterance, "Player text must be preserved byte-for-byte at the String value level, including whitespace and Unicode.")
	_expect(agent.get_session(session_id).get("next_speaker_id") == "yui", "After the player speaks, the target NPC must own the next turn.")
	_expect(not agent.submit_player_utterance(session_id, "second message", 501).get("accepted", false), "The player cannot submit twice without an NPC turn.")
	_expect(not agent.submit_npc_response(session_id, "mina", "answer", 501).get("accepted", false), "A different NPC must not answer for the target.")
	var npc_turn: Dictionary = agent.submit_npc_response(session_id, "yui", "ask_back", 501)
	_expect(npc_turn.get("accepted", false), "The target NPC should be able to submit a supported response action.")
	_expect(agent.get_session(session_id).get("next_speaker_id") == "player", "After the NPC responds, the player must receive the next turn.")


func _test_rejects_invalid_or_oversized_player_text() -> void:
	var agent = PlayerConversationAgent.new()
	var session: Dictionary = agent.begin("yui", _context(), 500)
	var session_id := str(session.get("session_id", ""))
	_expect(not agent.submit_player_utterance(session_id, "   \n  ", 501).get("accepted", false), "Whitespace-only player text must be rejected.")
	_expect(not agent.submit_player_utterance(session_id, "x".repeat(1001), 501).get("accepted", false), "Player utterances over the configured limit must be rejected.")
	_expect(agent.get_session(session_id).get("turns", []).is_empty(), "Rejected player text must not be stored as a turn.")


func _test_npc_terminal_responses_close_without_completion() -> void:
	for response_type in ["decline", "ignore", "disengage"]:
		var agent = PlayerConversationAgent.new()
		var session: Dictionary = agent.begin("yui", _context(), 500)
		var session_id := str(session.get("session_id", ""))
		agent.submit_player_utterance(session_id, "سلام، می‌تونم باهات حرف بزنم؟", 501)
		var outcome: Dictionary = agent.submit_npc_response(session_id, "yui", response_type, 501)
		_expect(outcome.get("accepted", false), "Supported terminal NPC responses must be accepted: " + response_type)
		_expect(outcome.get("status") != "active", "A terminal NPC response must close the session: " + response_type)
		_expect(not agent.submit_player_utterance(session_id, "ادامه بده", 502).get("accepted", false), "A closed session must reject further turns: " + response_type)


func _test_player_can_disengage_without_creating_world_facts() -> void:
	var agent = PlayerConversationAgent.new()
	var session: Dictionary = agent.begin("yui", _context(), 500)
	var session_id := str(session.get("session_id", ""))
	var ended: Dictionary = agent.disengage(session_id, "player_left")
	_expect(ended.get("status") == "disengaged", "The player must be able to end their own session.")
	_expect(ended.get("ended_by") == "player", "The session must record who disengaged.")
	_expect(agent.active_session_count() == 0, "Disengaging must release the active NPC target.")
	_expect(agent.disengage(session_id).is_empty(), "A terminal session cannot be ended twice.")


func _test_expiry_and_defensive_snapshots() -> void:
	var agent = PlayerConversationAgent.new()
	var session: Dictionary = agent.begin("yui", _context(), 500)
	var session_id := str(session.get("session_id", ""))
	session["turns"].append({"text": "tampered"})
	_expect(agent.get_session(session_id).get("turns", []).is_empty(), "Returned session snapshots must be defensive copies.")
	_expect(agent.expire_sessions(515) == 0, "A session at the duration boundary must remain active.")
	_expect(agent.expire_sessions(516) == 1, "A session older than the maximum duration must expire.")
	_expect(agent.get_session(session_id).get("status") == "expired", "Expired sessions must expose an explicit status.")
	_expect(agent.active_session_count() == 0, "Expired sessions must release their target.")
	var next_session: Dictionary = agent.begin("yui", _context(), 516)
	_expect(not next_session.is_empty(), "An expired target must be available for a later conversation.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
