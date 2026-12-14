extends Node
class_name HamsayeNpcSimulationRuntime
## Owns the single authoritative simulation world for every NPC in this slice.

const SimulationWorld = preload("res://scripts/simulation/simulation_world.gd")
const SocialAgent = preload("res://scripts/simulation/npc_social_interaction_agent.gd")
const SocialIntentScheduler = preload("res://scripts/simulation/npc_social_intent_scheduler.gd")
const DialogueContextAgent = preload("res://scripts/simulation/npc_dialogue_context_agent.gd")
const SoundEventBus = preload("res://scripts/simulation/npc_sound_event_bus.gd")
const PerceptionEvidenceAgent = preload("res://scripts/simulation/npc_perception_evidence_agent.gd")
const ConversationSessionAgent = preload("res://scripts/simulation/npc_conversation_session_agent.gd")
const PlayerConversationSessionAgent = preload("res://scripts/simulation/player_conversation_session_agent.gd")
const NpcResponseProposalAgent = preload("res://scripts/simulation/npc_response_proposal_agent.gd")
const ActionExecutor = preload("res://scripts/simulation/npc_action_executor.gd")

@export var automatic_schedule: bool = true
@export var real_seconds_per_simulation_minute: float = 1.0

var simulation_world
var actors: Dictionary = {}
var sound_event_bus = SoundEventBus.new()
var _perception_evidence_agents: Dictionary = {}
var _audio_elapsed_seconds: float = 0.0
var _minute_accumulator: float = 0.0
var _social_agent = SocialAgent.new()
var _social_intent_scheduler = SocialIntentScheduler.new()
var _dialogue_context_agent = DialogueContextAgent.new()
var _conversation_session_agent = ConversationSessionAgent.new()
var _player_conversation_session_agent = PlayerConversationSessionAgent.new()
var _action_executor = ActionExecutor.new()
var _automatic_action_ids: Dictionary = {}
var _last_encounter_minute_by_pair: Dictionary = {}
var _last_interaction_minute_by_key: Dictionary = {}
const SOCIAL_ENCOUNTER_COOLDOWN_MINUTES: int = 30
const NPC_PLANNER_INTERVAL_MINUTES: int = 5
var _latest_planner_suggestions: Dictionary = {}


func configure(npc_definitions: Array, start_day: int = 1, start_minute_of_day: int = 420) -> void:
	simulation_world = SimulationWorld.new(npc_definitions, start_day, start_minute_of_day)
	_perception_evidence_agents.clear()
	_latest_planner_suggestions.clear()
	_conversation_session_agent = ConversationSessionAgent.new()
	_player_conversation_session_agent = PlayerConversationSessionAgent.new()
	_action_executor = ActionExecutor.new()
	_automatic_action_ids.clear()
	_action_executor.register_action("eat_snack", Callable(self, "_can_eat_snack"), Callable(self, "_commit_eat_snack"))
	_automatic_action_ids["eat_snack"] = true
	_action_executor.register_action("rest_in_park", Callable(self, "_can_rest_in_park"), Callable(self, "_commit_rest_in_park"))
	_automatic_action_ids["rest_in_park"] = true
	var npc_ids: Array = simulation_world.npc_agents.keys()
	npc_ids.sort()
	for npc_id_value in npc_ids:
		var npc_id := str(npc_id_value)
		_perception_evidence_agents[npc_id] = PerceptionEvidenceAgent.new(npc_id)


func register_actor(actor: Node) -> bool:
	if simulation_world == null or actor == null:
		return false
	var npc_id := str(actor.get("npc_id"))
	if npc_id.is_empty() or not simulation_world.npc_agents.has(npc_id):
		return false
	if actors.has(npc_id):
		return false
	actors[npc_id] = actor
	if actor.has_method("reset_presence_report_cache"):
		actor.call("reset_presence_report_cache")
	actor.apply_npc_snapshot(get_npc_snapshot(npc_id), true)
	return true


func unregister_actor(npc_id: String) -> void:
	_conversation_session_agent.cancel_for_participant(npc_id, "participant_unregistered")
	_player_conversation_session_agent.cancel_for_target(npc_id, "target_unregistered")
	if actors.has(npc_id) and simulation_world != null:
		# A removed scene actor can no longer prove physical presence. Clear
		# the last observation before dropping the actor reference so stale
		# location data cannot authorize later social events.
		simulation_world.report_npc_observed_location(npc_id, "")
	actors.erase(npc_id)


## Scene layers may report the location an NPC is actually standing in.
## Reporting an empty id marks the NPC as in transit. This feeds the world's
## presence registry; a future location-resolver/perception layer takes over
## this seam without changing the social contract.
func report_npc_observed_location(npc_id: String, location_id: String) -> bool:
	if simulation_world == null or not actors.has(npc_id):
		return false
	# Empty means in transit. A non-empty presence claim must resolve against
	# the actor's authored route graph; otherwise a typo or fabricated ID could
	# create false co-presence and authorize social world events.
	if not location_id.is_empty():
		var actor: Node = actors[npc_id]
		var route_graph = actor.get("route_graph")
		if route_graph == null or not route_graph.has_method("has_location"):
			return false
		if not bool(route_graph.call("has_location", location_id)):
			return false
	return simulation_world.report_npc_observed_location(npc_id, location_id)


