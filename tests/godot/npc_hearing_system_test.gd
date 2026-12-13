extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for NPC hearing tests.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await physics_frame
	var slice := world.get_node_or_null("FirstSlice")
	var perception = slice.get_node_or_null("NpcPerceptionSystem") if slice != null else null
	_expect(perception != null, "FirstSlice must expose the shared perception system.")
	if perception == null:
		quit(1)
		return

	var observer := _make_actor("observer", Vector3(45.0, 0.0, 45.0))
	var source := _make_actor("source", Vector3(45.0, 0.0, 51.0))
	slice.add_child(observer)
	slice.add_child(source)
	await physics_frame

	_expect(perception.has_method("scan_hearing"), "Perception system must expose an independent scan_hearing contract.")
	if not perception.has_method("scan_hearing"):
		quit(1)
		return

	var event := {
		"sound_id": "footsteps-001",
		"source_id": "source",
		"position": Vector3(45.0, 0.0, 51.0),
		"loudness": 0.8,
	}
	var clear_result: Dictionary = perception.call(
		"scan_hearing", "observer", observer.get_node("Body"), [event], 0.1, 30.0
	)
	_expect(
		clear_result.get("heard_sound_ids", []) == ["footsteps-001"],
		"A nearby audible sound must be detected."
	)
	var self_event := event.duplicate()
	self_event["sound_id"] = "self-footstep-001"
	self_event["source_id"] = "observer"
	var self_filtered: Dictionary = perception.call(
		"scan_hearing", "observer", observer.get_node("Body"), [event, self_event], 0.1, 30.0
	)
	_expect(
		self_filtered.get("heard_sound_ids", []) == ["footsteps-001"],
		"An NPC must not hear its own emitted sound as an external observation."
	)
	var clear_observations: Dictionary = clear_result.get("observations", {})
	_expect(
		clear_observations.has("footsteps-001"),
		"Heard sounds must include an observation record."
	)
	if clear_observations.has("footsteps-001"):
		_expect(
			float(clear_observations["footsteps-001"].get("distance_m", -1.0)) > 5.9,
			"Hearing observations must report source distance."
		)
		_expect(
			float(clear_observations["footsteps-001"].get("received_loudness", 0.0)) > 0.1,
			"Hearing observations must report received loudness after attenuation."
		)

	var quiet_event := event.duplicate()
	quiet_event["sound_id"] = "quiet-001"
	quiet_event["loudness"] = 0.001
	var quiet_result: Dictionary = perception.call(
		"scan_hearing", "observer", observer.get_node("Body"), [quiet_event], 0.1, 30.0
	)
	_expect(
		quiet_result.get("heard_sound_ids", []).is_empty(),
		"A sound below the hearing threshold must not be detected."
	)

	var distant_event := event.duplicate()
	distant_event["sound_id"] = "distant-001"
	distant_event["position"] = Vector3(45.0, 0.0, 90.0)
	var distant_result: Dictionary = perception.call(
		"scan_hearing", "observer", observer.get_node("Body"), [distant_event], 0.1, 30.0
	)
	_expect(
		distant_result.get("heard_sound_ids", []).is_empty(),
		"A sound beyond the configured hearing range must not be detected."
	)

	var wall := StaticBody3D.new()
	wall.position = Vector3(45.0, 1.4, 48.0)
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(3.0, 3.0, 0.4)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	slice.add_child(wall)
	await physics_frame

	var attenuated_result: Dictionary = perception.call(
		"scan_hearing", "observer", observer.get_node("Body"), [event], 0.1, 30.0
	)
	_expect(
		attenuated_result.get("heard_sound_ids", []) == ["footsteps-001"],
		"A loud sound may remain audible through an obstacle when its attenuated level exceeds threshold."
	)
	var attenuated_observations: Dictionary = attenuated_result.get("observations", {})
	if attenuated_observations.has("footsteps-001"):
		_expect(
			float(attenuated_observations["footsteps-001"].get("received_loudness", 1.0))
				< float(clear_observations["footsteps-001"].get("received_loudness", 0.0)),
				"An acoustic obstacle must reduce received loudness."
		)

	var invalid_event := event.duplicate()
	invalid_event["sound_id"] = "invalid-001"
	invalid_event["loudness"] = -1.0
	var invalid_result: Dictionary = perception.call(
		"scan_hearing", "observer", observer.get_node("Body"), [invalid_event], 0.1, 30.0
	)
	_expect(
		invalid_result.get("heard_sound_ids", []).is_empty(),
		"Malformed sound events must fail closed."
	)

	if failures > 0:
		push_error("NPC hearing system tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC hearing system tests passed.")
	quit(0)


func _make_actor(actor_id: String, position: Vector3) -> Node3D:
	var actor := Node3D.new()
	actor.name = "Test_" + actor_id
	actor.set_script(load("res://tests/godot/support/perception_test_actor.gd"))
	actor.set("npc_id", actor_id)
	var body := CharacterBody3D.new()
	body.name = "Body"
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	collision.shape = capsule
	body.add_child(collision)
	actor.add_child(body)
	actor.position = position
	return actor


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
