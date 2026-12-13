extends SceneTree

const Runtime = preload("res://scripts/world/npc_simulation_runtime.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var api_probe = Runtime.new()
	if not api_probe.has_method("register_npc_action_handler") or not api_probe.has_method("execute_npc_action"):
		push_error("NPC action execution runtime API is not implemented yet.")
		api_probe.free()
		quit(1)
		return
	api_probe.free()
	_test_valid_noop_execution_and_idempotency()
	_test_unknown_npc_rejection()
	_test_missing_goal_rejection()
	_test_cancelled_and_completed_goal_rejection()
	_test_stale_decision_rejection()
	_test_unregistered_action_rejection()
	_test_failed_precondition_rejection()

	if failures > 0:
		push_error("NPC action execution runtime tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC action execution runtime tests passed.")
	quit(0)


func _new_runtime(action_id: String = "test.noop", register_handler: bool = true, precondition_passes: bool = true):
	var runtime = Runtime.new()
	runtime.configure([{"npc_id": "mina"}], 1, 420)
	_expect(runtime.add_npc_goal("mina", {
		"goal_id": "test_goal",
		"kind": "short_term",
		"action": action_id,
		"need": "",
		"priority": 0.8,
	}), "Fixture goal should be registered.")
	_expect(runtime.register_npc_behavior_option("mina", {
		"option_id": "test_option",
		"action": action_id,
	}), "Fixture behavior option should be registered.")
	if register_handler:
		var precondition := func(_context: Dictionary) -> bool:
			return precondition_passes
		var handler := func(_context: Dictionary) -> Dictionary:
			return {"committed": true, "outcome": "noop"}
		_expect(runtime.register_npc_action_handler(action_id, precondition, handler), "Fixture action handler should be registered.")
	runtime.advance_minutes(5)
	return runtime


func _test_valid_noop_execution_and_idempotency() -> void:
	var runtime = _new_runtime()
	var suggestion: Dictionary = runtime.get_npc_planner_suggestion("mina")
	var event_count_before: int = runtime.get("simulation_world").event_log.size()
	var memories_before: Array = runtime.get_npc_snapshot("mina").get("memories", [])
	var first: Dictionary = runtime.execute_npc_action("mina", "request_once", str(suggestion.get("decision_id", "")))
	_expect(first.get("executed") == true, "A fresh, valid, registered no-op action should execute.")
	_expect(first.get("action") == "test.noop", "The execution result should identify the registered action.")
	var duplicate: Dictionary = runtime.execute_npc_action("mina", "request_once", str(suggestion.get("decision_id", "")))
	_expect(duplicate.get("executed") == false and duplicate.get("reason") == "duplicate_request", "A request ID must not execute twice.")
	_expect(runtime.get("simulation_world").event_log.size() == event_count_before, "The no-op fixture must not create authoritative world events.")
	_expect(runtime.get_npc_snapshot("mina").get("memories", []) == memories_before, "The no-op fixture must not create NPC memories.")
	runtime.free()


func _test_unknown_npc_rejection() -> void:
	var runtime = _new_runtime()
	var suggestion: Dictionary = runtime.get_npc_planner_suggestion("mina")
	var result: Dictionary = runtime.execute_npc_action("unknown", "unknown_npc_request", str(suggestion.get("decision_id", "")))
	_expect(result.get("executed") == false and result.get("reason") == "unknown_npc", "Unknown NPCs must be rejected.")
	runtime.free()


func _test_missing_goal_rejection() -> void:
	var runtime = _new_runtime()
	var suggestion: Dictionary = runtime.get_npc_planner_suggestion("mina")
	runtime.get("simulation_world").goal_agents["mina"]._goals.erase("test_goal")
	var result: Dictionary = runtime.execute_npc_action("mina", "missing_goal_request", str(suggestion.get("decision_id", "")))
	_expect(result.get("executed") == false, "A suggestion whose goal no longer exists must be rejected.")
	runtime.free()


func _test_cancelled_and_completed_goal_rejection() -> void:
	for transition in ["cancelled", "completed"]:
		var runtime = _new_runtime()
		var suggestion: Dictionary = runtime.get_npc_planner_suggestion("mina")
		if transition == "cancelled":
			runtime.get("simulation_world").cancel_npc_goal("mina", "test_goal")
		else:
			runtime.get("simulation_world").complete_npc_goal("mina", "test_goal")
		var result: Dictionary = runtime.execute_npc_action("mina", "inactive_%s_request" % transition, str(suggestion.get("decision_id", "")))
		_expect(result.get("executed") == false, "A %s goal must not authorize execution." % transition)
		runtime.free()


func _test_stale_decision_rejection() -> void:
	var runtime = _new_runtime()
	var stale: Dictionary = runtime.get_npc_planner_suggestion("mina")
	runtime.advance_minutes(5)
	var result: Dictionary = runtime.execute_npc_action("mina", "stale_decision_request", str(stale.get("decision_id", "")))
	_expect(result.get("executed") == false and result.get("reason") == "stale_decision", "A superseded planner decision must be rejected.")
	runtime.free()


func _test_unregistered_action_rejection() -> void:
	var runtime = _new_runtime("test.unregistered", false)
	var suggestion: Dictionary = runtime.get_npc_planner_suggestion("mina")
	var result: Dictionary = runtime.execute_npc_action("mina", "unregistered_action_request", str(suggestion.get("decision_id", "")))
	_expect(result.get("executed") == false and result.get("reason") == "unregistered_action", "Actions without a registered handler must be rejected.")
	runtime.free()


func _test_failed_precondition_rejection() -> void:
	var runtime = _new_runtime("test.blocked", true, false)
	var suggestion: Dictionary = runtime.get_npc_planner_suggestion("mina")
	var event_count_before: int = runtime.get("simulation_world").event_log.size()
	var memories_before: Array = runtime.get_npc_snapshot("mina").get("memories", [])
	var result: Dictionary = runtime.execute_npc_action("mina", "failed_precondition_request", str(suggestion.get("decision_id", "")))
	_expect(result.get("executed") == false and result.get("reason") == "precondition_failed", "A failed action precondition must reject execution.")
	_expect(runtime.get("simulation_world").event_log.size() == event_count_before, "Rejected actions must not append world events.")
	_expect(runtime.get_npc_snapshot("mina").get("memories", []) == memories_before, "Rejected actions must not create memories.")
	runtime.free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