func get_npc_snapshot(npc_id: String) -> Dictionary:
	if simulation_world == null:
		return {}
	return simulation_world.snapshot_npc(npc_id)


func advance_minutes(delta_minutes: int) -> Array:
	if simulation_world == null or delta_minutes <= 0:
		return []
	var events: Array = []
	# Runtime work is part of the minute pipeline too: scene dispatch, physical
	# encounters, and autonomous intents must be evaluated at every intermediate
	# minute, not once after a large fast-forward batch.
	for _minute in range(delta_minutes):
		events.append_array(simulation_world.advance_minutes(1))
		var clock_state: Dictionary = simulation_world.clock.snapshot()
		var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
		_conversation_session_agent.expire_sessions(absolute_minute)
		_player_conversation_session_agent.expire_sessions(absolute_minute)
		_dispatch_snapshot()
		events.append_array(evaluate_social_proximity())
		events.append_array(evaluate_autonomous_social_intents())
		if absolute_minute % NPC_PLANNER_INTERVAL_MINUTES == 0:
			evaluate_npc_planners()
			_execute_automatic_goal_actions()
	return events


## Register a validated goal proposal for one NPC. This is planning input,
## not a committed world action.
func add_npc_goal(npc_id: String, goal: Variant) -> bool:
	return simulation_world != null and simulation_world.add_npc_goal(npc_id, goal)


func cancel_npc_goal(npc_id: String, goal_id: String) -> bool:
	if simulation_world == null or not simulation_world.cancel_npc_goal(npc_id, goal_id):
		return false
	_clear_stale_goal_suggestion(npc_id, goal_id)
	return true


func complete_npc_goal(npc_id: String, goal_id: String) -> bool:
	if simulation_world == null or not simulation_world.complete_npc_goal(npc_id, goal_id):
		return false
	_clear_stale_goal_suggestion(npc_id, goal_id)
	return true


func _clear_stale_goal_suggestion(npc_id: String, goal_id: String) -> void:
	if not _latest_planner_suggestions.has(npc_id):
		return
	var suggestion: Dictionary = _latest_planner_suggestions[npc_id]
	if str(suggestion.get("source", "")) == "goal" and str(suggestion.get("source_id", "")) == goal_id:
		_latest_planner_suggestions.erase(npc_id)


func register_npc_behavior_option(npc_id: String, option: Variant) -> bool:
	return simulation_world != null and simulation_world.register_npc_behavior_option(npc_id, option)


func submit_npc_interrupt(npc_id: String, interrupt: Variant) -> bool:
	return simulation_world != null and simulation_world.submit_npc_interrupt(npc_id, interrupt)


func set_npc_need(npc_id: String, need_name: String, value: Variant) -> bool:
	return simulation_world != null and simulation_world.set_npc_need(npc_id, need_name, value)


## Evaluate NPCs in stable ID order on the authoritative five-minute cadence.
## Every result remains advisory and is stored only as a defensive snapshot.
func evaluate_npc_planners() -> Dictionary:
	if simulation_world == null:
		return {}
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var npc_ids: Array = simulation_world.npc_agents.keys()
	npc_ids.sort()
	var evaluated: Dictionary = {}
	for npc_id_value in npc_ids:
		var npc_id := str(npc_id_value)
		var npc_snapshot: Dictionary = get_npc_snapshot(npc_id)
		var presence: Dictionary = npc_snapshot.get("presence", {})
		var context: Dictionary = {}
		var location_id := str(presence.get("location_id", ""))
		if not location_id.is_empty():
			context["location_id"] = location_id
		var activity_id := str(npc_snapshot.get("activity_id", ""))
		if not activity_id.is_empty():
			context["activity_id"] = activity_id
		var suggestion: Dictionary = simulation_world.propose_npc_decision(npc_id, context)
		if suggestion.is_empty():
			continue
		suggestion["evaluation_minute"] = absolute_minute
		suggestion["evaluation_day"] = int(clock_state.get("day", 1))
		_latest_planner_suggestions[npc_id] = suggestion.duplicate(true)
		evaluated[npc_id] = suggestion.duplicate(true)
	return evaluated


func get_npc_planner_suggestion(npc_id: String) -> Dictionary:
	if not _latest_planner_suggestions.has(npc_id):
		return {}
	return _latest_planner_suggestions[npc_id].duplicate(true)


