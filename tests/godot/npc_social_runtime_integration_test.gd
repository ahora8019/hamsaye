extends SceneTree

class DummyNpcActor:
	extends Node3D
	var npc_id: String = ""
	func apply_npc_snapshot(_state: Dictionary, _initial: bool = false) -> void:
		pass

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

	# H-001: physical closeness alone is not presence. At 07:00 Mina is scheduled at
	# school while Yui is scheduled at home, so no encounter may be recorded.
	var world = runtime.get("simulation_world")
	var before_encounters: int = world.event_log.size()
	_expect(runtime.evaluate_social_proximity().is_empty(), "NPCs whose presence locations differ must not record an encounter, even when their bodies are close.")
	_expect(world.event_log.size() == before_encounters, "Rejected encounter proposals must not mutate the event log.")

	# H-001: the scene layer may report observed locations; the runtime validates through them.
	if not runtime.has_method("report_npc_observed_location") or not world.has_method("report_npc_observed_location"):
		_expect(false, "The runtime and the world must expose the observed-location reporting API for the presence contract.")
		quit(1)
		return
	_expect(not runtime.report_npc_observed_location("missing_npc", "school"), "Unknown NPCs must not receive observed locations.")
	_expect(runtime.report_npc_observed_location("yui", ""), "Reporting an empty location marks the NPC as in transit.")
	_expect(runtime.evaluate_social_proximity().is_empty(), "An NPC that is moving between locations is not present at any location.")
	_expect(runtime.report_npc_observed_location("mina", "school"), "The runtime must accept observed locations for registered NPCs.")
	_expect(runtime.report_npc_observed_location("yui", "school"), "The runtime must accept observed locations for registered NPCs.")
	var heard_snapshot := {
		"observer_id": "mina",
		"observations": {
			"sound_early_01": {
				"source_id": "npc_c",
				"sound_type": "footstep",
				"distance_m": 3.5,
				"received_loudness": 0.42,
				"occluded": false,
				"position": Vector3(2.0, 0.0, 0.0)
			}
		}
	}
	_expect(runtime.record_hearing_observations("mina", heard_snapshot) == 1, "The runtime should retain Mina's valid short-lived hearing observation.")
	var heard_context: Dictionary = runtime.build_dialogue_context("mina", "yui", "greeting")
	_expect(heard_context.get("topic_id") == "recent_sound", "Runtime dialogue context should consume the initiator's recent auditory evidence.")
	_expect(heard_context.get("opening_mode") == "ask", "Runtime must expose heard sounds as questions, not assertions.")
	_expect(heard_context.get("shared_knowledge") == false, "Runtime must not assume the target heard Mina's sound.")
	var encounter_events: Array = runtime.evaluate_social_proximity()
	_expect(encounter_events.size() == 1, "Nearby NPCs sharing one observed location should produce one encounter event.")
	if encounter_events.size() == 1:
		var event: Dictionary = encounter_events[0]
		_expect(event.get("event_type") == "npc.social.encounter", "Runtime should publish the validated social event.")
		_expect(event.get("payload", {}).get("participant_ids", []) == ["mina", "yui"], "Event participants should be stable and deterministic.")
		_expect(event.get("payload", {}).get("location_ids", []) == ["school", "school"], "The encounter must record the shared presence location.")
		var mina_memories: Array = runtime.get_npc_snapshot("mina").get("memories", [])
		var yui_memories: Array = runtime.get_npc_snapshot("yui").get("memories", [])
		_expect(_has_memory(mina_memories, event.get("event_id", "")), "Mina should remember the encounter she participated in.")
		_expect(_has_memory(yui_memories, event.get("event_id", "")), "Yui should remember the encounter she participated in.")

	_expect(runtime.evaluate_social_proximity().is_empty(), "A pair must not create duplicate encounters during the cooldown.")
	runtime.advance_minutes(29)
	# Runtime ticks correctly mark actors as in transit when their schedules move.
	# This test controls physical presence explicitly because it fast-forwards without physics.
	runtime.report_npc_observed_location("mina", "school")
	runtime.report_npc_observed_location("yui", "school")
	_expect(runtime.evaluate_social_proximity().is_empty(), "The encounter cooldown must remain active before 30 simulation minutes.")
	var after_cooldown_events: Array = runtime.advance_minutes(1)
	_expect(_has_event_type(after_cooldown_events, "npc.social.encounter"), "A new encounter may be recorded after the cooldown expires.")
	_expect(runtime.evaluate_social_proximity().is_empty(), "The encounter must not be duplicated within the same simulation minute.")

	runtime.advance_minutes(270)
	# This synchronous integration test does not advance physics while fast-forwarding.
	# Explicitly report the test actors at their shared test site before interaction.
	runtime.report_npc_observed_location("mina", "park")
	runtime.report_npc_observed_location("yui", "park")

	# Keep the manual request sections deterministic: autonomous initiative is paused
	# and the per-intent interaction cooldown is given time to expire.
	world.social_profiles["mina"] = {"initiative": 0.0, "temperament": "balanced"}
	world.social_profiles["yui"] = {"initiative": 0.0, "temperament": "reserved"}
	runtime.advance_minutes(5)
	mina_body.global_position = Vector3(0.0, 0.9, 0.0)
	yui_body.global_position = Vector3(1.0, 0.9, 0.0)
	var accepted_interaction: Dictionary = runtime.request_social_interaction("mina", "yui", "greeting")
	_expect(accepted_interaction.get("event_type") == "npc.social.interaction.accepted", "Runtime should route an eligible greeting through authoritative validation.")
	_expect(runtime.request_social_interaction("mina", "yui", "greeting").is_empty(), "Repeated interaction requests must respect the interaction cooldown.")
	# Let the accepted greeting's cooldown expire before probing the blocked path.
	runtime.advance_minutes(5)

	# H-002: a blocked interaction is a decision, not a committed event, and must not consume cooldown.
	if not runtime.has_method("request_social_interaction_outcome"):
		_expect(false, "The runtime must expose the social interaction outcome contract.")
		quit(1)
		return
	world.npc_agents["yui"].current_social_availability = "busy"
	var blocked_outcome: Dictionary = runtime.request_social_interaction_outcome("mina", "yui", "greeting")
	_expect(bool(blocked_outcome.get("requested", false)), "The runtime outcome contract must report that the request reached the world.")
	_expect(str(blocked_outcome.get("decision_status", "")) == "blocked", "The runtime outcome contract must expose the blocked decision status.")
	_expect(blocked_outcome.get("committed_event", {}).is_empty(), "A blocked attempt must not be reported as a committed event.")
	_expect(not bool(blocked_outcome.get("cooldown_required", true)), "A blocked attempt must not require cooldown.")
	var blocked_log_size: int = world.event_log.size()
	_expect(runtime.request_social_interaction("mina", "yui", "greeting").is_empty(), "Blocked attempts must stay blocked.")
	_expect(world.event_log.size() == blocked_log_size, "Blocked attempts must not mutate the event log.")
	world.npc_agents["yui"].current_social_availability = "available"
	var after_block: Dictionary = runtime.request_social_interaction("mina", "yui", "greeting")
	_expect(after_block.get("event_type") == "npc.social.interaction.accepted", "Blocked attempts must not consume the interaction cooldown.")

	world.social_profiles["yui"] = {"response_policy": "decline"}
	runtime.advance_minutes(5)
	var declined_interaction: Dictionary = runtime.request_social_interaction("mina", "yui", "greeting")
	_expect(declined_interaction.get("event_type") == "npc.social.interaction.declined", "Runtime should preserve a target's refusal as a valid outcome.")

	# The shared runtime may autonomously initiate a deterministic interaction when profiles allow it.
	world.social_profiles["mina"] = {"initiative": 0.0, "temperament": "balanced"}
	world.social_profiles["yui"] = {"initiative": 1.0, "temperament": "outgoing"}
	world.npc_agents["mina"].current_location_id = "park"
	world.npc_agents["yui"].current_location_id = "park"
	mina_body.global_position = Vector3(0.0, 0.9, 0.0)
	yui_body.global_position = Vector3(1.0, 0.9, 0.0)
	var autonomous_events: Array = runtime.evaluate_autonomous_social_intents()
	_expect(autonomous_events.size() == 1, "An eligible outgoing NPC should autonomously initiate one interaction.")
	if autonomous_events.size() == 1:
		_expect(autonomous_events[0].get("payload", {}).get("initiator_id") == "yui", "Autonomous intent must preserve the profile-selected initiator.")
		_expect(autonomous_events[0].get("event_type") == "npc.social.interaction.accepted", "Autonomous proposals must pass through authoritative interaction validation.")

		var dialogue_context: Dictionary = runtime.build_dialogue_context("yui", "mina", "brief_question")
		_expect(dialogue_context.get("topic_id") == "recent_interaction", "An accepted interaction is evidence of a recent interaction, not of a completed conversation.")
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
