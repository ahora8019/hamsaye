extends SceneTree

const EvidenceAgent = preload("res://scripts/simulation/npc_perception_evidence_agent.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_short_lived_hearing_evidence_contract()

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
		"sound_type": "footstep",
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
		_expect(str(clear_observations["footsteps-001"].get("sound_type", "")) == "footstep", "Hearing observations must preserve the sound category without interpreting it as a world fact.")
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


func _test_short_lived_hearing_evidence_contract() -> void:
	var agent = EvidenceAgent.new("observer")
	var evidence := {
		"sound_id": "sound_000001",
		"source_id": "mina",
		"sound_type": "footstep",
		"distance_m": 4.0,
		"received_loudness": 0.6,
		"occluded": false,
		"position": Vector3(4.0, 0.0, 2.0),
	}
	_expect(agent.observe_hearing(evidence, 10.0, 12.0), "A valid external hearing observation must enter the short-lived evidence buffer.")
	var snapshot: Array = agent.get_active_evidence(10.5)
	_expect(snapshot.size() == 1, "A fresh hearing observation must be available as active evidence.")
	if not snapshot.is_empty():
		_expect(snapshot[0].get("evidence_type") == "auditory_observation", "Stored data must be explicitly typed as an observation, not an authoritative world fact.")
		_expect(snapshot[0].get("source_id") == "mina", "Evidence must preserve the perceived source.")
	_expect(not agent.observe_hearing(evidence, 11.0, 12.0), "The same sound event must not be stored repeatedly on every perception refresh.")
	_expect(agent.get_active_evidence(21.999).size() == 1, "Evidence must remain active before expiry.")
	_expect(agent.get_active_evidence(22.0).is_empty(), "Evidence must expire at its exact expiry boundary.")

	var invalid_agent = EvidenceAgent.new("observer")
	var self_evidence := evidence.duplicate(true)
	self_evidence["source_id"] = "observer"
	_expect(not invalid_agent.observe_hearing(self_evidence, 1.0), "An NPC must not store its own sound as external evidence.")
	var malformed := evidence.duplicate(true)
	malformed["received_loudness"] = NAN
	_expect(not invalid_agent.observe_hearing(malformed, 1.0), "Non-finite signal strength must be rejected.")
	malformed = evidence.duplicate(true)
	malformed["position"] = Vector3(INF, 0.0, 0.0)
	_expect(not invalid_agent.observe_hearing(malformed, 1.0), "Non-finite evidence positions must be rejected.")
	_expect(invalid_agent.get_active_evidence(1.0).is_empty(), "Rejected evidence must not mutate the buffer.")

	var copy_agent = EvidenceAgent.new("observer")
	copy_agent.observe_hearing(evidence, 0.0)
	var copied: Array = copy_agent.get_active_evidence(0.1)
	copied[0]["source_id"] = "tampered"
	_expect(copy_agent.get_active_evidence(0.1)[0].get("source_id") == "mina", "Returned evidence snapshots must be isolated copies.")

	var bounded_agent = EvidenceAgent.new("observer")
	for index in range(70):
		var item: Dictionary = evidence.duplicate(true)
		item["sound_id"] = "sound_%06d" % (index + 1)
		bounded_agent.observe_hearing(item, float(index), 60.0)
	var bounded: Array = bounded_agent.get_active_evidence(70.0)
	_expect(bounded.size() == 64, "The short-lived evidence buffer must remain bounded.")
	_expect(bounded[0].get("sound_id") == "sound_000007", "Evidence overflow must evict the oldest entries deterministically.")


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