## Only handlers explicitly marked automatic may run without an external
## caller. Attempts occur on planner cadence, in stable NPC ID order.
func _execute_automatic_goal_actions() -> void:
	if simulation_world == null:
		return
	var npc_ids: Array = simulation_world.npc_agents.keys()
	npc_ids.sort()
	for npc_id_value in npc_ids:
		var npc_id := str(npc_id_value)
		if not _latest_planner_suggestions.has(npc_id):
			continue
		var suggestion: Dictionary = _latest_planner_suggestions[npc_id]
		if str(suggestion.get("source", "")) != "goal":
			continue
		var action_id := str(suggestion.get("action", ""))
		if not _automatic_action_ids.has(action_id):
			continue
		var decision_id := str(suggestion.get("decision_id", ""))
		var request_id := "auto_%s_%s" % [npc_id, decision_id]
		execute_npc_action(npc_id, request_id, decision_id)


func _can_eat_snack(context: Dictionary) -> bool:
	if simulation_world == null:
		return false
	var npc_id := str(context.get("npc_id", ""))
	var presence: Dictionary = simulation_world.get_npc_presence(npc_id)
	return str(presence.get("status", "")) == "observed_at_location" and str(presence.get("location_id", "")) == "cafe"


func _commit_eat_snack(context: Dictionary) -> Dictionary:
	if simulation_world == null:
		return {"committed": false, "reason": "world_unavailable"}
	return simulation_world.commit_npc_action(str(context.get("npc_id", "")), "eat_snack")


func _can_rest_in_park(context: Dictionary) -> bool:
	if simulation_world == null:
		return false
	var npc_id := str(context.get("npc_id", ""))
	var presence: Dictionary = simulation_world.get_npc_presence(npc_id)
	if str(presence.get("status", "")) != "observed_at_location" or str(presence.get("location_id", "")) != "park":
		return false
	var state_snapshot: Dictionary = simulation_world.get_npc_internal_state_snapshot(npc_id)
	var needs: Dictionary = state_snapshot.get("needs", {})
	var energy_value: Variant = needs.get("energy", -1.0)
	if not (energy_value is int or energy_value is float):
		return false
	var energy := float(energy_value)
	return is_finite(energy) and energy >= 0.0 and energy <= SimulationWorld.PARK_REST_MAX_ENERGY


func _commit_rest_in_park(context: Dictionary) -> Dictionary:
	if simulation_world == null:
		return {"committed": false, "reason": "world_unavailable"}
	return simulation_world.commit_npc_action(str(context.get("npc_id", "")), "rest_in_park")


## Register a code-owned action handler. Behavior options and planner output
## alone never make an action executable; both a precondition and handler are
## required at this explicit registration boundary.
func register_npc_action_handler(action_id: String, precondition: Callable, handler: Callable, automatic: bool = false) -> bool:
	if not _action_executor.register_action(action_id, precondition, handler):
		return false
	if automatic:
		_automatic_action_ids[action_id.strip_edges()] = true
	return true


## Validate a fresh goal-backed planner suggestion, then dispatch only to a
## registered handler. No caller-supplied action or context is trusted.
func execute_npc_action(npc_id: String, request_id: String, decision_id: String) -> Dictionary:
	if simulation_world == null or not simulation_world.npc_agents.has(npc_id):
		return {"executed": false, "reason": "unknown_npc", "action": "", "outcome": {}}
	if request_id.strip_edges().is_empty() or decision_id.strip_edges().is_empty():
		return {"executed": false, "reason": "invalid_request", "action": "", "outcome": {}}
	if _action_executor.has_completed_request(request_id.strip_edges()):
		return {"executed": false, "reason": "duplicate_request", "action": "", "outcome": {}}
	if not _latest_planner_suggestions.has(npc_id):
		return {"executed": false, "reason": "no_current_suggestion", "action": "", "outcome": {}}

	var suggestion: Dictionary = _latest_planner_suggestions[npc_id]
	if str(suggestion.get("decision_id", "")) != decision_id:
		return {"executed": false, "reason": "stale_decision", "action": "", "outcome": {}}
	if str(suggestion.get("status", "")) != "suggested" or str(suggestion.get("source", "")) != "goal":
		return {"executed": false, "reason": "unsupported_suggestion", "action": "", "outcome": {}}

	var current_decision: Dictionary = simulation_world.decision_agents[npc_id].current_decision()
	if str(current_decision.get("decision_id", "")) != decision_id or str(current_decision.get("action", "")) != str(suggestion.get("action", "")) or str(current_decision.get("source", "")) != str(suggestion.get("source", "")) or str(current_decision.get("source_id", "")) != str(suggestion.get("source_id", "")):
		return {"executed": false, "reason": "stale_decision", "action": "", "outcome": {}}

	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var evaluation_minute := int(suggestion.get("evaluation_minute", -1))
	var suggestion_age := absolute_minute - evaluation_minute
	if suggestion_age < 0 or suggestion_age > NPC_PLANNER_INTERVAL_MINUTES:
		return {"executed": false, "reason": "stale_decision", "action": "", "outcome": {}}

	var goal_id := str(suggestion.get("source_id", ""))
	var action_id := str(suggestion.get("action", ""))
	var matching_goal := false
	for goal_value in simulation_world.goal_agents[npc_id].active_goals():
		if str(goal_value.get("goal_id", "")) == goal_id and str(goal_value.get("action", "")) == action_id:
			matching_goal = true
			break
	if not matching_goal:
		return {"executed": false, "reason": "inactive_or_missing_goal", "action": "", "outcome": {}}
	if not _action_executor.has_action(action_id):
		return {"executed": false, "reason": "unregistered_action", "action": "", "outcome": {}}

	var context := {
		"npc_id": npc_id,
		"goal_id": goal_id,
		"decision_id": decision_id,
		"action": action_id,
		"evaluation_minute": evaluation_minute,
		"current_minute": absolute_minute,
		"npc_snapshot": get_npc_snapshot(npc_id),
	}
	var result: Dictionary = _action_executor.execute(request_id, action_id, context)
	if bool(result.get("executed", false)):
		if str(suggestion.get("source", "")) == "goal":
			simulation_world.complete_npc_goal(npc_id, goal_id)
		if actors.has(npc_id) and actors[npc_id] != null and actors[npc_id].has_method("notify_action_committed"):
			actors[npc_id].call("notify_action_committed", action_id)
		_latest_planner_suggestions.erase(npc_id)
	return result


