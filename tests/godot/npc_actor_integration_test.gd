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
	var runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	var actor = slice.get_node_or_null("Npc_Mina") if slice != null else null
	_expect(actor != null, "FirstSlice must instantiate the scheduled NPC actor.")
	_expect(runtime != null, "FirstSlice must provide the shared simulation runtime.")
	if actor == null or runtime == null:
		quit(1)
		return

	var controller := actor.get_node_or_null("Body") as CharacterBody3D
	_expect(controller is CharacterBody3D, "NPC actor must contain a CharacterBody3D movement controller.")
	if controller == null:
		quit(1)
		return

	_expect(actor.has_method("notify_action_committed"), "NPC actors must expose a visual response hook for committed actions.")
	if actor.has_method("notify_action_committed"):
		_expect(bool(actor.call("notify_action_committed", "eat_snack")), "The snack action should trigger an actor presentation response.")
		var feedback = actor.get_node_or_null("ActionFeedback")
		_expect(feedback is Label3D and feedback.visible and feedback.text == "Eating", "A committed snack action should display a temporary Eating label.")
		_expect(bool(actor.call("notify_action_committed", "rest_in_park")), "The park-rest action should trigger an actor presentation response.")
		_expect(feedback is Label3D and feedback.visible and feedback.text == "Resting", "A committed park-rest action should display a temporary Resting label.")

	var start_position: Vector3 = controller.global_position
	var events: Array = runtime.advance_minutes(1)
	_expect(runtime.get_npc_snapshot("mina").get("location_id") == "cafe", "The 07:01 schedule transition must resolve the cafe destination.")
	_expect(_has_cafe_transition(events), "The shared runtime must publish Mina's cafe transition.")
	var navigation_request_accepted := bool(controller.get("_navigation_active")) or bool(controller.get("_navigation_pending"))
	_expect(navigation_request_accepted, "A valid shared schedule transition must be accepted by the NavigationAgent.")
	for _frame in range(30):
		await physics_frame
	_expect(controller.global_position.distance_to(start_position) > 0.05, "NPC CharacterBody3D must physically move after the shared schedule changes.")

	# Move across a known distance with movement velocity to exercise the actor-level
	# sound producer without relying on a particular frame rate or route duration.
	controller.global_position += Vector3(0.0, 0.0, 1.5)
	controller.velocity = Vector3(0.0, 0.0, 2.4)
	actor.call("_physics_process", 0.3)
	var sound_events: Array = runtime.call("get_active_sound_events")
	_expect(_has_footstep_sound(sound_events, "mina"), "NPC locomotion must publish a transient footstep sound event.")

	# A second NPC must be able to hear the emitted event, while the observation
	# remains transient and does not become an authoritative memory by itself.
	var listener = slice.get_node_or_null("Npc_Yui")
	var listener_body := listener.get_node_or_null("Body") as CharacterBody3D if listener != null else null
	_expect(listener_body != null, "A second NPC actor must be available as a hearing listener.")
	if listener_body != null:
		controller.global_position = Vector3(45.0, 0.0, 45.0)
		listener_body.global_position = Vector3(45.0, 0.0, 51.0)
		var sound_event: Dictionary = runtime.call(
			"publish_sound_event", "mina", controller.global_position, 0.8, "voice", 1.0
		)
		_expect(not sound_event.is_empty(), "Runtime must accept a valid transient sound event.")
		var memory_count_before: int = runtime.get_npc_snapshot("yui").get("memories", []).size()
		listener.call("_refresh_perception")
		var hearing_snapshot: Dictionary = listener.get("current_hearing")
		_expect(
			hearing_snapshot.get("heard_sound_ids", []).has(sound_event.get("sound_id", "")),
			"A nearby NPC must receive the sound through its actor-level hearing refresh."
		)
		var memory_count_after: int = runtime.get_npc_snapshot("yui").get("memories", []).size()
		_expect(
			memory_count_after == memory_count_before,
			"Hearing alone must not write an authoritative NPC memory."
		)
		var heard_evidence: Array = runtime.call("get_recent_heard_evidence", "yui")
		_expect(heard_evidence.size() == 1, "The runtime must retain one deduplicated short-lived hearing observation for Yui.")
		if not heard_evidence.is_empty():
			_expect(heard_evidence[0].get("evidence_type") == "auditory_observation", "Runtime evidence must remain explicitly observational.")
			_expect(heard_evidence[0].get("source_id") == "mina", "Runtime evidence must preserve the perceived source id.")

	# Exercise the real scene Actor -> verified presence -> five-minute
	# planner -> authoritative World commit -> visual feedback chain.
	var route_graph = slice.get_node_or_null("LocationRouteGraph")
	controller.global_position = route_graph.call("get_location_position", "cafe")
	actor.call("_refresh_presence_from_physical_position")
	var action_events_before := 0
	for event in runtime.get("simulation_world").event_log.snapshot():
		if str(event.get("event_type", "")) == "npc.need.action.committed":
			action_events_before += 1
	runtime.advance_minutes(3)
	var action_events_before_boundary := 0
	for event in runtime.get("simulation_world").event_log.snapshot():
		if str(event.get("event_type", "")) == "npc.need.action.committed":
			action_events_before_boundary += 1
	_expect(action_events_before_boundary == action_events_before, "Automatic action execution must wait for the next five-minute planner boundary.")
	runtime.advance_minutes(1)
	var action_events_after := 0
	for event in runtime.get("simulation_world").event_log.snapshot():
		if str(event.get("event_type", "")) == "npc.need.action.committed":
			action_events_after += 1
	_expect(action_events_after == action_events_before + 1, "The scene NPC should autonomously commit its snack action at the planner boundary.")
	var action_feedback = actor.get_node_or_null("ActionFeedback")
	_expect(action_feedback is Label3D and action_feedback.visible and action_feedback.text == "Eating", "The autonomous action should notify the real actor and show its response.")
	var performed_memory_found := false
	for memory in runtime.call("get_npc_snapshot", "mina").get("memories", []):
		if str(memory.get("source", "")) == "performed":
			performed_memory_found = true
	_expect(performed_memory_found, "The real actor's committed action should create a performed memory.")

	if failures > 0:
		push_error("NPC actor integration tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC actor integration tests passed.")
	quit(0)


func _has_footstep_sound(events: Array, source_id: String) -> bool:
	for event in events:
		if str(event.get("source_id", "")) == source_id and str(event.get("sound_type", "")) == "footstep":
			return true
	return false


func _has_cafe_transition(events: Array) -> bool:
	for event in events:
		if str(event.get("npc_id", "")) == "mina" and str(event.get("activity_id", "")) == "visit_cafe":
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
