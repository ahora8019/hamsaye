extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load before checking the first slice.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	var slice := world.get_node_or_null("FirstSlice")
	_expect(slice != null, "Main scene must include the generated FirstSlice layout.")
	if slice != null:
		for required in [
			"School",
			"ResidentialBlock",
			"ShoppingCafeStreet",
			"GreenWedge",
			"PedestrianLoop",
			"WaterwayReserve",
			"OuterGreenHills"
		]:
			_expect(slice.get_node_or_null(required) != null, "FirstSlice is missing required layout element: " + required)

	if slice != null:
		var runtime = slice.get_node_or_null("NpcSimulationRuntime")
		_expect(runtime != null, "FirstSlice must include the shared NPC simulation runtime.")
		if runtime != null:
			var mina_goals: Array = runtime.get("simulation_world").goal_agents["mina"].active_goals()
			var has_snack_goal := false
			for goal in mina_goals:
				if str(goal.get("action", "")) == "eat_snack":
					has_snack_goal = true
			_expect(has_snack_goal, "Mina must start with her authored snack goal in the live first slice.")
			var mina_goal: Dictionary = mina_goals[0] if not mina_goals.is_empty() else {}
			_expect(str(mina_goal.get("preferred_activity", "")) == "visit_cafe", "Mina's lunch goal must be tied to her cafe schedule activity.")
			var yui_goals: Array = runtime.get("simulation_world").goal_agents["yui"].active_goals()
			var has_park_break := false
			for goal in yui_goals:
				if str(goal.get("goal_id", "")) == "quiet_park_break":
					has_park_break = true
			_expect(has_park_break, "Yui must have an authored park-rest goal in the live first slice.")
			runtime.automatic_schedule = false
			runtime.advance_minutes(2)
			var yui_schedule: Dictionary = runtime.get_npc_snapshot("yui")
			_expect(str(yui_schedule.get("activity_id", "")) == "morning_at_park", "Yui's active schedule must transition from home to the park at 07:02.")
			runtime.evaluate_npc_planners()
			var yui_suggestion: Dictionary = runtime.get_npc_planner_suggestion("yui")
			_expect(str(yui_suggestion.get("source_id", "")) == "quiet_park_break", "The live schedule activity must feed Yui's goal ranking and produce the park-rest suggestion.")
			_expect(str(yui_suggestion.get("action", "")) == "rest_in_park", "Yui's schedule-matched goal must select its authored behavior option.")
			var committed_action_count := 0
			for event in runtime.get("simulation_world").event_log.snapshot():
				if str(event.get("event_type", "")) == "npc.need.action.committed":
					committed_action_count += 1
			_expect(committed_action_count == 0, "A schedule-matched goal remains advisory until an authoritative action handler exists.")

	if failures > 0:
		push_error("Hamsaye first-slice layout tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye first-slice layout tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