func _process(delta: float) -> void:
	# Reject invalid frame time before touching either real-time accumulator.
	# A single NaN previously poisoned the minute accumulator permanently.
	if not is_finite(delta) or delta <= 0.0:
		return
	_audio_elapsed_seconds += delta
	if not automatic_schedule or simulation_world == null:
		return
	if not is_finite(real_seconds_per_simulation_minute):
		return
	_minute_accumulator += delta
	var seconds_per_minute := maxf(real_seconds_per_simulation_minute, 0.05)
	while _minute_accumulator >= seconds_per_minute:
		_minute_accumulator -= seconds_per_minute
		advance_minutes(1)


## Transient acoustic events are deliberately separate from authoritative
## world events and NPC memories. They expire quickly and are only perception
## inputs; hearing never commits a world fact.
func publish_sound_event(
	source_id: String,
	position: Vector3,
	loudness: float,
	sound_type: String,
	duration_seconds: float = 0.8
) -> Dictionary:
	return sound_event_bus.emit_sound(
		source_id, position, loudness, sound_type, _audio_elapsed_seconds, duration_seconds
	)


func get_active_sound_events() -> Array:
	return sound_event_bus.get_active_events(_audio_elapsed_seconds)



## Short-lived heard evidence is stored per NPC, but remains separate from
## long-term memories and authoritative world events.
func record_hearing_observations(npc_id: String, hearing_snapshot: Dictionary) -> int:
	if not _perception_evidence_agents.has(npc_id):
		return 0
	if str(hearing_snapshot.get("observer_id", "")) != npc_id:
		return 0
	var observations_value: Variant = hearing_snapshot.get("observations", {})
	if not observations_value is Dictionary:
		return 0
	var observations: Dictionary = observations_value
	var sound_ids: Array = observations.keys()
	sound_ids.sort()
	var stored_count := 0
	var agent = _perception_evidence_agents[npc_id]
	for sound_id_value in sound_ids:
		var sound_id := str(sound_id_value)
		var observation_value: Variant = observations[sound_id]
		if not observation_value is Dictionary:
			continue
		var observation: Dictionary = observation_value.duplicate(true)
		observation["sound_id"] = sound_id
		if agent.observe_hearing(observation, _audio_elapsed_seconds):
			stored_count += 1
	return stored_count



## Explicit promotion is a separate caller decision; sensing itself stays read-only.
func promote_heard_evidence_to_memory(npc_id: String, sound_id: String) -> bool:
	if simulation_world == null or not _perception_evidence_agents.has(npc_id):
		return false
	var requested_id := sound_id.strip_edges()
	if requested_id.is_empty():
		return false
	var evidence_list: Array = _perception_evidence_agents[npc_id].get_active_evidence(_audio_elapsed_seconds)
	for evidence_value in evidence_list:
		if not evidence_value is Dictionary or str(evidence_value.get("sound_id", "")) != requested_id:
			continue
		return bool(simulation_world.call("record_perception_memory", npc_id, evidence_value))
	return false


func get_recent_heard_evidence(npc_id: String) -> Array:
	if not _perception_evidence_agents.has(npc_id):
		return []
	return _perception_evidence_agents[npc_id].get_active_evidence(_audio_elapsed_seconds)



func _dispatch_snapshot() -> void:
	if simulation_world == null:
		return
	var npc_ids: Array = actors.keys()
	npc_ids.sort()
	for npc_id_value in npc_ids:
		var npc_id := str(npc_id_value)
		var npc_state: Dictionary = simulation_world.snapshot_npc(npc_id)
		if not npc_state.is_empty() and actors.has(npc_id):
			actors[npc_id].apply_npc_snapshot(npc_state)


