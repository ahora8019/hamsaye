extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for NavigationAgent3D integration.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await process_frame
	var slice := world.get_node_or_null("FirstSlice")
	var runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	var actor = slice.get_node_or_null("Npc_Mina") if slice != null else null
	var region := world.get_node_or_null("NpcNavigationRegion") as NavigationRegion3D
	_expect(runtime != null and actor != null, "FirstSlice must provide the shared Runtime and Mina actor.")
	_expect(region != null, "The world root must provide a NavigationRegion3D built from the live first-slice collision geometry.")
	if runtime == null or actor == null or region == null:
		quit(1)
		return

	# Disable wall-clock ticks before any scene-level assertions. A script error
	# in this acceptance test must not leave the live simulation advancing.
	runtime.automatic_schedule = false
	var navigation_ready := false
	for _frame in range(600):
		await physics_frame
		if bool(region.get("is_navigation_ready")):
			navigation_ready = true
			break
	_expect(navigation_ready, "The runtime-baked navigation region must finish and synchronize before NPC path requests.")
	if not navigation_ready:
		quit(1)
		return
	_expect(region.navigation_mesh != null and region.navigation_mesh.get_polygon_count() > 0, "The navigation bake must produce traversable polygons.")
	var region_map := region.get_navigation_map()
	var region_iteration := NavigationServer3D.map_get_iteration_id(region_map) if region_map.is_valid() else -1
	print("NAV_DIAG region_polygons=%d region_map_valid=%s region_iteration=%d" % [region.navigation_mesh.get_polygon_count(), str(region_map.is_valid()), region_iteration])

	var controller := actor.get_node_or_null("Body") as CharacterBody3D
	_expect(controller != null, "Mina must have a CharacterBody3D movement controller.")
	if controller == null:
		quit(1)
		return
	_expect(controller.has_method("is_using_navigation_agent") and bool(controller.call("is_using_navigation_agent")), "The live NPC must use NavigationAgent3D rather than the waypoint-only fallback.")

	# Godot's NavigationAgent3D steers its immediate parent actor. Keep it
	# directly below CharacterBody3D; the body's origin must be at the floor,
	# while its centered capsule and visual mesh are offset upward.
	_expect(is_equal_approx(controller.global_position.y, 0.0), "NPC CharacterBody3D origin must align with the walkable ground plane.")
	var body_shape := controller.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_expect(body_shape != null, "NPC body must expose its capsule collision shape.")
	if body_shape != null:
		_expect(is_equal_approx(body_shape.position.y, 0.9), "The centered capsule must be offset above the ground-level body origin.")
	var nav_agent := controller.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	_expect(nav_agent != null, "NavigationAgent3D must be a direct child of the CharacterBody3D it steers.")
	if nav_agent == null:
		quit(1)
		return
	var agent_map := nav_agent.get_navigation_map()
	var agent_iteration := NavigationServer3D.map_get_iteration_id(agent_map) if agent_map.is_valid() else -1
	_expect(agent_map == region_map, "The NavigationAgent3D must query the same world navigation map as the baked region.")
	_expect(agent_iteration > 0, "The NavigationAgent3D navigation map must be synchronized before destination assignment.")
	print("NAV_DIAG agent_map_valid=%s agent_iteration=%d controller_pos=%s agent_parent=%s path_index=%d path=%s" % [str(agent_map.is_valid()), agent_iteration, str(controller.global_position), str(nav_agent.get_parent().get_path()), nav_agent.get_current_navigation_path_index(), str(nav_agent.get_current_navigation_path())])
	var start_position := controller.global_position
	runtime.advance_minutes(1)
	_expect(str(runtime.get_npc_snapshot("mina").get("location_id", "")) == "cafe", "Mina's 07:01 schedule transition must request the cafe destination.")

	var reached_cafe := false
	# The authored school -> residential -> cafe route spans multiple anchors.
	# Give the CharacterBody3D enough physics frames to traverse the whole route.
	for _frame in range(3000):
		await physics_frame
		var presence: Dictionary = runtime.get_npc_snapshot("mina").get("presence", {})
		if str(presence.get("location_id", "")) == "cafe":
			reached_cafe = true
			break
	_expect(reached_cafe, "NavigationAgent3D must move Mina through the baked navigation mesh to physical cafe presence.")
	print("NAV_DIAG final_pos=%s distance=%.3f index=%d pending=%s active=%s failed=%s reason=%s arrived=%s target=%s path_points=%d path_index=%d next=%s desired=%s finished=%s reachable=%s velocity=%s floor=%s collisions=%d" % [str(controller.global_position), controller.global_position.distance_to(start_position), int(controller.get("waypoint_index")), str(controller.get("_navigation_pending")), str(controller.get("_navigation_active")), str(controller.get("navigation_failed")), str(controller.get("navigation_failure_reason")), str(controller.get("navigation_arrived")), str(nav_agent.target_position), nav_agent.get_current_navigation_path().size(), nav_agent.get_current_navigation_path_index(), str(controller.get("last_navigation_next_position")), str(controller.get("last_navigation_desired_velocity")), str(nav_agent.is_navigation_finished()), str(nav_agent.is_target_reachable()), str(controller.velocity), str(controller.is_on_floor()), controller.get_slide_collision_count()])
	_expect(controller.global_position.distance_to(start_position) > 1.0, "The NavigationAgent3D route must produce real CharacterBody3D movement before timeout.")
	_expect(not bool(controller.get("navigation_failed")), "The tested school-to-cafe navigation path must not report a failure.")

	if failures > 0:
		push_error("NPC NavigationAgent3D integration tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC NavigationAgent3D integration tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
