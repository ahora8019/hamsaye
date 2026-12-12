extends SceneTree

## Social runtime integration on the real first-slice scene.
## H-001 contract: encounters and interactions are only committed when both bodies
## actually stand at their shared scheduled location, not merely near each other.
## H-002 contract: blocked decisions never arm cooldowns and never surface as events.

const PARK_ANCHOR := Vector3(18.0, 0.9, -25.0)
const AWAY_FROM_PARK_A := Vector3(0.0, 0.9, 0.0)
const AWAY_FROM_PARK_B := Vector3(1.0, 0.9, 0.0)
const SCHOOL_ANCHOR := Vector3(0.0, 0.9, -8.0)
const BOOKSHOP_ANCHOR := Vector3(26.0, 0.9, 14.0)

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

	runtime.automatic_schedule = false
	var mina_body := mina.get_node("Body") as CharacterBody3D
	var yui_body := yui.get_node("Body") as CharacterBody3D

	# Reach the first shared scheduled-location window (both NPCs at the park from minute 720).
	var transition_events: Array = runtime.advance_minutes(300)
	_expect(_has_event_type(transition_events, "npc.activity.changed"), "Fast-forwarding should preserve schedule transitions.")

	# Both bodies stand at the park anchor, one metre apart, matching their scheduled location.
	mina_body.global_position = PARK_ANCHOR
	yui_body.global_position = PARK_ANCHOR + Vector3(1.0, 0.0, 0.0)
	var encounter_events: Array = runtime.evaluate_social_proximity()
	_expect(encounter_events.size() == 1, "Nearby NPCs at their shared scheduled location should produce one encounter event.")
	if encounter_events.size() == 1:
		var event: Dictionary = encounter_events[0]
		_expect(event.get("event_type") == "npc.social.encounter", "Runtime should publish the validated social event.")
		_expect(event.get("payload", {}).get("participant_ids", []) == ["mina", "yui"], "Event participants should be stable and deterministic.")
		_expect(event.get("payload", {}).get("location_ids", []) == ["park", "park"], "Encounters must record the shared scheduled location.")
		_expect(_has_memory(runtime.get_npc_snapshot("mina").get("memories", []), event.get("event_id", "")), "Mina should remember the encounter she participated in.")
		_expect(_has_memory(runtime.get_npc_snapshot("yui").get("memories", []), event.get("event_id", "")), "Yui should remember the encounter she participated in.")

	# Separated bodies cannot commit any social events while the simulation advances.
	mina_body.global_position = SCHOOL_ANCHOR
	yui_body.global_position = BOOKSHOP_ANCHOR
	runtime.advance_minutes(30)

	# H-001: bodies close to each other but away from their scheduled destination must not meet.
	mina_body.global_position = AWAY_FROM_PARK_A
	yui_body.global_position = AWAY_FROM_PARK_B
	_expect(runtime.evaluate_social_proximity().is_empty(), "Bodies away from their scheduled location must not record an encounter.")
	_expect(runtime.request_social_interaction("mina", "yui", "greeting").is_empty(), "Interactions away from the scheduled location must be rejected.")

	# Back at the scheduled location the pair can meet again once the cooldown has expired.
	mina_body.global_position = PARK_ANCHOR
	yui_body.global_position = PARK_ANCHOR + Vector3(1.0, 0.0, 0.0)
	var second_encounters: Array = runtime.evaluate_social_proximity()
	_expect(second_encounters.size() == 1, "A rejected in-transit proposal must not arm the encounter cooldown.")
	_expect(runtime.evaluate_social_proximity().is_empty(), "The encounter must not be duplicated within the same simulation minute.")

	mina_body.global_position = SCHOOL_ANCHOR
	yui_body.global_position = BOOKSHOP_ANCHOR
	runtime.advance_minutes(29)
	_expect(runtime.evaluate_social_proximity().is_empty(), "The encounter cooldown must remain active before 30 simulation minutes.")
	runtime.advance_minutes(1)
	mina_body.global_position = PARK_ANCHOR
	yui_body.global_position = PARK_ANCHOR + Vector3(1.0, 0.0, 0.0)
	var after_cooldown_events: Array = runtime.evaluate_social_proximity()
	_expect(after_cooldown_events.size() == 1, "A new encounter may be recorded after the cooldown expires.")

	# Clear any interaction cooldown before explicit requests.
	mina_body.global_position = SCHOOL_ANCHOR
	yui_body.global_position = BOOKSHOP_ANCHOR
	runtime.advance_minutes(6)

	mina_body.global_position = PARK_ANCHOR
	yui_body.global_position = PARK_ANCHOR + Vector3(1.0, 0.0, 0.0)
	var accepted_interaction: Dictionary = runtime.request_social_interaction("mina", "yui", "greeting")
	_expect(accepted_interaction.get("event_type") == "npc.social.interaction.accepted", "Runtime should route an eligible greeting through authoritative validation.")
	_expect(runtime.request_social_interaction("mina", "yui", "greeting").is_empty(), "Repeated interaction requests must respect the interaction cooldown.")

	runtime.get("simulation_world").social_profiles["yui"] = {"response_policy": "decline"}
	mina_body.global_position = SCHOOL_ANCHOR
	yui_body.global_position = BOOKSHOP_ANCHOR
	runtime.advance_minutes(5)
	mina_body.global_position = PARK_ANCHOR
	yui_body.global_position = PARK_ANCHOR + Vector3(1.0, 0.0, 0.0)
	var declined_interaction: Dictionary = runtime.request_social_interaction("mina", "yui", "greeting")
	_expect(declined_interaction.get("event_type") == "npc.social.interaction.declined", "Runtime should preserve a target's refusal as a valid outcome.")

	# The shared runtime may autonomously initiate a deterministic interaction when profiles allow it.
	runtime.get("simulation_world").social_profiles["mina"] = {"initiative": 0.0, "temperament": "balanced"}
	runtime.get("simulation_world").social_profiles["yui"] = {"initiative": 1.0, "temperament": "outgoing"}
	var autonomous_events: Array = runtime.evaluate_autonomous_social_intents()
	_expect(autonomous_events.size() == 1, "An eligible outgoing NPC should autonomously initiate one interaction.")
	if autonomous_events.size() == 1:
		_expect(autonomous_events[0].get("payload", {}).get("initiator_id") == "yui", "Autonomous intent must preserve the profile-selected initiator.")
		_expect(autonomous_events[0].get("event_type") == "npc.social.interaction.accepted", "Autonomous proposals must pass through authoritative interaction validation.")

		var dialogue_context: Dictionary = runtime.build_dialogue_context("yui", "mina", "brief_question")
		_expect(dialogue_context.get("topic_id") == "shared_conversation", "Dialogue context should derive its topic from the latest relevant event memory.")
		_expect(dialogue_context.get("evidence_event_id") == autonomous_events[0].get("event_id"), "Dialogue context should expose the exact event supporting its topic.")
		_expect(dialogue_context.get("shared_knowledge") == true, "The runtime should mark knowledge shared only when both NPCs remember the event.")

	# H-002: blocked decisions must not arm cooldowns and must not surface as committed events.
	mina_body.global_position = SCHOOL_ANCHOR
	yui_body.global_position = BOOKSHOP_ANCHOR
	runtime.advance_minutes(6)
	mina_body.global_position = PARK_ANCHOR
	yui_body.global_position = PARK_ANCHOR + Vector3(1.0, 0.0, 0.0)
	runtime.get("simulation_world").npc_agents["mina"].current_social_availability = "busy"
	var blocked_request: Dictionary = runtime.request_social_interaction("mina", "yui", "brief_question")
	_expect(blocked_request.is_empty(), "Blocked interaction requests must return nothing to the caller.")
	runtime.get("simulation_world").npc_agents["mina"].current_social_availability = "available"
	var after_unblock: Dictionary = runtime.request_social_interaction("mina", "yui", "brief_question")
	_expect(after_unblock.get("event_type") == "npc.social.interaction.accepted", "A blocked decision must not arm the interaction cooldown.")

	runtime.get("simulation_world").social_profiles["yui"] = {"initiative": 1.0, "temperament": "outgoing", "blocked_intents": ["greeting", "brief_question", "invite_to_talk"]}
	var log_size_before_boundary: int = runtime.get("simulation_world").event_log.size()
	var boundary_events: Array = runtime.evaluate_autonomous_social_intents()
	_expect(boundary_events.is_empty(), "Boundary-blocked autonomous proposals must not be returned as committed events.")
	_expect(runtime.get("simulation_world").event_log.size() == log_size_before_boundary, "Boundary-blocked autonomous proposals must not mutate the event log.")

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
