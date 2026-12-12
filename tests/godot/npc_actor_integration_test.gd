extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for NPC scene integration.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await process_frame
	var slice := world.get_node_or_null("FirstSlice")
	var actor := slice.get_node_or_null("Npc_Mina") if slice != null else null
	_expect(actor != null, "FirstSlice must instantiate the scheduled NPC actor.")
	if actor == null:
		quit(1)
		return

	_expect(actor.has_method("advance_schedule_minutes"), "NPC actor must expose deterministic schedule advancement.")
	var controller := actor.get_node_or_null("Body")
	_expect(controller is CharacterBody3D, "NPC actor must contain a CharacterBody3D movement controller.")
	if controller == null:
		quit(1)
		return

	var start_position: Vector3 = controller.global_position
	var transition: Dictionary = actor.advance_schedule_minutes(1)
	_expect(transition.get("location_id") == "cafe", "The 07:01 schedule transition must resolve the cafe destination.")
	_expect(controller.get_desired_velocity().length() > 0.0, "A valid schedule transition must produce movement.")
	for _frame in range(30):
		await physics_frame
	_expect(controller.global_position.distance_to(start_position) > 0.05, "NPC CharacterBody3D must physically move in the world after its schedule changes.")

	if failures > 0:
		push_error("NPC actor integration tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC actor integration tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
