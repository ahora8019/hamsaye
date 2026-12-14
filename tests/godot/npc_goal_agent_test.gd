extends SceneTree

const GoalAgent = preload("res://scripts/simulation/npc_goal_agent.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_adds_and_lists_validated_goals()
	_test_cancels_completes_and_updates_goals()
	_test_prioritize_orders_by_need_urgency_and_priority()
	_test_prioritize_is_deterministic_and_location_aware()
	_test_prioritize_ignores_bad_need_data()
	_test_prioritize_never_mutates_goal_state()
	_test_valid_need_names_come_from_the_constructor()
	_test_preferred_activity_boosts_matching_goal()

	if failures > 0:
		push_error("Hamsaye NPC goal agent tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC goal agent tests passed.")
	quit(0)


func _goal(id: String, action: String, kind: String, need: String, priority: float, preferred_location: String = "") -> Dictionary:
	return {
		"goal_id": id,
		"kind": kind,
		"action": action,
		"need": need,
		"priority": priority,
		"preferred_location": preferred_location,
	}


func _test_adds_and_lists_validated_goals() -> void:
	var agent = GoalAgent.new()
	_expect(agent.add_goal(_goal("eat_lunch", "eat_at_cafeteria", "short_term", "hunger", 0.5)), "A well-formed goal must be accepted.")
	_expect(not agent.add_goal(_goal("eat_lunch", "eat_at_cafeteria", "short_term", "hunger", 0.5)), "Duplicate goal ids must be rejected.")
	_expect(not agent.add_goal(_goal("", "eat_at_cafeteria", "short_term", "hunger", 0.5)), "Empty goal ids must be rejected.")
	_expect(not agent.add_goal(_goal("g1", "", "short_term", "hunger", 0.5)), "Empty actions must be rejected.")
	_expect(not agent.add_goal(_goal("g2", "study", "yearly", "", 0.5)), "Unknown goal kinds must be rejected.")
	_expect(not agent.add_goal(_goal("g3", "study", "short_term", "popularity", 0.5)), "Goals tied to unknown needs must be rejected.")
	_expect(not agent.add_goal(_goal("g4", "study", "short_term", "", 1.5)), "Priorities above 1 must be rejected.")
	_expect(not agent.add_goal(_goal("g5", "study", "short_term", "", NAN)), "NaN priorities must be rejected.")
	_expect(not agent.add_goal("not_a_dictionary"), "Non-dictionary goals must be rejected.")
	_expect(agent.active_goals().size() == 1, "Rejected goals must not enter the active list.")
	_expect(agent.active_goals()[0]["status"] == "active", "Accepted goals must start active.")
	_expect(agent.active_goals()[0]["priority"] == 0.5, "Accepted goals must keep their declared priority.")


func _test_cancels_completes_and_updates_goals() -> void:
	var agent = GoalAgent.new()
	agent.add_goal(_goal("read", "read_in_library", "short_term", "", 0.4))
	agent.add_goal(_goal("join_club", "join_art_club", "long_term", "", 0.6))
	_expect(agent.cancel_goal("read"), "An active goal can be cancelled.")
	_expect(not agent.cancel_goal("read"), "Cancelling twice must be rejected.")
	_expect(not agent.complete_goal("read"), "A cancelled goal cannot be completed.")
	_expect(not agent.cancel_goal("missing"), "Unknown goal ids must be rejected.")
	_expect(agent.active_goals().size() == 1, "Only the untouched goal stays active.")
	_expect(agent.complete_goal("join_club"), "An active goal can be completed.")
	_expect(not agent.complete_goal("join_club"), "Completing twice must be rejected.")
	var updater = GoalAgent.new()
	updater.add_goal(_goal("study", "study_for_exam", "short_term", "", 0.3))
	_expect(updater.update_priority("study", 0.8), "Active goal priorities must be updatable.")
	_expect(updater.active_goals()[0]["priority"] == 0.8, "Priority updates must be stored.")
	_expect(not updater.update_priority("study", 2.0), "Out-of-range priority updates must be rejected.")
	_expect(not updater.update_priority("study", NAN), "NaN priority updates must be rejected.")
	_expect(not updater.update_priority("missing", 0.5), "Unknown goal updates must be rejected.")
	_expect(updater.active_goals()[0]["priority"] == 0.8, "Rejected updates must not mutate the stored priority.")


func _test_prioritize_orders_by_need_urgency_and_priority() -> void:
	var agent = GoalAgent.new()
	agent.add_goal(_goal("eat", "eat_at_cafeteria", "short_term", "hunger", 0.3))
	agent.add_goal(_goal("rest", "take_a_break", "short_term", "energy", 0.3))
	agent.add_goal(_goal("homework", "do_homework", "short_term", "", 0.6))
	var ranked: Array = agent.prioritize({"hunger": 0.9, "energy": 0.2, "social_need": 0.3, "stress": 0.1})
	_expect(ranked.size() == 3, "All active goals must be ranked.")
	_expect(ranked[0]["goal_id"] == "eat", "A high-urgency hunger goal must outrank a fixed-priority goal.")
	_expect(ranked[1]["goal_id"] == "rest", "A high-urgency low-energy goal must outrank a mid-priority goal.")
	_expect(ranked[2]["goal_id"] == "homework", "The fixed-priority goal must fall behind urgent needs.")
	_expect(is_equal_approx(ranked[0]["effective_priority"], 0.75), "Effective priority must combine base priority and need severity.")
	_expect(is_equal_approx(ranked[2]["effective_priority"], 0.6), "Goals without a tied need must keep their base priority.")


func _test_prioritize_is_deterministic_and_location_aware() -> void:
	var agent = GoalAgent.new()
	agent.add_goal(_goal("twin_a", "sketch_in_park", "short_term", "", 0.5, "park"))
	agent.add_goal(_goal("twin_b", "sketch_in_hall", "short_term", "", 0.5))
	var first: Array = agent.prioritize({"hunger": 0.4}, {"location_id": "park"})
	var second: Array = agent.prioritize({"hunger": 0.4}, {"location_id": "park"})
	_expect(first == second, "Repeated prioritization with identical inputs must be identical.")
	_expect(first[0]["goal_id"] == "twin_a", "The goal matching the current location must rank first on equal priority.")
	_expect(first[0]["effective_priority"] > first[1]["effective_priority"], "Location match must add a documented boost.")
	var no_context: Array = agent.prioritize({"hunger": 0.4})
	_expect(no_context[0]["goal_id"] == "twin_a", "Ties without a location boost must break on ascending goal id.")


func _test_prioritize_ignores_bad_need_data() -> void:
	var agent = GoalAgent.new()
	agent.add_goal(_goal("walk", "walk_in_garden", "short_term", "social_need", 0.4))
	var ranked: Array = agent.prioritize({"social_need": "high"})
	_expect(is_equal_approx(ranked[0]["effective_priority"], 0.4), "Non-numeric need values must be ignored.")
	var clamped: Array = agent.prioritize({"social_need": 7.0})
	_expect(is_equal_approx(clamped[0]["effective_priority"], 0.4), "Out-of-range need values must be ignored, not trusted.")
	var nan: Array = agent.prioritize({"social_need": NAN})
	_expect(is_equal_approx(nan[0]["effective_priority"], 0.4), "NaN need values must be ignored.")
	var empty: Array = agent.prioritize({})
	_expect(empty.size() == 1, "Prioritization without needs data must still rank goals.")


func _test_prioritize_never_mutates_goal_state() -> void:
	var agent = GoalAgent.new()
	agent.add_goal(_goal("tend", "water_plants", "long_term", "", 0.5))
	var before: Array = agent.active_goals()
	agent.prioritize({"hunger": 0.9})
	var after: Array = agent.active_goals()
	_expect(before == after, "Prioritization must not modify stored goals.")
	_expect(not after[0].has("effective_priority"), "Derived priorities must not leak into stored goals.")
	_expect(after[0]["status"] == "active", "Prioritization must not change goal status.")


func _test_valid_need_names_come_from_the_constructor() -> void:
	var extended = GoalAgent.new(["hunger", "energy", "social_need", "stress", "focus"])
	_expect(extended.add_goal(_goal("study", "study_for_exam", "short_term", "focus", 0.5)), "A need declared by the constructor must be accepted.")
	var plain = GoalAgent.new()
	_expect(not plain.add_goal(_goal("study", "study_for_exam", "short_term", "focus", 0.5)), "Undeclared needs must be rejected by the default agent.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _test_preferred_activity_boosts_matching_goal() -> void:
	var agent = GoalAgent.new()
	_expect(agent.add_goal({
		"goal_id": "scheduled_goal",
		"kind": "short_term",
		"action": "study",
		"need": "",
		"priority": 0.5,
		"preferred_activity": "morning_class",
	}), "Goals may declare a preferred schedule activity.")
	_expect(agent.add_goal(_goal("fallback_goal", "wander", "short_term", "", 0.55)), "A competing fallback goal should be accepted.")
	var ranked: Array = agent.prioritize({}, {"activity_id": "morning_class"})
	_expect(ranked[0]["goal_id"] == "scheduled_goal", "A goal matching the NPC's active schedule activity must receive a deterministic ranking boost.")
	_expect(is_equal_approx(float(ranked[0]["effective_priority"]), 0.6), "The matching activity boost must be exactly 0.1.")
