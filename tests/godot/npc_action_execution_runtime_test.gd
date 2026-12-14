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
	_test_eat_snack_commits_only_at_cafe()
	_test_registered_autonomous_action_runs_on_planner_cadence()
	_test_rest_in_park_commits_only_for_tired_yui_at_park()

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
	runtime._latest_planner_suggestions["mina"]["source_id"] = "missing_goal"
	var result: Dictionary = runtime.execute_npc_action("mina", "missing_goal_request", str(suggestion.get("decision_id", "")))
	_expect(result.get("executed") == false, "A suggestion whose goal reference no longer matches the current decision must be rejected.")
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


func _test_eat_snack_commits_only_at_cafe() -> void:
	var runtime = Runtime.new()
	runtime.configure([{"npc_id": "mina"}], 1, 420)
	_expect(runtime.add_npc_goal("mina", {
		"goal_id": "eat_lunch",
		"kind": "short_term",
		"action": "eat_snack",
		"need": "hunger",
		"priority": 0.8,
	}), "Mina's snack goal should be accepted.")
	_expect(runtime.register_npc_behavior_option("mina", {
		"option_id": "eat_snack_option",
		"action": "eat_snack",
		"serves_needs": ["hunger"],
	}), "The snack behavior option should be accepted.")
	var world = runtime.get("simulation_world")
	var before_hunger := float(runtime.get_npc_snapshot("mina").get("internal_state", {}).get("needs", {}).get("hunger", -1.0))
	runtime.advance_minutes(5)
	var suggestion: Dictionary = runtime.get_npc_planner_suggestion("mina")
	_expect(suggestion.get("action") == "eat_snack", "The planner should select Mina's authored snack goal.")
	var blocked: Dictionary = runtime.execute_npc_action("mina", "snack_without_presence", str(suggestion.get("decision_id", "")))
	_expect(blocked.get("executed") == false and blocked.get("reason") == "precondition_failed", "Mina must not eat when her physical presence at the cafe is unverified.")
	_expect(world.event_log.size() == 0, "A rejected snack action must not create a world event.")
	_expect(is_equal_approx(float(runtime.get_npc_snapshot("mina").get("internal_state", {}).get("needs", {}).get("hunger", -1.0)), before_hunger + 0.004), "A rejected snack action must not change hunger.")

	_expect(world.report_npc_observed_location("mina", "cafe"), "The world fixture should report Mina physically at the cafe.")
	# Re-evaluate directly so this test exercises the explicit execution API;
	# the automatic-dispatch path is covered separately below.
	runtime.evaluate_npc_planners()
	suggestion = runtime.get_npc_planner_suggestion("mina")
	var committed: Dictionary = runtime.execute_npc_action("mina", "snack_at_cafe", str(suggestion.get("decision_id", "")))
	_expect(committed.get("executed") == true, "A registered snack action should commit when Mina is physically at the cafe. Result: %s" % str(committed))
	_expect(world.event_log.size() == 1, "A successful snack action should append exactly one authoritative event.")
	var event: Dictionary = world.event_log.snapshot()[0]
	_expect(event.get("event_type") == "npc.need.action.committed", "The snack should be represented by an authoritative action event.")
	_expect(event.get("payload", {}).get("action_id") == "eat_snack", "The event should identify the committed typed action.")
	var after_hunger := float(runtime.get_npc_snapshot("mina").get("internal_state", {}).get("needs", {}).get("hunger", -1.0))
	_expect(after_hunger < before_hunger + 0.01, "Eating a snack should reduce hunger.")
	var memories: Array = runtime.get_npc_snapshot("mina").get("memories", [])
	_expect(memories.size() == 1 and memories[0].get("source") == "performed", "Mina should retain a personal performed-action memory.")
	var goal_still_active := false
	for active_goal in runtime.get("simulation_world").goal_agents["mina"].active_goals():
		if str(active_goal.get("goal_id", "")) == "eat_lunch":
			goal_still_active = true
	_expect(not goal_still_active, "A committed snack action should complete its linked goal.")
	runtime.free()


