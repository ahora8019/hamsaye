extends SceneTree

const SimulationWorld = preload("res://scripts/simulation/simulation_world.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for NPC destination integration.")
	if packed == null:
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	var first_slice := scene.get_node_or_null("FirstSlice")
	var adapter = first_slice.get_node_or_null("NpcLocationAdapter") if first_slice != null else null
	_expect(adapter != null, "FirstSlice must expose its NPC location adapter.")
	if adapter == null:
		quit(1)
		return

	var world = SimulationWorld.new([
		{
			"npc_id": "npc_mina",
			"schedule": [
				{"activity_id": "morning_walk", "location_id": "park", "start_minute": 400, "end_minute": 500}
			]
		}
	], 1, 420)
	var npc_state: Dictionary = world.snapshot()["npcs"][0]
	var destination: Dictionary = adapter.resolve_npc_destination(npc_state, "school")
	_expect(destination.get("valid", false), "Scheduled NPC destination should resolve.")
	_expect(destination.get("npc_id") == "npc_mina", "Resolved destination should retain NPC identity.")
	_expect(destination.get("activity_id") == "morning_walk", "Resolved destination should retain activity identity.")
	_expect(destination.get("location_id") == "park", "Resolved destination should retain destination ID.")
	_expect(destination.get("target_position") == Vector3(18.0, 0.0, -25.0), "Park destination should use the route graph's world anchor.")
	_expect(destination.get("route") == ["school", "park"], "Adapter should return a route from the NPC's current location.")

	var unresolved: Dictionary = adapter.resolve_npc_destination(
		{"npc_id": "npc_mina", "activity_id": "idle", "location_id": ""},
		"school"
	)
	_expect(not unresolved.get("valid", true), "An NPC with no scheduled destination must not receive a target.")

	var unknown: Dictionary = adapter.resolve_npc_destination(
		{"npc_id": "npc_mina", "activity_id": "walk", "location_id": "unknown_place"},
		"school"
	)
	_expect(not unknown.get("valid", true), "Unknown schedule locations must not resolve.")

	if failures > 0:
		push_error("NPC location adapter tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC location adapter tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