func evaluate_social_proximity() -> Array:
	var created_events: Array = []
	if simulation_world == null or actors.size() < 2:
		return created_events

	var npc_ids: Array = actors.keys()
	npc_ids.sort()
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))

	for first_index in range(npc_ids.size()):
		for second_index in range(first_index + 1, npc_ids.size()):
			var first_id := str(npc_ids[first_index])
			var second_id := str(npc_ids[second_index])
			var first_actor: Node = actors[first_id]
			var second_actor: Node = actors[second_id]
			var first_body := first_actor.get_node_or_null("Body") as Node3D
			var second_body := second_actor.get_node_or_null("Body") as Node3D
			if first_body == null or second_body == null:
				continue
			# H-001: schedule destinations are not proof of arrival. The world
			# validates the encounter against the participants' reported presence
			# locations; in-transit or cross-location pairs never commit.

			var proposal: Dictionary = _social_agent.propose_pair(first_id, first_body.global_position, second_id, second_body.global_position)
			if proposal.is_empty():
				continue

			var pair_key := "%s|%s" % [first_id, second_id]
			var last_minute := int(_last_encounter_minute_by_pair.get(pair_key, -1000000))
			if absolute_minute - last_minute < SOCIAL_ENCOUNTER_COOLDOWN_MINUTES:
				continue

			var event: Dictionary = simulation_world.record_social_encounter(proposal.get("participant_ids", []), float(proposal.get("distance_m", -1.0)))
			if event.is_empty():
				continue
			_last_encounter_minute_by_pair[pair_key] = absolute_minute
			created_events.append(event)

	return created_events


func evaluate_autonomous_social_intents() -> Array:
	var created_events: Array = []
	if simulation_world == null or actors.size() < 2:
		return created_events

	var npc_ids: Array = actors.keys()
	npc_ids.sort()
	var npc_states: Dictionary = {}
	for npc_id_value in npc_ids:
		var npc_id := str(npc_id_value)
		npc_states[npc_id] = get_npc_snapshot(npc_id)
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var engaged_npcs: Dictionary = {}

	for first_index in range(npc_ids.size()):
		for second_index in range(first_index + 1, npc_ids.size()):
			var first_id := str(npc_ids[first_index])
			var second_id := str(npc_ids[second_index])
			if engaged_npcs.has(first_id) or engaged_npcs.has(second_id):
				continue
			var first_state: Dictionary = npc_states.get(first_id, {})
			var second_state: Dictionary = npc_states.get(second_id, {})
			var proposal: Dictionary = _social_intent_scheduler.propose_pair(
				first_id,
				first_state,
				simulation_world.social_profiles.get(first_id, {}),
				second_id,
				second_state,
				simulation_world.social_profiles.get(second_id, {}),
				absolute_minute
			)
			if proposal.is_empty():
				continue

			var outcome: Dictionary = request_social_interaction_outcome(
				str(proposal.get("initiator_id", "")),
				str(proposal.get("target_id", "")),
				str(proposal.get("intent", ""))
			)
			var committed: Dictionary = outcome.get("committed_event", {})
			if committed.is_empty():
				continue
			engaged_npcs[first_id] = true
			engaged_npcs[second_id] = true
			created_events.append(committed)

	return created_events



## Resolve a player/NPC conversation context from current physical state.
## The player is not inserted into the NPC registry and this read-only path
## cannot create world events or NPC memories.
func build_player_dialogue_context(player_body: Node3D, target_id: String, intent: String) -> Dictionary:
	var resolved := _resolve_player_conversation_context(player_body, target_id, intent)
	if str(resolved.get("decision", {}).get("status", "")) != "accepted":
		return {}
	return resolved.get("context", {}).duplicate(true)


