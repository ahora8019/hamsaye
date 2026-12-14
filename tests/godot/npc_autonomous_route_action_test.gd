extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for the autonomous route/action test.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await process_frame
	var slice := world.get_node_or_null("FirstSlice")
	var runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	var actor = slice.get_node_or_null("Npc_Mina") if slice != null else null
	_expect(runtime != null and actor != null, "FirstSlice must provide the shared runtime and Mina actor.")
	if runtime == null or actor == null:
		quit(1)
		return

	# Freeze wall-clock advancement so the route can be traversed independently
	# of the simulation clock. The authoritative clock is advanced explicitly.
	runtime.automatic_schedule = false
	var controller := actor.get_node_or_null("Body") as CharacterBody3D
	var route_graph = slice.get_node_or_null("LocationRouteGraph")
	_expect(controller != null and route_graph != null, "Mina must have a movement body and the authored route graph.")
	if controller == null or route_graph == null:
		quit(1)
		return

	var start_position := controller.global_position
	var yui = slice.get_node_or_null("Npc_Yui")
	var yui_body := yui.get_node_or_null("Body") as CharacterBody3D if yui != null else null
	_expect(yui_body != null, "Yui must have a scene body for spawn-separation validation.")
	if yui_body != null:
		_expect(controller.global_position.distance_to(yui_body.global_position) > 2.5, "NPC spawn positions must not overlap or block route waypoints.")
	_expect(
		str(runtime.get_npc_snapshot("mina").get("presence", {}).get("location_id", "")) == "school",
		"Mina must begin with verified physical presence at school."
	)
	var initial_action_count := _count_action_events(runtime)
	_expect(initial_action_count == 0, "The fresh FirstSlice must not contain a committed snack action.")

	runtime.advance_minutes(1)
	_expect(
		str(runtime.get_npc_snapshot("mina").get("location_id", "")) == "cafe",
		"The 07:01 schedule transition must set cafe as Mina's destination."
	)
	_expect(
		controller.waypoints.size() >= 2,
		"The school-to-cafe route must retain intermediate authored waypoints."
	)
	_expect(
		controller.global_position.distance_to(start_position) < 0.001,
		"Starting a route must not teleport Mina away from the school."
	)

	var reached_cafe := false
	for _frame in range(3000):
		await physics_frame
		var presence: Dictionary = runtime.get_npc_snapshot("mina").get("presence", {})
		if str(presence.get("location_id", "")) == "cafe":
			reached_cafe = true
			break

	_expect(reached_cafe, "Mina must physically walk from school through the route graph and reach cafe.")
	_expect(
		controller.global_position.distance_to(start_position) > 20.0,
		"Mina must cover real CharacterBody3D distance before cafe presence is accepted."
	)
	_expect(
		str(runtime.get_npc_snapshot("mina").get("presence", {}).get("location_id", "")) == "cafe",
		"Only the actor's physical-position report may establish cafe presence."
	)
	_expect(
		_count_action_events(runtime) == initial_action_count,
		"The snack action must not commit before the cafe arrival and next planner boundary."
	)

	# Minute 421 -> 425. This triggers the next planner boundary only after the
	# real route has completed and the actor has reported physical cafe presence.
	runtime.advance_minutes(4)
	_expect(
		_count_action_events(runtime) == initial_action_count + 1,
		"At minute 425, the planner must autonomously commit eat_snack after physical arrival."
	)
	var action_feedback = actor.get_node_or_null("ActionFeedback")
	_expect(
		action_feedback is Label3D and action_feedback.visible and action_feedback.text == "Eating",
		"The committed autonomous action must notify Mina's real scene actor."
	)

	var performed_memory_found := false
	for memory in runtime.call("get_npc_snapshot", "mina").get("memories", []):
		if str(memory.get("source", "")) == "performed":
			performed_memory_found = true
	_expect(performed_memory_found, "The committed action must create Mina's performed memory.")

	if failures > 0:
		push_error("NPC autonomous route/action tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC autonomous route/action tests passed.")
	quit(0)


func _count_action_events(runtime: Node) -> int:
	var count := 0
	var simulation_world = runtime.get("simulation_world")
	if simulation_world == null:
		return count
	for event in simulation_world.event_log.snapshot():
		if str(event.get("event_type", "")) == "npc.need.action.committed":
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
