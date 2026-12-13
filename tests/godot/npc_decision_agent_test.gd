extends SceneTree

const DecisionAgent = preload("res://scripts/simulation/npc_decision_agent.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_registers_validated_options()
	_test_suggests_top_ranked_goal_without_options()
	_test_applies_option_fit_bonus_deterministically()
	_test_interrupts_replace_and_queue()
	_test_holds_when_no_candidates()
	_test_survives_bad_inputs_without_mutation()
	_test_same_inputs_produce_same_decision()
	_test_extensible_needs_and_suggestion_contract()

	if failures > 0:
		push_error("Hamsaye NPC decision agent tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC decision agent tests passed.")
	quit(0)


func _ranked_entry(id: String, action: String, score: float, need: String = "") -> Dictionary:
	return {
		"goal_id": id,
		"kind": "short_term",
		"action": action,
		"need": need,
		"priority": score,
		"preferred_location": "",
		"status": "active",
		"effective_priority": score,
	}


func _option(id: String, action: String, serves: Variant = []) -> Dictionary:
	return {"option_id": id, "action": action, "serves_needs": serves}


func _interrupt(id: String, action: String, priority: float, reason: String = "urgent_change") -> Dictionary:
	return {"interrupt_id": id, "reason": reason, "action": action, "priority": priority}


func _test_registers_validated_options() -> void:
	var agent = DecisionAgent.new()
	_expect(agent.register_option(_option("eat_snack", "eat_snack", ["hunger"])), "A well-formed option must register.")
	_expect(not agent.register_option(_option("eat_snack", "eat_snack", ["hunger"])), "Duplicate option ids must be rejected.")
	_expect(not agent.register_option(_option("", "eat_snack")), "Empty option ids must be rejected.")
	_expect(not agent.register_option(_option("opt1", "")), "Empty option actions must be rejected.")
	_expect(not agent.register_option(_option("opt2", "do_thing", ["charisma"])), "Options serving undeclared needs must be rejected.")
	_expect(not agent.register_option(_option("opt3", "do_thing", "hunger")), "A non-array serves_needs must be rejected.")
	_expect(not agent.register_option("not_a_dictionary"), "Non-dictionary options must be rejected.")
	_expect(agent.registered_option_ids() == ["eat_snack"], "Rejected options must not enter the registry.")


func _test_suggests_top_ranked_goal_without_options() -> void:
	var agent = DecisionAgent.new()
	var ranked: Array = [
		_ranked_entry("eat", "eat_snack", 0.75, "hunger"),
		_ranked_entry("rest", "take_a_break", 0.5, "energy"),
	]
	var decision: Dictionary = agent.decide({"hunger": 0.9, "energy": 0.2}, ranked)
	_expect(decision["kind"] == "suggestion", "Every output must be an explicit suggestion, not an event.")
	_expect(decision["status"] == "suggested", "With candidates the decision must be suggested.")
	_expect(decision["source"] == "goal" and decision["source_id"] == "eat", "The top-ranked goal must win.")
	_expect(decision["action"] == "eat_snack", "The suggestion must carry the winning action.")
	_expect(is_equal_approx(decision["score"], 0.75), "The suggestion score must mirror the ranked priority.")
	_expect(decision["fit_bonus_applied"] == false, "No options registered means no fit bonus.")
	_expect(decision["superseded_previous"] == false, "The first suggestion cannot supersede anything.")
	var stored: Dictionary = agent.current_decision()
	_expect(stored["action"] == "eat_snack", "current_decision must expose the stored suggestion.")
	stored["score"] = 99.0
	_expect(agent.current_decision()["score"] != 99.0, "Mutating a returned decision must not touch internal state.")


func _test_applies_option_fit_bonus_deterministically() -> void:
	var agent = DecisionAgent.new()
	agent.register_option(_option("eat_option", "eat_snack", ["hunger"]))
	var ranked: Array = [
		_ranked_entry("eat", "eat_snack", 0.75, "hunger"),
		_ranked_entry("rest", "take_a_break", 0.5, "energy"),
	]
	var decision: Dictionary = agent.decide({"hunger": 0.9}, ranked)
	_expect(is_equal_approx(decision["score"], 0.8), "An option serving the tied need must add the documented fit bonus.")
	_expect(decision["fit_bonus_applied"] == true, "The fit bonus must be reported explicitly.")
	_expect(decision["source_id"] == "eat", "The bonus must not change who wins.")

	var free_agent = DecisionAgent.new()
	free_agent.register_option(_option("homework_option", "do_homework", ["stress"]))
	var untied: Dictionary = free_agent.decide({}, [_ranked_entry("homework", "do_homework", 0.6)])
	_expect(is_equal_approx(untied["score"], 0.65), "An option may serve a goal without a tied need.")
	_expect(untied["fit_bonus_applied"] == true, "Untied goals still report the option fit.")

	var strict_agent = DecisionAgent.new()
	strict_agent.register_option(_option("rest_option", "take_a_break", ["hunger"]))
	var mismatched: Dictionary = strict_agent.decide({}, [_ranked_entry("rest", "take_a_break", 0.5, "energy")])
	_expect(is_equal_approx(mismatched["score"], 0.5), "An option that does not serve the goal's need adds no bonus.")
	_expect(mismatched["fit_bonus_applied"] == false, "The fit flag must stay false on mismatch.")


func _test_interrupts_replace_and_queue() -> void:
	var agent = DecisionAgent.new()
	var ranked: Array = [_ranked_entry("eat", "eat_snack", 0.75, "hunger")]
	agent.decide({"hunger": 0.9}, ranked)
	_expect(agent.submit_interrupt(_interrupt("int1", "answer_teacher", 0.9, "teacher_calls")), "A well-formed interrupt must be queued.")
	_expect(agent.pending_interrupt_ids() == ["int1"], "Queued interrupts must be listed in submission order.")
	var urgent: Dictionary = agent.decide({"hunger": 0.9}, ranked)
	_expect(urgent["source"] == "interrupt" and urgent["source_id"] == "int1", "A high-priority interrupt must replace the goal suggestion.")
	_expect(urgent["action"] == "answer_teacher", "The interrupt must carry its own action.")
	_expect(is_equal_approx(urgent["score"], 1.0), "Interrupt priority plus the boost must clamp to [0, 1].")
	_expect(urgent["superseded_previous"] == true, "Replacing a goal suggestion must be reported as superseded.")
	_expect(agent.pending_interrupt_ids().is_empty(), "A winning interrupt must be consumed.")
	_expect(not agent.submit_interrupt(_interrupt("int1", "answer_teacher", 0.9)), "Consumed interrupt ids must not be resubmittable.")
	_expect(not agent.submit_interrupt(_interrupt("int2", "wave_back", 1.5)), "Out-of-range interrupt priorities must be rejected.")
	_expect(not agent.submit_interrupt(_interrupt("int2", "wave_back", NAN)), "NaN interrupt priorities must be rejected.")
	_expect(not agent.submit_interrupt(_interrupt("int2", "", 0.4)), "Interrupts without an action must be rejected.")

	var polite = DecisionAgent.new()
	var goals: Array = [_ranked_entry("eat", "eat_snack", 0.75, "hunger")]
	polite.submit_interrupt(_interrupt("int2", "wave_back", 0.3, "passing_friend"))
	var calm: Dictionary = polite.decide({"hunger": 0.9}, goals)
	_expect(calm["source"] == "goal", "A low-priority interrupt must lose to the ranked goal.")
	_expect(polite.pending_interrupt_ids() == ["int2"], "A losing interrupt must stay queued for later decisions.")
	_expect(polite.cancel_interrupt("int2"), "A queued interrupt can be cancelled.")
	_expect(not polite.cancel_interrupt("int2"), "Cancelling twice must be rejected.")
	_expect(not polite.cancel_interrupt("missing"), "Unknown interrupt ids must be rejected.")
	_expect(polite.pending_interrupt_ids().is_empty(), "Cancelled interrupts must leave the queue.")


func _test_holds_when_no_candidates() -> void:
	var agent = DecisionAgent.new()
	var held: Dictionary = agent.decide({}, [])
	_expect(held["kind"] == "suggestion", "A hold is still an advisory suggestion record.")
	_expect(held["status"] == "hold", "Without candidates the agent must hold.")
	_expect(held["action"] == "" and held["source"] == "", "A hold must not fabricate an action.")
	_expect(held["superseded_previous"] == false, "A first hold cannot supersede anything.")
	var decided = DecisionAgent.new()
	decided.decide({}, [_ranked_entry("eat", "eat_snack", 0.75, "hunger")])
	var after_empty: Dictionary = decided.decide({}, [])
	_expect(after_empty["status"] == "hold", "An empty candidate list must hold even after a suggestion.")
	_expect(after_empty["superseded_previous"] == true, "Holding after a suggestion supersedes it.")
	_expect(decided.current_decision()["status"] == "hold", "The stored decision must reflect the hold.")


func _test_survives_bad_inputs_without_mutation() -> void:
	var agent = DecisionAgent.new()
	var bad_types: Dictionary = agent.decide("not_a_dict", "not_an_array")
	_expect(bad_types["status"] == "hold", "Non-dictionary needs and non-array goals must degrade to a hold.")
	var ranked: Array = [
		"not_a_dictionary",
		{"goal_id": "no_action"},
		_ranked_entry("neg", "do_thing", -0.5),
		_ranked_entry("nan", "do_thing", NAN),
		_ranked_entry("big", "do_thing", 5.0),
	]
	var before: Array = ranked.duplicate(true)
	var decision: Dictionary = agent.decide({}, ranked, "not_a_context")
	_expect(decision["source_id"] == "big", "Out-of-range scores must clamp, and the clamped maximum must win.")
	_expect(is_equal_approx(decision["score"], 1.0), "A score above 1 must clamp to 1.")
	var unchanged: bool = ranked.size() == before.size()
	for index in ranked.size():
		if index == 3:
			continue
		unchanged = unchanged and ranked[index] == before[index]
	_expect(unchanged, "decide must never mutate the caller's ranked goal array.")
	_expect(is_nan(ranked[3]["effective_priority"]), "The NaN entry must stay exactly as submitted.")
	_expect(decision["status"] == "suggested", "Malformed entries are skipped, not fatal.")
	var honest = DecisionAgent.new()
	var clean: Array = [_ranked_entry("eat", "eat_snack", 0.75, "hunger")]
	honest.decide({}, clean, {})
	_expect(honest.current_decision()["source_id"] == "eat", "Well-formed inputs must still decide normally.")


func _test_same_inputs_produce_same_decision() -> void:
	var first = DecisionAgent.new()
	first.register_option(_option("eat_option", "eat_snack", ["hunger"]))
	var second = DecisionAgent.new()
	second.register_option(_option("eat_option", "eat_snack", ["hunger"]))
	var ranked: Array = [
		_ranked_entry("eat", "eat_snack", 0.75, "hunger"),
		_ranked_entry("rest", "take_a_break", 0.5, "energy"),
	]
	var left: Dictionary = first.decide({"hunger": 0.9, "energy": 0.2}, ranked)
	var right: Dictionary = second.decide({"hunger": 0.9, "energy": 0.2}, ranked)
	_expect(left == right, "Identical agents with identical inputs must produce identical decisions.")
	var replay: Dictionary = first.decide({"hunger": 0.9, "energy": 0.2}, ranked)
	_expect(replay["action"] == left["action"] and is_equal_approx(replay["score"], left["score"]), "Re-deciding with unchanged inputs must keep the same winner.")
	_expect(replay["superseded_previous"] == false, "Re-selecting the current winner must not count as superseding.")


func _test_extensible_needs_and_suggestion_contract() -> void:
	var extended = DecisionAgent.new(["hunger", "energy", "social_need", "stress", "focus"])
	_expect(extended.register_option(_option("focus_option", "study_for_exam", ["focus"])), "Options may serve needs declared by the constructor.")
	var decision: Dictionary = extended.decide({}, [_ranked_entry("study", "study_for_exam", 0.7, "focus")])
	_expect(decision["source_id"] == "study" and decision["fit_bonus_applied"] == true, "Extended needs must flow through scoring.")
	_expect(decision["kind"] == "suggestion", "Suggestions must stay advisory by contract.")
	var plain = DecisionAgent.new()
	_expect(not plain.register_option(_option("focus_option", "study_for_exam", ["focus"])), "The default agent must reject undeclared needs.")
	_expect(plain.current_decision().is_empty(), "current_decision must be empty before the first decide.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