func _resolve_player_conversation_context(player_body: Node3D, target_id: String, intent: String) -> Dictionary:
	var rejected := {"context": {}, "decision": {}, "reject_reason": "invalid_player_context"}
	if simulation_world == null or player_body == null or not actors.has(target_id):
		rejected["reject_reason"] = "missing_player_or_target"
		return rejected
	var target_actor: Node = actors[target_id]
	var target_body := target_actor.get_node_or_null("Body") as Node3D
	var route_graph = target_actor.get("route_graph")
	if target_body == null or route_graph == null or not route_graph.has_method("get_location_at_position"):
		rejected["reject_reason"] = "missing_target_body_or_route_graph"
		return rejected

	var target_state: Dictionary = get_npc_snapshot(target_id)
	var target_presence: Dictionary = target_state.get("presence", {})
	if str(target_presence.get("status", "")) != "observed_at_location":
		rejected["reject_reason"] = "target_not_physically_present"
		return rejected
	var target_location := str(target_presence.get("location_id", ""))
	var player_location := str(route_graph.call("get_location_at_position", player_body.global_position, 1.25))
	if target_location.is_empty() or player_location.is_empty() or player_location != target_location:
		rejected["reject_reason"] = "player_and_target_not_in_same_location"
		return rejected

	var offset := Vector2(
		player_body.global_position.x - target_body.global_position.x,
		player_body.global_position.z - target_body.global_position.z
	)
	var distance_m := offset.length()
	if not is_finite(distance_m) or distance_m > SocialAgent.PROXIMITY_RADIUS_METERS:
		rejected["reject_reason"] = "out_of_range"
		return rejected

	var player_state := {
		"npc_id": "player",
		"activity_id": "walking",
		"location_id": player_location,
		"social_availability": "available",
		"memories": [],
		"presence": {"status": "observed_at_location", "location_id": player_location},
	}
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var context: Dictionary = _dialogue_context_agent.build_context(
		"player",
		player_state,
		target_id,
		target_state,
		intent,
		absolute_minute,
		[],
		_audio_elapsed_seconds
	)
	if context.is_empty():
		rejected["reject_reason"] = "invalid_dialogue_context"
		return rejected

	# Apply the NPC's authored social boundaries without pretending the player
	# is an NPC or committing an NPC-vs-NPC interaction event.
	var decision: Dictionary = _social_agent.evaluate_interaction(
		"player",
		player_state,
		target_id,
		target_state,
		intent,
		distance_m,
		{},
		simulation_world.social_profiles.get(target_id, {})
	)
	return {
		"context": context,
		"decision": decision,
		"reject_reason": "" if str(decision.get("status", "")) == "accepted" else str(decision.get("reason", "interaction_not_accepted")),
		"absolute_minute": absolute_minute,
	}


func begin_player_conversation(player_body: Node3D, target_id: String, intent: String) -> Dictionary:
	var outcome := {
		"started": false,
		"reject_reason": "",
		"decision": {},
		"session": {},
		"context": {},
	}
	if _player_conversation_session_agent.has_active_target(target_id):
		outcome["reject_reason"] = "target_already_in_player_conversation"
		return outcome
	var resolved := _resolve_player_conversation_context(player_body, target_id, intent)
	outcome["decision"] = resolved.get("decision", {})
	if str(resolved.get("decision", {}).get("status", "")) != "accepted":
		outcome["reject_reason"] = str(resolved.get("reject_reason", "invalid_player_context"))
		return outcome
	var context: Dictionary = resolved.get("context", {})
	var absolute_minute := int(resolved.get("absolute_minute", -1))
	var session: Dictionary = _player_conversation_session_agent.begin(target_id, context, absolute_minute)
	if session.is_empty():
		outcome["reject_reason"] = "session_rejected"
		return outcome
	outcome["started"] = true
	outcome["session"] = session
	outcome["context"] = context.duplicate(true)
	return outcome


func submit_player_utterance(player_body: Node3D, session_id: String, utterance: String) -> Dictionary:
	var session: Dictionary = _player_conversation_session_agent.get_session(session_id)
	if session.is_empty() or str(session.get("status", "")) != "active":
		return {"accepted": false, "reason": "session_not_active"}
	var target_id := str(session.get("target_id", ""))
	var resolved := _resolve_player_conversation_context(player_body, target_id, "greeting")
	var context: Dictionary = resolved.get("context", {})
	if context.is_empty() or str(context.get("location_id", "")) != str(session.get("location_id", "")):
		_player_conversation_session_agent.cancel_for_target(target_id, "conversation_context_lost")
		return {"accepted": false, "reason": "conversation_context_lost"}
	return _player_conversation_session_agent.submit_player_utterance(
		session_id,
		utterance,
		int(resolved.get("absolute_minute", -1))
	)


## Return a non-authoritative NPC response-action proposal for the current player turn.
## The proposal is never committed automatically; callers must explicitly submit
## a response through submit_npc_conversation_response after revalidation.
func propose_npc_conversation_response(player_body: Node3D, session_id: String) -> Dictionary:
	var session: Dictionary = _player_conversation_session_agent.get_session(session_id)
	if session.is_empty() or str(session.get("status", "")) != "active":
		return {}
	var target_id := str(session.get("target_id", ""))
	var resolved := _resolve_player_conversation_context(player_body, target_id, "greeting")
	var context: Dictionary = resolved.get("context", {})
	if context.is_empty() or str(context.get("location_id", "")) != str(session.get("location_id", "")):
		return {}
	var profile: Dictionary = simulation_world.social_profiles.get(target_id, {})
	var proposal_agent = NpcResponseProposalAgent.new()
	return proposal_agent.propose(session, context, profile)


