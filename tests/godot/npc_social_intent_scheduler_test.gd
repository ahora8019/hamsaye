extends SceneTree

const IntentScheduler = preload("res://scripts/simulation/npc_social_intent_scheduler.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_disabled_initiative_does_not_propose()
	_test_outgoing_npc_can_propose_deterministically()
	_test_reserved_temperament_only_greets()
	_test_recent_refusal_memory_suppresses_reapproach()
	_test_rejects_invalid_profiles_and_context()
	if failures > 0:
		push_error("NPC autonomous social intent scheduler tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC autonomous social intent scheduler tests passed.")
	quit(0)


func _state() -> Dictionary:
	return {"activity_id": "walking", "location_id": "park", "social_availability": "available", "memories": []}


func _profile(initiative: float = 1.0, temperament: String = "outgoing") -> Dictionary:
	return {"initiative": initiative, "temperament": temperament}


func _test_disabled_initiative_does_not_propose() -> void:
	var scheduler = IntentScheduler.new()
	var result: Dictionary = scheduler.propose_pair("mina", _state(), _profile(0.0), "yui", _state(), _profile(0.0), 500)
	_expect(result.is_empty(), "NPCs with zero initiative must not autonomously initiate interactions.")


func _test_outgoing_npc_can_propose_deterministically() -> void:
	var scheduler = IntentScheduler.new()
	var first: Dictionary = scheduler.propose_pair("mina", _state(), _profile(), "yui", _state(), _profile(0.0), 500)
	var second: Dictionary = scheduler.propose_pair("mina", _state(), _profile(), "yui", _state(), _profile(0.0), 500)
	_expect(not first.is_empty(), "A fully initiative-driven outgoing NPC should propose an eligible interaction.")
	_expect(first == second, "The same pair, profiles, memories, and simulation minute must yield the same proposal.")
	_expect(first.get("initiator_id") == "mina", "The scheduler must preserve the eligible initiator.")
	_expect(first.get("intent") in ["greeting", "brief_question", "invite_to_talk"], "The scheduler must emit only supported social intents.")


func _test_reserved_temperament_only_greets() -> void:
	var scheduler = IntentScheduler.new()
	var result: Dictionary = scheduler.propose_pair("mina", _state(), _profile(1.0, "reserved"), "yui", _state(), _profile(0.0), 501)
	_expect(result.get("intent") == "greeting", "Reserved temperament must not autonomously escalate beyond a greeting.")


func _test_recent_refusal_memory_suppresses_reapproach() -> void:
	var scheduler = IntentScheduler.new()
	var state := _state()
	state["memories"] = [{
		"event_type": "npc.social.interaction.declined",
		"event_day": 1,
		"event_minute": 490,
		"details": {"initiator_id": "mina", "target_id": "yui", "intent": "greeting", "status": "declined"}
	}]
	var result: Dictionary = scheduler.propose_pair("mina", state, _profile(), "yui", _state(), _profile(0.0), 500)
	_expect(result.is_empty(), "A recent remembered refusal must prevent repeated autonomous approaches during its cooldown.")


func _test_rejects_invalid_profiles_and_context() -> void:
	var scheduler = IntentScheduler.new()
	var invalid_profile := _profile(1.5)
	_expect(scheduler.propose_pair("mina", _state(), invalid_profile, "yui", _state(), _profile(0.0), 500).is_empty(), "Out-of-range initiative must fail closed.")
	var busy_state := _state()
	busy_state["social_availability"] = "busy"
	_expect(scheduler.propose_pair("mina", busy_state, _profile(), "yui", _state(), _profile(0.0), 500).is_empty(), "Busy NPCs must not initiate autonomous interactions.")
	var other_location := _state()
	other_location["location_id"] = "cafe"
	_expect(scheduler.propose_pair("mina", _state(), _profile(), "yui", other_location, _profile(0.0), 500).is_empty(), "NPCs at different scheduled locations must not interact.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
