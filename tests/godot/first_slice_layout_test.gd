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
