extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for social runtime integration.")
	if packed == null:
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	var slice := scene.get_node_or_null("FirstSlice")
	var runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	var mina = slice.get_node_or_null("Npc_Mina") if slice != null else null
	var yui = slice.get_node_or_null("Npc_Yui") if slice != null else null
	_expect(runtime != null and mina != null and yui != null, "Both NPC actors and the shared runtime must exist.")
	if runtime == null or mina == null or yui == null:
		quit(1)
		return

	var mina_body := mina.get_node("Body") as CharacterBody3D
	var yui_body := yui.get_node("Body") as CharacterBody3D
	mina_body.global_position = Vector3(0.0, 0.9, 0.0)
	yui_body.global_position = Vector3(1.0, 0.9, 0.0)

	var encounter_events: Array = runtime.evaluate_social_proximity()
	_expect(encounter_events.size() == 1, "Nearby NPCs with active schedules should produce one encounter event.")
	if encounter_events.size() == 1:
		var event: Dictionary = encounter_events[0]
		_expect(event.get("event_type") == "npc.social.encounter", "Runtime should publish the validated social event.")
		_expect(event.get("payload", {}).get("participant_ids", []) == ["mina", "yui"], "Event participants should be stable and deterministic.")
		var mina_memories: Array = runtime.get_npc_snapshot("mina").get("memories", [])
		var yui_memories: Array = runtime.get_npc_snapshot("yui").get("memories", [])
		_expect(_has_memory(mina_memories, event.get("event_id", "")), "Mina should remember the encounter she participated in.")
		_expect(_has_memory(yui_memories, event.get("event_id", "")), "Yui should remember the encounter she participated in.")

	_expect(runtime.evaluate_social_proximity().is_empty(), "A pair must not create duplicate encounters during the cooldown.")
	runtime.advance_minutes(29)
	_expect(runtime.evaluate_social_proximity().is_empty(), "The encounter cooldown must remain active before 30 simulation minutes.")
	var after_cooldown_events: Array = runtime.advance_minutes(1)
	_expect(_has_event_type(after_cooldown_events, "npc.social.encounter"), "A new encounter may be recorded after the cooldown expires.")
	_expect(runtime.evaluate_social_proximity().is_empty(), "The encounter must not be duplicated within the same simulation minute.")

	runtime.advance_minutes(270)
	mina_body.global_position = Vector3(0.0, 0.9, 0.0)
	yui_body.global_position = Vector3(1.0, 0.9, 0.0)
	var accepted_interaction: Dictionary = runtime.request_social_interaction("mina", "yui", "greeting")
	_expect(accepted_interaction.get("event_type") == "npc.social.interaction.accepted", "Runtime should route an eligible greeting through authoritative validation.")
	_expect(runtime.request_social_interaction("mina", "yui", "greeting").is_empty(), "Repeated interaction requests must respect the interaction cooldown.")
	runtime.get("simulation_world").social_profiles["yui"] = {"response_policy": "decline"}
	runtime.advance_minutes(5)
	var declined_interaction: Dictionary = runtime.request_social_interaction("mina", "yui", "greeting")
	_expect(declined_interaction.get("event_type") == "npc.social.interaction.declined", "Runtime should preserve a target's refusal as a valid outcome.")

	# The shared runtime may autonomously initiate a deterministic interaction when profiles allow it.
	runtime.get("simulation_world").social_profiles["mina"] = {"initiative": 0.0, "temperament": "balanced"}
	runtime.get("simulation_world").social_profiles["yui"] = {"initiative": 1.0, "temperament": "outgoing"}
	runtime.get("simulation_world").npc_agents["mina"].current_location_id = "park"
	runtime.get("simulation_world").npc_agents["yui"].current_location_id = "park"
	mina_body.global_position = Vector3(0.0, 0.9, 0.0)
	yui_body.global_position = Vector3(1.0, 0.9, 0.0)
	var autonomous_events: Array = runtime.evaluate_autonomous_social_intents()
	_expect(autonomous_events.size() == 1, "An eligible outgoing NPC should autonomously initiate one interaction.")
	if autonomous_events.size() == 1:
		_expect(autonomous_events[0].get("payload", {}).get("initiator_id") == "yui", "Autonomous intent must preserve the profile-selected initiator.")
		_expect(autonomous_events[0].get("event_type") == "npc.social.interaction.accepted", "Autonomous proposals must pass through authoritative interaction validation.")

		var dialogue_context: Dictionary = runtime.build_dialogue_context("yui", "mina", "brief_question")
		_expect(dialogue_context.get("topic_id") == "shared_conversation", "Dialogue context should derive its topic from the latest relevant event memory.")
		_expect(dialogue_context.get("evidence_event_id") == autonomous_events[0].get("event_id"), "Dialogue context should expose the exact event supporting its topic.")
		_expect(dialogue_context.get("shared_knowledge") == true, "The runtime should mark knowledge shared only when both NPCs remember the event.")

	mina_body.global_position = Vector3.ZERO
	yui_body.global_position = Vector3(8.0, 0.9, 0.0)
	_expect(runtime.evaluate_social_proximity().is_empty(), "NPCs outside the proximity radius must not create encounters.")

	if failures > 0:
		push_error("NPC social runtime integration tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC social runtime integration tests passed.")
	quit(0)


func _has_memory(memories: Array, event_id: String) -> bool:
	for memory in memories:
		if str(memory.get("event_id", "")) == event_id:
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _has_event_type(events: Array, event_type: String) -> bool:
	for event in events:
		if str(event.get("event_type", "")) == event_type:
			return true
	return false
