extends SceneTree

const SocialAgent = preload("res://scripts/simulation/npc_social_interaction_agent.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_accepts_valid_greeting_between_available_npcs()
	_test_rejects_busy_or_unavailable_participants()
	_test_respects_both_participants_boundaries()
	_test_supports_decline_and_ignore_without_forcing_interaction()
	_test_rejects_invalid_intents_and_context()
	if failures > 0:
		push_error("NPC social interaction decision tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC social interaction decision tests passed.")
	quit(0)


func _available_state() -> Dictionary:
	return {"activity_id": "walking", "location_id": "park", "social_availability": "available"}


func _test_accepts_valid_greeting_between_available_npcs() -> void:
	var agent = SocialAgent.new()
	var decision: Dictionary = agent.evaluate_interaction("mina", _available_state(), "yui", _available_state(), "greeting", 1.2)
	_expect(decision.get("status") == "accepted", "Available NPCs should be able to accept a valid greeting.")
	_expect(decision.get("initiator_id") == "mina" and decision.get("target_id") == "yui", "Decision should preserve participant roles.")
	_expect(decision.get("intent") == "greeting", "Decision should preserve the interaction intent.")


func _test_rejects_busy_or_unavailable_participants() -> void:
	var agent = SocialAgent.new()
	var busy := _available_state()
	busy["social_availability"] = "busy"
	var unavailable := _available_state()
	unavailable["social_availability"] = "unavailable"
	_expect(agent.evaluate_interaction("mina", busy, "yui", _available_state(), "greeting", 1.0).get("status") == "blocked", "A busy initiator must not start an interaction.")
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", unavailable, "greeting", 1.0).get("status") == "blocked", "An unavailable target must not be interrupted.")


func _test_respects_both_participants_boundaries() -> void:
	var agent = SocialAgent.new()
	var initiator_profile := {"blocked_intents": ["brief_question"]}
	var target_profile := {"blocked_intents": ["greeting"]}
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", _available_state(), "brief_question", 1.0, initiator_profile, {}).get("status") == "blocked", "Initiator boundaries must prevent disallowed intents.")
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", _available_state(), "greeting", 1.0, {}, target_profile).get("status") == "blocked", "Target boundaries must prevent unwanted approaches.")


func _test_supports_decline_and_ignore_without_forcing_interaction() -> void:
	var agent = SocialAgent.new()
	var decline := {"response_policy": "decline"}
	var ignore := {"response_policy": "ignore"}
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", _available_state(), "greeting", 1.0, {}, decline).get("status") == "declined", "Target may explicitly decline an otherwise eligible interaction.")
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", _available_state(), "greeting", 1.0, {}, ignore).get("status") == "ignored", "Target may choose not to respond.")


func _test_rejects_invalid_intents_and_context() -> void:
	var agent = SocialAgent.new()
	var invalid_state := _available_state()
	invalid_state["location_id"] = "cafe"
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", invalid_state, "unknown_intent", 1.0).is_empty(), "Unknown intents must be rejected.")
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", invalid_state, "greeting", 1.0).is_empty(), "NPCs in different scheduled locations must not interact.")
	_expect(agent.evaluate_interaction("mina", _available_state(), "yui", _available_state(), "greeting", 3.0).is_empty(), "Interactions outside the proximity radius must be rejected.")
	_expect(agent.evaluate_interaction("mina", _available_state(), "mina", _available_state(), "greeting", 1.0).is_empty(), "Self-interactions must be rejected.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
