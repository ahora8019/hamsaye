extends SceneTree

const PerceptionSystem = preload("res://scripts/world/npc_perception_system.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for NPC perception tests.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await physics_frame
	var slice := world.get_node_or_null("FirstSlice")
	var perception = slice.get_node_or_null("NpcPerceptionSystem") if slice != null else null
	_expect(perception != null, "FirstSlice must expose one shared NPC perception system.")
	if perception == null:
		quit(1)
		return

	var observer := _make_actor("observer", Vector3(45.0, 0.0, 45.0))
	var nearby := _make_actor("nearby", Vector3(45.0, 0.0, 51.0))
	var distant := _make_actor("distant", Vector3(45.0, 0.0, 70.0))
	slice.add_child(observer)
	slice.add_child(nearby)
	slice.add_child(distant)
	await physics_frame

	var result: Dictionary = perception.scan("observer", observer.get_node("Body"), [distant, nearby], 12.0)
	_expect(result.get("visible_npc_ids", []) == ["nearby"], "Perception must detect an in-range NPC and exclude an NPC beyond the configured range.")
	var observations: Dictionary = result.get("observations", {})
	_expect(observations.has("nearby"), "A visible NPC must have an observation record.")
	if observations.has("nearby"):
		_expect(bool(observations["nearby"].get("line_of_sight", false)), "Visible observations must carry explicit line-of-sight evidence.")
	if observations.has("nearby"):
		_expect(is_equal_approx(float(observations["nearby"].get("distance_m", -1.0)), 6.0), "Observation must report horizontal world distance in metres.")

	var occluder := StaticBody3D.new()
	occluder.position = Vector3(45.0, 1.4, 48.0)
	var occluder_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 0.4)
	occluder_shape.shape = box
	occluder.add_child(occluder_shape)
	slice.add_child(occluder)
	await physics_frame

	var blocked: Dictionary = perception.scan("observer", observer.get_node("Body"), [nearby], 12.0)
	_expect(blocked.get("visible_npc_ids", []).is_empty(), "A solid physics obstacle between NPCs must block visual perception.")

	occluder.queue_free()
	await physics_frame
	var visible_again: Dictionary = perception.scan("observer", observer.get_node("Body"), [nearby], 12.0)
	_expect(visible_again.get("visible_npc_ids", []) == ["nearby"], "Removing the occluder must restore line-of-sight perception.")


	var forward := _make_actor("forward", Vector3(45.0, 0.0, 39.0))
	var behind := _make_actor("behind", Vector3(45.0, 0.0, 51.0))
	var side := _make_actor("side", Vector3(51.0, 0.0, 45.0))
	slice.add_child(forward)
	slice.add_child(behind)
	slice.add_child(side)
	await physics_frame
	var observer_body := observer.get_node("Body") as Node3D
	observer_body.look_at(observer_body.global_position + Vector3.FORWARD, Vector3.UP)
	_expect(
		perception.has_method("scan_directional"),
		"Perception system must expose a directional scan contract."
	)
	if perception.has_method("scan_directional"):
		var directional: Dictionary = perception.call(
			"scan_directional", "observer", observer_body, [side, behind, forward], 12.0, 90.0
		)
		_expect(
			directional.get("visible_npc_ids", []) == ["forward"],
			"A 90-degree field of view must detect an NPC in front and reject side and rear NPCs."
		)
		var zero_fov: Dictionary = perception.call(
			"scan_directional", "observer", observer_body, [forward], 12.0, 0.0
		)
		_expect(zero_fov.get("visible_npc_ids", []).is_empty(), "A zero-degree field of view must fail closed.")
		var oversized_fov: Dictionary = perception.call(
			"scan_directional", "observer", observer_body, [forward], 12.0, 361.0
		)
		_expect(oversized_fov.get("visible_npc_ids", []).is_empty(), "A field of view above 360 degrees must fail closed.")

	var invalid_range: Dictionary = perception.scan("observer", observer.get_node("Body"), [nearby], -1.0)
	_expect(invalid_range.get("visible_npc_ids", []).is_empty(), "Invalid perception ranges must fail closed.")

	var mina = slice.get_node("Npc_Mina")
	var yui = slice.get_node("Npc_Yui")
	var mina_body := mina.get_node("Body") as CharacterBody3D
	var yui_body := yui.get_node("Body") as CharacterBody3D
	mina_body.global_position = Vector3(20.0, 0.9, 45.0)
	yui_body.global_position = Vector3(26.0, 0.9, 45.0)
	mina_body.rotation.y = -PI * 0.5
	yui_body.rotation.y = PI * 0.5
	for _frame in range(20):
		await physics_frame
	_expect(
		mina.current_perception.get("visible_npc_ids", []).has("yui"),
		"Mina's actor must refresh its own nearby-NPC awareness."
	)
	_expect(
		yui.current_perception.get("visible_npc_ids", []).has("mina"),
		"Yui's actor must independently refresh its own nearby-NPC awareness."
	)

	if failures > 0:
		push_error("NPC perception system tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC perception system tests passed.")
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