func submit_npc_conversation_response(player_body: Node3D, session_id: String, response_type: String) -> Dictionary:
	var session: Dictionary = _player_conversation_session_agent.get_session(session_id)
	if session.is_empty() or str(session.get("status", "")) != "active":
		return {"accepted": false, "reason": "session_not_active"}
	var target_id := str(session.get("target_id", ""))
	var resolved := _resolve_player_conversation_context(player_body, target_id, "greeting")
	var context: Dictionary = resolved.get("context", {})
	if context.is_empty() or str(context.get("location_id", "")) != str(session.get("location_id", "")):
		_player_conversation_session_agent.cancel_for_target(target_id, "conversation_context_lost")
		return {"accepted": false, "reason": "conversation_context_lost"}
	return _player_conversation_session_agent.submit_npc_response(
		session_id,
		target_id,
		response_type,
		int(resolved.get("absolute_minute", -1))
	)


func end_player_conversation(session_id: String, reason: String = "player_disengaged") -> Dictionary:
	return _player_conversation_session_agent.disengage(session_id, reason)


func get_player_conversation_session(session_id: String) -> Dictionary:
	return _player_conversation_session_agent.get_session(session_id)


func build_dialogue_context(initiator_id: String, target_id: String, intent: String) -> Dictionary:
	if simulation_world == null or not actors.has(initiator_id) or not actors.has(target_id):
		return {}
	if initiator_id == target_id:
		return {}
	var initiator_body := actors[initiator_id].get_node_or_null("Body") as Node3D
	var target_body := actors[target_id].get_node_or_null("Body") as Node3D
	if initiator_body == null or target_body == null:
		return {}
	# Dialogue requires the same physical proximity as an interaction. Being
	# inside one coarse district is not sufficient evidence that two NPCs can
	# hear or address one another.
	var offset := Vector2(
		initiator_body.global_position.x - target_body.global_position.x,
		initiator_body.global_position.z - target_body.global_position.z
	)
	var distance_m := offset.length()
	if not is_finite(distance_m) or distance_m > SocialAgent.PROXIMITY_RADIUS_METERS:
		return {}
	var initiator_state: Dictionary = get_npc_snapshot(initiator_id)
	var target_state: Dictionary = get_npc_snapshot(target_id)
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	return _dialogue_context_agent.build_context(
		initiator_id,
		initiator_state,
		target_id,
		target_state,
		intent,
		absolute_minute,
		get_recent_heard_evidence(initiator_id),
		_audio_elapsed_seconds
	)


## Start a turn-based conversation only after a real interaction was accepted.
## The accepted interaction and the completed conversation remain separate facts.
func begin_conversation(initiator_id: String, target_id: String, intent: String) -> Dictionary:
	var outcome := {
		"started": false,
		"reject_reason": "",
		"interaction_event": {},
		"session": {},
		"context": {},
	}
	if simulation_world == null or _conversation_session_agent.has_active_pair(initiator_id, target_id):
		outcome["reject_reason"] = "session_already_active_or_world_missing"
		return outcome
	var context: Dictionary = build_dialogue_context(initiator_id, target_id, intent)
	if context.is_empty():
		outcome["reject_reason"] = "invalid_dialogue_context"
		return outcome
	var interaction: Dictionary = request_social_interaction_outcome(initiator_id, target_id, intent)
	if str(interaction.get("decision_status", "")) != "accepted":
		outcome["reject_reason"] = str(interaction.get("reject_reason", interaction.get("decision_status", "interaction_not_accepted")))
		return outcome
	var interaction_event: Dictionary = interaction.get("committed_event", {})
	if interaction_event.is_empty():
		outcome["reject_reason"] = "interaction_not_committed"
		return outcome
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var session: Dictionary = _conversation_session_agent.begin(interaction_event, context, absolute_minute)
	if session.is_empty():
		outcome["reject_reason"] = "session_rejected"
		return outcome
	outcome["started"] = true
	outcome["interaction_event"] = interaction_event
	outcome["session"] = session
	outcome["context"] = context
	return outcome


## Submit one bounded conversational action. This layer records turn structure,
## not generated dialogue text, and never commits memories or world events.
func submit_conversation_response(session_id: String, speaker_id: String, response_type: String) -> Dictionary:
	var session: Dictionary = _conversation_session_agent.get_session(session_id)
	if session.is_empty() or str(session.get("status", "")) != "active":
		return {"accepted": false, "reason": "session_not_active"}
	var context: Dictionary = build_dialogue_context(
		str(session.get("initiator_id", "")),
		str(session.get("target_id", "")),
		"greeting"
	)
	if context.is_empty():
		_conversation_session_agent.cancel(session_id, "conversation_context_lost")
		return {"accepted": false, "reason": "conversation_context_lost"}
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	_conversation_session_agent.expire_sessions(absolute_minute)
	return _conversation_session_agent.submit_turn(session_id, speaker_id, response_type, absolute_minute)


