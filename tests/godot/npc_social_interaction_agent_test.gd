extends SceneTree

const SocialAgent = preload("res://scripts/simulation/npc_social_interaction_agent.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_proposes_only_close_distinct_registered_pairs()
	_test_orders_participants_deterministically()
	_test_rejects_invalid_participants_and_positions()
	if failures > 0:
		push_error("NPC social interaction agent tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC social interaction agent tests passed.")
	quit(0)


func _test_proposes_only_close_distinct_registered_pairs() -> void:
	var agent = SocialAgent.new()
	var proposal: Dictionary = agent.propose_pair("mina", Vector3(0, 0, 0), "yui", Vector3(1.5, 0, 0))
	_expect(not proposal.is_empty(), "A pair within the proximity radius should produce a proposal.")
	_expect(is_equal_approx(float(proposal.get("distance_m", -1.0)), 1.5), "Proposal should preserve measured separation.")
	var far_proposal: Dictionary = agent.propose_pair("mina", Vector3.ZERO, "yui", Vector3(4, 0, 0))
	_expect(far_proposal.is_empty(), "A pair outside the proximity radius must not produce a proposal.")


func _test_orders_participants_deterministically() -> void:
	var agent = SocialAgent.new()
	var proposal: Dictionary = agent.propose_pair("yui", Vector3.ZERO, "mina", Vector3.ONE)
	_expect(proposal.get("participant_ids", []) == ["mina", "yui"], "Participant IDs must be sorted regardless of input order.")


func _test_rejects_invalid_participants_and_positions() -> void:
	var agent = SocialAgent.new()
	_expect(agent.propose_pair("", Vector3.ZERO, "yui", Vector3.ONE).is_empty(), "Empty participant IDs must be rejected.")
	_expect(agent.propose_pair("mina", Vector3.ZERO, "mina", Vector3.ONE).is_empty(), "Self-interaction proposals must be rejected.")
	_expect(agent.propose_pair("mina", Vector3(INF, 0, 0), "yui", Vector3.ZERO).is_empty(), "Non-finite positions must be rejected.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
