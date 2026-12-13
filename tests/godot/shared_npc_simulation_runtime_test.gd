extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for shared NPC simulation integration.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await process_frame
	var slice := world.get_node_or_null("FirstSlice")
	var runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	var mina = slice.get_node_or_null("Npc_Mina") if slice != null else null
	var yui = slice.get_node_or_null("Npc_Yui") if slice != null else null

	_expect(runtime != null, "FirstSlice must own one shared NPC simulation runtime.")
	_expect(mina != null and yui != null, "FirstSlice must instantiate both scheduled NPC actors.")
	if runtime == null or mina == null or yui == null:
		quit(1)
		return

	_expect(mina.simulation_runtime == runtime, "Mina must consume the shared runtime.")
	_expect(yui.simulation_runtime == runtime, "Yui must consume the same shared runtime.")
	_expect(runtime.get("simulation_world").snapshot().get("npcs", []).size() == 2, "The shared SimulationWorld must own both NPCs.")
	_expect(runtime.get_npc_snapshot("mina") == runtime.get("simulation_world").snapshot_npc("mina"), "Runtime per-NPC snapshots must match the world's direct per-NPC API.")

	var mina_body := mina.get_node("Body") as CharacterBody3D
	var yui_body := yui.get_node("Body") as CharacterBody3D
	var mina_start := mina_body.global_position
	var yui_start := yui_body.global_position

	var first_events: Array = runtime.advance_minutes(1)
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}).get("status") == "in_transit", "A schedule change must mark the NPC in transit until its body reaches the destination.")
	_expect(not runtime.report_npc_observed_location("mina", "not_a_real_location"), "Runtime must reject location IDs that are not in the authored route graph.")
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}).get("status") == "in_transit", "Rejected location reports must not alter verified presence.")
	_expect(runtime.get_npc_snapshot("mina").get("location_id") == "cafe", "Mina must transition to the cafe at 07:01.")
	_expect(runtime.get_npc_snapshot("yui").get("location_id") == "residential", "Yui must retain her own residential schedule at 07:01.")
	_expect(_has_transition(first_events, "mina", "visit_cafe"), "The central runtime must emit Mina's transition.")
	_expect(not _has_npc_transition(first_events, "yui"), "The central runtime must not invent a Yui transition.")

	var second_events: Array = runtime.advance_minutes(1)
	_expect(runtime.get_npc_snapshot("yui").get("location_id") == "park", "Yui must transition independently to the park at 07:02.")
	_expect(_has_transition(second_events, "yui", "morning_at_park"), "The central runtime must emit Yui's transition.")
	_expect(mina.simulation_runtime == yui.simulation_runtime, "Advancing one NPC must not split the shared simulation owner.")

	for _frame in range(30):
		await physics_frame
	_expect(mina_body.global_position.distance_to(mina_start) > 0.05, "Mina's actor must move after the shared schedule dispatch.")
	var route_graph = slice.get_node("LocationRouteGraph")
	mina_body.global_position = route_graph.get_location_position("cafe") + Vector3(0.0, 0.9, 0.0)
	await physics_frame
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}) == {"status": "observed_at_location", "location_id": "cafe"}, "The actor must report physical arrival after entering the cafe district.")
	mina_body.global_position = Vector3(17.0, 0.9, 8.0)
	await physics_frame
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}) == {"status": "observed_at_location", "location_id": "cafe"}, "The actor must remain present inside the cafe district away from its route anchor.")
	mina_body.global_position = Vector3(0.0, 0.9, 25.0)
	await physics_frame
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}) == {"status": "in_transit", "location_id": ""}, "The actor must become unlocated after leaving every authored district.")
	_expect(yui_body.global_position.distance_to(yui_start) > 0.05, "Yui's actor must move after the shared schedule dispatch.")

	mina_body.global_position = route_graph.get_location_position("cafe") + Vector3(0.0, 0.9, 0.0)
	await physics_frame
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}).get("status") == "observed_at_location", "Mina must be physically present before actor removal is tested.")
	runtime.unregister_actor("mina")
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}).get("status") == "in_transit", "Unregistering an actor must clear its last verified physical location.")
	_expect(runtime.get("simulation_world").record_social_encounter(["mina", "yui"], 1.0).is_empty(), "An unregistered actor must not retain stale presence that can authorize a social event.")
	_expect(runtime.register_actor(mina), "A previously unregistered actor should be registerable again.")
	_expect(runtime.get_npc_snapshot("mina").get("presence", {}).get("status") == "observed_at_location", "Re-registering an actor at its current physical location must restore verified presence.")

	# Dialogue context must obey the same physical proximity boundary as an
	# interaction; sharing a district alone is not enough to start a conversation.
	var shared_position := mina_body.global_position
	yui_body.global_position = shared_position + Vector3(1.0, 0.0, 0.0)
	_expect(runtime.report_npc_observed_location("mina", "cafe"), "Mina's test presence should remain at the cafe.")
	_expect(runtime.report_npc_observed_location("yui", "cafe"), "Yui's test presence should be set to the same authored cafe district.")
	var nearby_context: Dictionary = runtime.build_dialogue_context("mina", "yui", "greeting")
	_expect(not nearby_context.is_empty(), "Nearby co-present NPCs should receive a dialogue context.")

	var started: Dictionary = runtime.begin_conversation("mina", "yui", "greeting")
	_expect(started.get("started", false), "An accepted in-range social interaction should start a conversation session.")
	var session_id := str(started.get("session", {}).get("session_id", ""))
	_expect(not session_id.is_empty(), "A started conversation must expose its session ID.")
	var world_event_log = runtime.get("simulation_world").get("event_log")
	var completed_events_before := _count_event_type(world_event_log.snapshot(), "npc.social.conversation.completed")
	if not session_id.is_empty():
		_expect(runtime.submit_conversation_response(session_id, "yui", "answer").get("accepted", false), "The target must be able to answer the opening.")
		_expect(runtime.submit_conversation_response(session_id, "mina", "ask_back").get("accepted", false), "The initiator must be able to take the second turn.")
		_expect(_count_event_type(world_event_log.snapshot(), "npc.social.conversation.completed") == completed_events_before, "Taking turns must not commit a completed-conversation world event.")
		_expect(not _has_memory_event_type(runtime.get_npc_snapshot("mina").get("memories", []), "npc.social.conversation.completed"), "An active conversation must not become a long-term memory.")
		var completed: Dictionary = runtime.complete_conversation(session_id, "shared_cafe_chat")
		var conversation_event: Dictionary = completed.get("event", {})
		_expect(conversation_event.get("event_type") == "npc.social.conversation.completed", "Only explicit completion after both turns should commit the completed-conversation event.")
		_expect(_count_event_type(world_event_log.snapshot(), "npc.social.conversation.completed") == completed_events_before + 1, "Explicit completion should commit exactly one completed-conversation event.")
		_expect(runtime.get_conversation_session(session_id).get("status") == "completed", "The runtime session should close as completed after the world event commits.")
		_expect(_has_memory_event(runtime.get_npc_snapshot("mina").get("memories", []), str(conversation_event.get("event_id", ""))), "The initiator should receive their own completed-conversation memory.")
		_expect(_has_memory_event(runtime.get_npc_snapshot("yui").get("memories", []), str(conversation_event.get("event_id", ""))), "The target should receive their own completed-conversation memory.")
	yui_body.global_position = shared_position + Vector3(10.0, 0.0, 0.0)
	_expect(runtime.report_npc_observed_location("yui", "cafe"), "The far-away test actor should remain in the same authored district.")
	_expect(runtime.build_dialogue_context("mina", "yui", "greeting").is_empty(), "NPCs in the same district but outside interaction range must not receive a dialogue context.")

	if failures > 0:
		push_error("Shared NPC simulation runtime tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye shared NPC simulation runtime tests passed.")
	quit(0)


func _has_transition(events: Array, npc_id: String, activity_id: String) -> bool:
	for event in events:
		if str(event.get("npc_id", "")) == npc_id and str(event.get("activity_id", "")) == activity_id:
			return true
	return false


func _has_npc_transition(events: Array, npc_id: String) -> bool:
	for event in events:
		if str(event.get("npc_id", "")) == npc_id:
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _has_memory_event(memories: Array, event_id: String) -> bool:
	if event_id.is_empty():
		return false
	for memory_value in memories:
		if memory_value is Dictionary and str(memory_value.get("event_id", "")) == event_id:
			return true
	return false


func _count_event_type(events: Array, event_type: String) -> int:
	var count := 0
	for event_value in events:
		if event_value is Dictionary and str(event_value.get("event_type", "")) == event_type:
			count += 1
	return count


func _has_memory_event_type(memories: Array, event_type: String) -> bool:
	for memory_value in memories:
		if memory_value is Dictionary and str(memory_value.get("event_type", "")) == event_type:
			return true
	return false
