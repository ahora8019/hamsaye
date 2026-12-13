extends SceneTree

const RouteGraph = preload("res://scripts/world/location_route_graph.gd")
const LocationAdapter = preload("res://scripts/world/npc_location_adapter.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var graph = RouteGraph.new()
	var adapter = LocationAdapter.new()
	adapter.route_graph = graph

	var controller = CharacterBody3D.new()
	controller.set_script(load("res://scripts/world/npc_movement_controller.gd"))
	controller.route_graph = graph
	controller.position = graph.get_location_position("school")
	root.add_child(controller)

	var resolved: Dictionary = adapter.resolve_npc_destination(
		{
			"npc_id": "npc_mina",
			"activity_id": "walk",
			"location_id": "park"
		},
		"school"
	)
	_expect(controller.set_destination(resolved), "Controller should accept a valid resolved NPC destination.")
	var desired: Vector3 = controller.get_desired_velocity()
	_expect(desired.length() > 0.0, "Controller should produce movement velocity before arrival.")
	_expect(desired.z < 0.0, "School-to-park movement should head north along negative Z.")
	await physics_frame
	var facing: Vector3 = -controller.global_basis.z
	var desired_direction := desired.normalized()
	_expect(
		Vector2(facing.x, facing.z).dot(Vector2(desired_direction.x, desired_direction.z)) > 0.0,
		"NPC movement controller should turn its forward axis toward its current travel direction."
	)

	controller.position = graph.get_location_position("park")
	_expect(controller.get_desired_velocity() == Vector3.ZERO, "Controller should stop inside the destination arrival radius.")

	_expect(
		not controller.set_destination({"valid": false, "reason": "unknown_destination"}),
		"Controller must reject unresolved destinations."
	)
	_expect(
		controller.get_desired_velocity() == Vector3.ZERO,
		"Rejected destinations must clear any previous movement target."
	)

	if failures > 0:
		push_error("NPC movement controller tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC movement controller tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