## Completion is an explicit commit boundary. Both participants must have taken
## turns, remain physically co-present, and the world must accept the event.
func complete_conversation(session_id: String, summary_topic: String = "") -> Dictionary:
	var session: Dictionary = _conversation_session_agent.get_session(session_id)
	if session.is_empty():
		return {}
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	_conversation_session_agent.expire_sessions(absolute_minute)
	if not _conversation_session_agent.can_complete(session_id, absolute_minute):
		return {}
	var context: Dictionary = build_dialogue_context(
		str(session.get("initiator_id", "")),
		str(session.get("target_id", "")),
		"greeting"
	)
	if context.is_empty() or str(context.get("location_id", "")) != str(session.get("location_id", "")):
		_conversation_session_agent.cancel(session_id, "conversation_context_lost")
		return {}
	var topic := summary_topic.strip_edges()
	if topic.is_empty():
		topic = str(session.get("topic_id", "everyday_life"))
	var event: Dictionary = simulation_world.record_completed_conversation(
		session.get("participant_ids", []),
		topic
	)
	if event.is_empty():
		return {}
	var completed_session: Dictionary = _conversation_session_agent.complete(session_id, absolute_minute)
	if completed_session.is_empty():
		return {}
	return {
		"event": event,
		"session": completed_session,
	}


func get_conversation_session(session_id: String) -> Dictionary:
	return _conversation_session_agent.get_session(session_id)


func request_social_interaction(initiator_id: String, target_id: String, intent: String) -> Dictionary:
	## External contract: returns the committed event, or {} when nothing was
	## committed (blocked, invalid, out of range, or on cooldown).
	return request_social_interaction_outcome(initiator_id, target_id, intent).get("committed_event", {})


## Full runtime outcome contract. It separates the runtime pre-checks from the
## world's decision/commit contract:
##   requested          bool   - the request reached the authoritative world
##   reject_reason      String - runtime-side rejection ("missing_actor",
##                      "missing_body", "out_of_range", "interaction_cooldown",
##                      "invalid_interaction_context"); empty otherwise
##   decision_status    String - world decision status ("" when not evaluated)
##   committed_event    Dictionary - non-empty only for logged interactions
##   cooldown_required  bool   - true only when a real interaction was committed
func request_social_interaction_outcome(initiator_id: String, target_id: String, intent: String) -> Dictionary:
	var outcome := {
		"requested": false,
		"reject_reason": "",
		"decision_status": "",
		"committed_event": {},
		"cooldown_required": false,
	}
	if simulation_world == null or not actors.has(initiator_id) or not actors.has(target_id):
		outcome["reject_reason"] = "missing_actor"
		return outcome
	if initiator_id == target_id:
		outcome["reject_reason"] = "missing_actor"
		return outcome

	var initiator_body := actors[initiator_id].get_node_or_null("Body") as Node3D
	var target_body := actors[target_id].get_node_or_null("Body") as Node3D
	if initiator_body == null or target_body == null:
		outcome["reject_reason"] = "missing_body"
		return outcome
	# H-001: interactions validate reported presence, not schedule destinations.
	# A moving NPC is present nowhere and cannot host an interaction.
	if not _presence_locations_match(initiator_id, target_id):
		outcome["reject_reason"] = "out_of_range"
		return outcome
	var offset := Vector2(initiator_body.global_position.x - target_body.global_position.x, initiator_body.global_position.z - target_body.global_position.z)
	var distance_m := offset.length()
	if not is_finite(distance_m) or distance_m > SocialAgent.PROXIMITY_RADIUS_METERS:
		outcome["reject_reason"] = "out_of_range"
		return outcome

	var cooldown_key := "%s|%s|%s" % [initiator_id, target_id, intent]
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var last_minute := int(_last_interaction_minute_by_key.get(cooldown_key, -1000000))
	if absolute_minute - last_minute < 5:
		outcome["reject_reason"] = "interaction_cooldown"
		return outcome

	# H-002: only committed events advance cooldowns or reach callers. Blocked
	# decisions stay decisions and are never mistaken for committed events.
	var world_outcome: Dictionary = simulation_world.attempt_social_interaction(initiator_id, target_id, intent, distance_m)
	outcome["requested"] = true
	outcome["decision_status"] = str(world_outcome.get("decision_status", ""))
	outcome["committed_event"] = world_outcome.get("committed_event", {})
	outcome["cooldown_required"] = bool(world_outcome.get("cooldown_required", false))
	if outcome["committed_event"].is_empty() and outcome["decision_status"].is_empty():
		outcome["reject_reason"] = "invalid_interaction_context"
	if outcome["cooldown_required"]:
		_last_interaction_minute_by_key[cooldown_key] = absolute_minute
	return outcome


## H-001: two NPCs share one interaction site only when their reported physical
## presence resolves to the same non-empty district. Unverified and in-transit
## NPCs fail closed; scheduled destinations never establish co-presence.
func _presence_locations_match(first_id: String, second_id: String) -> bool:
	if simulation_world == null:
		return false
	var first_presence: Dictionary = simulation_world.get_npc_presence(first_id)
	var second_presence: Dictionary = simulation_world.get_npc_presence(second_id)
	var first_location := str(first_presence.get("location_id", ""))
	var second_location := str(second_presence.get("location_id", ""))
	if first_location.is_empty() or second_location.is_empty():
		return false
	return first_location == second_location