func _test_registered_autonomous_action_runs_on_planner_cadence() -> void:
	var runtime = Runtime.new()
	runtime.configure([{"npc_id": "mina"}], 1, 420)
	_expect(runtime.add_npc_goal("mina", {
		"goal_id": "autonomous_snack",
		"kind": "short_term",
		"action": "eat_snack",
		"need": "hunger",
		"priority": 0.8,
	}), "Autonomous snack goal should be registered.")
	_expect(runtime.register_npc_behavior_option("mina", {
		"option_id": "autonomous_snack_option",
		"action": "eat_snack",
		"serves_needs": ["hunger"],
	}), "Autonomous snack behavior option should be registered.")
	var world = runtime.get("simulation_world")
	_expect(world.report_npc_observed_location("mina", "cafe"), "Mina should be observed at the cafe for this isolated runtime test.")
	runtime.advance_minutes(4)
	_expect(world.event_log.size() == 0, "Autonomous actions must wait for the five-minute planner boundary.")
	runtime.advance_minutes(1)
	_expect(world.event_log.size() == 1, "A registered automatic action should commit after the planner selects it.")
	_expect(world.event_log.snapshot()[0].get("payload", {}).get("action_id") == "eat_snack", "The autonomous event should identify the selected action.")
	_expect(world.goal_agents["mina"].active_goals().is_empty(), "A committed autonomous action should complete its goal.")
	runtime.free()





func _test_rest_in_park_commits_only_for_tired_yui_at_park() -> void:
	var runtime = Runtime.new()
	runtime.configure([{
		"npc_id": "yui",
		"schedule": [
			{"activity_id": "morning_at_home", "location_id": "residential", "start_minute": 420, "end_minute": 422},
			{"activity_id": "morning_at_park", "location_id": "park", "start_minute": 422, "end_minute": 1080},
			{"activity_id": "evening_at_home", "location_id": "residential", "start_minute": 1080, "end_minute": 1440}
		]
	}], 1, 420)
	_expect(runtime.add_npc_goal("yui", {
		"goal_id": "quiet_park_break",
		"kind": "short_term",
		"action": "rest_in_park",
		"need": "energy",
		"priority": 0.52,
		"preferred_location": "park",
		"preferred_activity": "morning_at_park",
	}), "Yui's rest goal should be registered.")
	_expect(runtime.register_npc_behavior_option("yui", {
		"option_id": "rest_in_park_option",
		"action": "rest_in_park",
		"serves_needs": ["energy"],
	}), "Yui's rest behavior should be registered.")

	var world = runtime.get("simulation_world")
	_expect(world.report_npc_observed_location("yui", "residential"), "The fixture should begin with Yui physically at home.")
	runtime.advance_minutes(5)
	_expect(str(runtime.get_npc_snapshot("yui").get("location_id", "")) == "park", "Yui's schedule should have switched to the park by 07:05.")
	_expect(str(runtime.get_npc_snapshot("yui").get("presence", {}).get("location_id", "")) == "residential", "A scheduled park destination must not replace verified physical presence.")
	_expect(_count_action_events(world) == 0, "Rest must not commit while Yui is physically outside the park.")

	_expect(world.report_npc_observed_location("yui", "park"), "The fixture should report Yui physically at the park.")
	_expect(runtime.set_npc_need("yui", "energy", 0.9), "The fixture should restore Yui's energy for the rested-state rejection.")
	runtime.advance_minutes(5)
	_expect(_count_action_events(world) == 0, "Rest must not commit while Yui has sufficient energy.")

	_expect(runtime.set_npc_need("yui", "energy", 0.4), "The fixture should make Yui tired.")
	runtime.advance_minutes(5)
	var action_events := _count_action_events(world)
	_expect(action_events == 1, "The five-minute planner should commit one rest action after presence and energy preconditions pass.")
	var committed_event: Dictionary = {}
	for event in world.event_log.snapshot():
		if str(event.get("event_type", "")) == "npc.need.action.committed" and str(event.get("payload", {}).get("action_id", "")) == "rest_in_park":
			committed_event = event
	_expect(not committed_event.is_empty(), "A successful rest action must append its typed authoritative event.")
	_expect(str(committed_event.get("payload", {}).get("location_id", "")) == "park", "The committed rest event must preserve the validated park location.")
	var energy_after := float(runtime.get_npc_snapshot("yui").get("internal_state", {}).get("needs", {}).get("energy", -1.0))
	_expect(energy_after > 0.65 and energy_after <= 1.0, "Rest must recover Yui's energy without exceeding the [0, 1] range.")
	var memories: Array = runtime.get_npc_snapshot("yui").get("memories", [])
	var performed_found := false
	for memory in memories:
		if str(memory.get("source", "")) == "performed" and str(memory.get("details", {}).get("action_id", "")) == "rest_in_park":
			performed_found = true
	_expect(performed_found, "Yui must retain a personal performed memory of resting.")
	_expect(world.goal_agents["yui"].active_goals().is_empty(), "A committed rest action must complete Yui's park-break goal.")
	runtime.free()


func _count_action_events(world) -> int:
	var count := 0
	for event in world.event_log.snapshot():
		if str(event.get("event_type", "")) == "npc.need.action.committed":
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
