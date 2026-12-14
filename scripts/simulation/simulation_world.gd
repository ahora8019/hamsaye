extends RefCounted
class_name HamsayeSimulationWorld

const PARK_REST_MAX_ENERGY: float = 0.65
const PARK_REST_ENERGY_RECOVERY: float = 0.30

const SimulationClock = preload("res://scripts/simulation/simulation_clock.gd")
const ScheduleAgent = preload("res://scripts/simulation/npc_schedule_agent.gd")
const WorldEventLog = preload("res://scripts/simulation/world_event_log.gd")
const MemoryAgent = preload("res://scripts/simulation/npc_memory_agent.gd")
const SocialAgent = preload("res://scripts/simulation/npc_social_interaction_agent.gd")
const InternalState = preload("res://scripts/simulation/npc_internal_state.gd")
const GoalAgent = preload("res://scripts/simulation/npc_goal_agent.gd")
const DecisionAgent = preload("res://scripts/simulation/npc_decision_agent.gd")

var clock
var npc_agents: Dictionary = {}
var event_log = WorldEventLog.new()
var memory_agents: Dictionary = {}
var social_profiles: Dictionary = {}
var internal_state_agents: Dictionary = {}
var goal_agents: Dictionary = {}
var decision_agents: Dictionary = {}
var _action_sequence_by_npc: Dictionary = {}
var social_agent = SocialAgent.new()

## Values: String location id reported by the scene layer, or "" while the NPC
## is moving between locations. NPCs never reported by the scene layer stay
## "unverified" and expose no physical location; their scheduled destination
## remains separately available in the NPC snapshot.
var observed_locations: Dictionary = {}


func _init(
	npc_definitions: Array = [],
	start_day: int = 1,
	start_minute_of_day: int = 7 * 60
) -> void:
	clock = SimulationClock.new(start_day, start_minute_of_day)

	for definition in npc_definitions:
		if not definition is Dictionary:
			continue

		var npc_id: String = str(definition.get("npc_id", ""))
		if npc_id.is_empty() or npc_agents.has(npc_id):
			continue

		var schedule: Array = []
		var schedule_value = definition.get("schedule", [])
		if schedule_value is Array:
			schedule = schedule_value

		var agent = ScheduleAgent.new(npc_id, schedule)
		# Resolve the initial state silently; construction is not a world event.
		agent.update_for_minute(clock.minute_of_day)
		npc_agents[npc_id] = agent
		memory_agents[npc_id] = MemoryAgent.new(npc_id)
		internal_state_agents[npc_id] = InternalState.new()
		goal_agents[npc_id] = GoalAgent.new()
		decision_agents[npc_id] = DecisionAgent.new()
		var profile_value = definition.get("social_profile", {})
		social_profiles[npc_id] = profile_value.duplicate(true) if profile_value is Dictionary else {}


func advance_minutes(delta_minutes: int) -> Array:
	if delta_minutes <= 0:
		return []

	var events: Array = []
	var ordered_npc_ids := _ordered_npc_ids()

	# Explicit tick pipeline: a batched advance is exactly N executions of the
	# same one-minute tick, so batched and stepped progression are identical.
	for _minute in range(delta_minutes):
		_tick_one_minute(ordered_npc_ids, events)

	return events


## Stable deterministic NPC processing order shared by every tick.
func _ordered_npc_ids() -> Array:
	var ordered_npc_ids: Array = npc_agents.keys()
	ordered_npc_ids.sort()
	return ordered_npc_ids


## One simulation minute: advance the clock first, then resolve every NPC
## agent at the new minute, appending committed events in stable NPC order.
func _tick_one_minute(ordered_npc_ids: Array, events: Array) -> void:
	clock.advance_minutes(1)
	for npc_id in ordered_npc_ids:
		var event: Dictionary = npc_agents[npc_id].update_for_minute(clock.minute_of_day)
		if not event.is_empty():
			event["day"] = clock.day
			event["event_id"] = "d%d_m%d_npc_%s_activity_%s" % [clock.day, clock.minute_of_day, npc_id, event["activity_id"]]
			if event_log.append_event(event):
				events.append(event)
		# Needs are advanced once per authoritative world minute, after the
		# schedule has resolved the activity for that minute.
		var npc_schedule_state: Dictionary = npc_agents[npc_id].snapshot()
		internal_state_agents[npc_id].advance_minutes(1, bool(npc_schedule_state.get("is_sleeping", false)))


func observe_event_for_npc(npc_id: String, event_id: String, source: String, confidence: float = 1.0) -> bool:
	if not memory_agents.has(npc_id):
		return false

	var event: Dictionary = event_log.get_event(event_id)
	if event.is_empty():
		return false

	return memory_agents[npc_id].observe_event(event, source, confidence)



## Promote validated sensory evidence to one NPC's private memory. This is
## explicitly not a World Event: hearing a footstep does not prove who moved
## or what happened beyond the observed sound.
func record_perception_memory(observer_id: String, evidence: Dictionary) -> bool:
	if not memory_agents.has(observer_id):
		return false
	if str(evidence.get("observer_id", "")) != observer_id:
		return false
	var sound_id_value: Variant = evidence.get("sound_id")
	var source_id_value: Variant = evidence.get("source_id")
	var sound_type_value: Variant = evidence.get("sound_type")
	var distance_value: Variant = evidence.get("distance_m")
	var loudness_value: Variant = evidence.get("received_loudness")
	var occluded_value: Variant = evidence.get("occluded")
	var position_value: Variant = evidence.get("position")
	if not sound_id_value is String or not source_id_value is String or not sound_type_value is String:
		return false
	if not distance_value is float and not distance_value is int:
		return false
	if not loudness_value is float and not loudness_value is int:
		return false
	if not occluded_value is bool or not position_value is Vector3:
		return false
	var sound_id: String = sound_id_value.strip_edges()
	var source_id: String = source_id_value.strip_edges()
	var sound_type: String = sound_type_value.strip_edges()
	var distance_m := float(distance_value)
	var loudness := float(loudness_value)
	var position: Vector3 = position_value
	if sound_id.is_empty() or source_id.is_empty() or source_id == observer_id or sound_type.is_empty():
		return false
	if not is_finite(distance_m) or distance_m < 0.0:
		return false
	if not is_finite(loudness) or loudness <= 0.0 or loudness > 1.0:
		return false
	if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
		return false
	var confidence := clampf(loudness * (0.85 if occluded_value else 1.0), 0.05, 1.0)
	var memory_event := {
		"event_id": "heard_%s" % sound_id,
		"event_type": "npc.perception.heard_sound",
		"day": int(clock.day),
		"minute_of_day": int(clock.minute_of_day),
		"payload": {
			"source_id": source_id,
			"sound_type": sound_type,
			"distance_m": distance_m,
			"received_loudness": loudness,
			"occluded": occluded_value,
			"position": position,
		},
	}
	return memory_agents[observer_id].observe_event(memory_event, "heard", confidence)


## Scene-layer presence reporting. An empty location id means the NPC is
## currently in transit and present at no location. Reporting is runtime state,
## not authoritative history; it never creates world events.
func report_npc_observed_location(npc_id: String, location_id: String) -> bool:
	if not npc_agents.has(npc_id):
		return false
	observed_locations[npc_id] = location_id
	return true


## Presence contract shared by encounter validation, interaction validation,
## and snapshots. "unverified" deliberately has no physical location until
## the scene layer reports an observed route-anchor location.
func get_npc_presence(npc_id: String) -> Dictionary:
	return _npc_presence(npc_id)


func _npc_presence(npc_id: String) -> Dictionary:
	if not npc_agents.has(npc_id):
		return {"status": "unknown_npc", "location_id": ""}
	if not observed_locations.has(npc_id):
		return {"status": "unverified", "location_id": ""}
	var observed := str(observed_locations[npc_id])
	if observed.is_empty():
		return {"status": "in_transit", "location_id": ""}
	return {"status": "observed_at_location", "location_id": observed}


func snapshot() -> Dictionary:
	var npc_snapshots: Array = []
	for npc_id in _ordered_npc_ids():
		npc_snapshots.append(_npc_snapshot(npc_id))

	return {
		"clock": clock.snapshot(),
		"npcs": npc_snapshots,
		"events": event_log.snapshot(),
	}


## Per-NPC snapshot contract (H-004): one NPC's authoritative view, exactly
## matching its entry in the full snapshot. Unknown ids return an empty
## snapshot so callers can detect mistakes without partial data.
func snapshot_npc(npc_id: String) -> Dictionary:
	if not npc_agents.has(npc_id):
		return {}
	return _npc_snapshot(npc_id)


## Structural metrics (H-004): counts that describe snapshot cost and state
## size without any timing claims. Measurement-based performance reporting
## stays out of scope until a real profiling harness exists.
func snapshot_metrics() -> Dictionary:
	var memory_count := 0
	var max_memories_per_npc := 0
	for npc_id in _ordered_npc_ids():
		var count: int = memory_agents[npc_id].snapshot().size()
		memory_count += count
		max_memories_per_npc = maxi(max_memories_per_npc, count)

	return {
		"npc_count": npc_agents.size(),
		"event_count": event_log.size(),
		"memory_count": memory_count,
		"max_memories_per_npc": max_memories_per_npc,
	}


func _npc_snapshot(npc_id: String) -> Dictionary:
	var npc_snapshot: Dictionary = npc_agents[npc_id].snapshot()
	npc_snapshot["presence"] = _npc_presence(npc_id)
	npc_snapshot["memories"] = memory_agents[npc_id].snapshot()
	npc_snapshot["internal_state"] = internal_state_agents[npc_id].snapshot()
	return npc_snapshot


## Read-only internal-state snapshot for systems that do not need the full NPC record.
func get_npc_internal_state_snapshot(npc_id: String) -> Dictionary:
	if not internal_state_agents.has(npc_id):
		return {}
	return internal_state_agents[npc_id].snapshot()


## Validated gameplay stimulus entry point. Need values remain in [0, 1].
func set_npc_need(npc_id: String, need_name: String, value: Variant) -> bool:
	if not internal_state_agents.has(npc_id):
		return false
	return internal_state_agents[npc_id].set_need(need_name, value)


## First typed gameplay action. The action definition is code-owned: callers
## cannot choose an arbitrary need, delta, or location. Physical presence is
## revalidated here at the authoritative commit boundary.
func commit_npc_action(npc_id: String, action_id: String) -> Dictionary:
	if not npc_agents.has(npc_id) or not internal_state_agents.has(npc_id):
		return {"committed": false, "reason": "unknown_npc"}

	var required_location := ""
	var need_name := ""
	var need_before := -1.0
	var need_after := -1.0
	var needs: Dictionary = internal_state_agents[npc_id].snapshot().get("needs", {})

	match action_id:
		"eat_snack":
			required_location = "cafe"
			need_name = "hunger"
			need_before = float(needs.get(need_name, -1.0))
			if need_before < 0.1 or need_before > 1.0:
				return {"committed": false, "reason": "action_not_needed"}
			need_after = maxf(0.0, need_before - 0.25)
		"rest_in_park":
			required_location = "park"
			need_name = "energy"
			need_before = float(needs.get(need_name, -1.0))
			if need_before < 0.0 or need_before > PARK_REST_MAX_ENERGY:
				return {"committed": false, "reason": "action_not_needed"}
			need_after = minf(1.0, need_before + PARK_REST_ENERGY_RECOVERY)
		_:
			return {"committed": false, "reason": "unsupported_action"}

	var presence: Dictionary = _npc_presence(npc_id)
	if str(presence.get("status", "")) != "observed_at_location" or str(presence.get("location_id", "")) != required_location:
		return {"committed": false, "reason": "invalid_physical_presence"}

	var sequence := int(_action_sequence_by_npc.get(npc_id, 0)) + 1
	var event_id := "d%d_m%d_npc_%s_action_%s_%d" % [clock.day, clock.minute_of_day, npc_id, action_id, sequence]
	var event := {
		"event_id": event_id,
		"event_type": "npc.need.action.committed",
		"day": int(clock.day),
		"minute_of_day": int(clock.minute_of_day),
		"npc_id": npc_id,
		"payload": {
			"actor_id": npc_id,
			"action_id": action_id,
			"location_id": required_location,
			"need": need_name,
			"need_before": need_before,
			"need_after": need_after,
		},
	}
	if not event_log.append_event(event):
		return {"committed": false, "reason": "event_commit_rejected"}

	# All validation is complete before the authoritative event is appended.
	if not internal_state_agents[npc_id].set_need(need_name, need_after):
		push_error("Committed NPC action could not update need %s for %s." % [need_name, npc_id])
	var stored_event: Dictionary = event_log.get_event(event_id)
	if not memory_agents[npc_id].observe_event(stored_event, "performed", 1.0):
		push_error("Committed NPC action could not be recorded as a performed memory: %s" % event_id)
	_action_sequence_by_npc[npc_id] = sequence
	return {
		"committed": true,
		"event_id": event_id,
		"action_id": action_id,
		"need": need_name,
		"location_id": required_location,
		"need_before": need_before,
		"need_after": need_after,
	}


## Register a goal on the NPC-owned goal agent. Goals remain proposals;
## registration never changes world state or creates an event.
func add_npc_goal(npc_id: String, goal: Variant) -> bool:
	if not goal_agents.has(npc_id):
		return false
	return goal_agents[npc_id].add_goal(goal)


## Return a deterministic ranking based on this NPC's current authoritative
## needs snapshot. The goal agent returns copies and does not mutate stored goals.
func get_npc_ranked_goals(npc_id: String, context: Variant = {}) -> Array:
	if not goal_agents.has(npc_id) or not internal_state_agents.has(npc_id):
		return []
	var state_snapshot: Dictionary = internal_state_agents[npc_id].snapshot()
	return goal_agents[npc_id].prioritize(state_snapshot.get("needs", {}), context)


## Goal lifecycle transitions are explicit world APIs. They change only the
## NPC's goal registry; they do not execute actions or create world events.
func cancel_npc_goal(npc_id: String, goal_id: String) -> bool:
	if not goal_agents.has(npc_id):
		return false
	return goal_agents[npc_id].cancel_goal(goal_id)


func complete_npc_goal(npc_id: String, goal_id: String) -> bool:
	if not goal_agents.has(npc_id):
		return false
	return goal_agents[npc_id].complete_goal(goal_id)


## Register an advisory behavior option. Options are matched to ranked goal
## actions; they are not executable commands.
func register_npc_behavior_option(npc_id: String, option: Variant) -> bool:
	if not decision_agents.has(npc_id):
		return false
	return decision_agents[npc_id].register_option(option)


## Queue a deterministic interrupt for the NPC's next decision evaluation.
func submit_npc_interrupt(npc_id: String, interrupt: Variant) -> bool:
	if not decision_agents.has(npc_id):
		return false
	return decision_agents[npc_id].submit_interrupt(interrupt)


## Connect live internal needs -> goal ranking -> decision scoring. The
## returned record is advisory only; this method never executes its action,
## moves an actor, writes memory, or appends to the World Event Log.
func propose_npc_decision(npc_id: String, context: Variant = {}) -> Dictionary:
	if not decision_agents.has(npc_id) or not internal_state_agents.has(npc_id):
		return {}
	var state_snapshot: Dictionary = internal_state_agents[npc_id].snapshot()
	var needs: Dictionary = state_snapshot.get("needs", {})
	var ranked_goals: Array = goal_agents[npc_id].prioritize(needs, context)
	return decision_agents[npc_id].decide(needs, ranked_goals, context)


## Threshold crossings are internal observations, never authoritative world events.
func pop_npc_internal_state_events(npc_id: String) -> Array:
	if not internal_state_agents.has(npc_id):
		return []
	return internal_state_agents[npc_id].pop_threshold_events()


## Explicitly record a completed conversation between two co-present NPCs
## (H-005). This is the only path that produces "npc.social.conversation.
## completed" events, so the "shared_conversation" dialogue topic stays
## grounded in an authoritative, mutually remembered fact. Rejected proposals
## mutate nothing.
func record_completed_conversation(participant_ids: Array, summary_topic: String = "") -> Dictionary:
	if participant_ids.size() != 2:
		return {}

	var first_id := str(participant_ids[0])
	var second_id := str(participant_ids[1])
	if first_id.is_empty() or second_id.is_empty() or first_id == second_id:
		return {}
	if not npc_agents.has(first_id) or not npc_agents.has(second_id):
		return {}

	var ordered_ids: Array[String] = [first_id, second_id]
	ordered_ids.sort()
	var first_presence := _npc_presence(ordered_ids[0])
	var second_presence := _npc_presence(ordered_ids[1])
	var location_id := str(first_presence.get("location_id", ""))
	if location_id.is_empty() or location_id != str(second_presence.get("location_id", "")):
		return {}

	var day := int(clock.day)
	var minute := int(clock.minute_of_day)
	var event_id := "d%d_m%d_social_conversation_completed_%s_%s" % [day, minute, ordered_ids[0], ordered_ids[1]]
	var event := {
		"event_id": event_id,
		"event_type": "npc.social.conversation.completed",
		"day": day,
		"minute_of_day": minute,
		"payload": {
			"participant_ids": ordered_ids,
			"location_id": location_id,
			"summary_topic": str(summary_topic),
			"presence_statuses": [str(first_presence.get("status", "")), str(second_presence.get("status", ""))],
		}
	}
	if not event_log.append_event(event):
		return {}

	var stored_event: Dictionary = event_log.get_event(event_id)
	for npc_id in ordered_ids:
		memory_agents[npc_id].observe_event(stored_event, "witnessed", 1.0)
	return stored_event


func record_social_encounter(participant_ids: Array, distance_m: float) -> Dictionary:
	if participant_ids.size() != 2 or not is_finite(distance_m):
		return {}
	if distance_m < 0.0 or distance_m > 2.5:
		return {}

	var first_id := str(participant_ids[0])
	var second_id := str(participant_ids[1])
	if first_id.is_empty() or second_id.is_empty() or first_id == second_id:
		return {}
	if not npc_agents.has(first_id) or not npc_agents.has(second_id):
		return {}

	var ordered_ids: Array[String] = [first_id, second_id]
	ordered_ids.sort()
	# Encounters are valid only when both participants are present at the same
	# location. Scheduled destinations are not physical presence: a moving NPC
	# is in transit and present nowhere, and two different destinations must
	# never be recorded as one shared encounter.
	var first_presence := _npc_presence(ordered_ids[0])
	var second_presence := _npc_presence(ordered_ids[1])
	var first_location := str(first_presence.get("location_id", ""))
	var second_location := str(second_presence.get("location_id", ""))
	if first_location.is_empty() or second_location.is_empty() or first_location != second_location:
		return {}
	var first_scheduled := str(npc_agents[ordered_ids[0]].snapshot().get("location_id", ""))
	var second_scheduled := str(npc_agents[ordered_ids[1]].snapshot().get("location_id", ""))

	var day := int(clock.day)
	var minute := int(clock.minute_of_day)
	var event_id := "d%d_m%d_social_encounter_%s_%s" % [day, minute, ordered_ids[0], ordered_ids[1]]
	var event := {
		"event_id": event_id,
		"event_type": "npc.social.encounter",
		"day": day,
		"minute_of_day": minute,
		"payload": {
			"participant_ids": ordered_ids,
			"distance_m": distance_m,
			"location_ids": [first_location, second_location],
			"scheduled_location_ids": [first_scheduled, second_scheduled],
			"presence_statuses": [str(first_presence.get("status", "")), str(second_presence.get("status", ""))],
		}
	}
	if not event_log.append_event(event):
		return {}

	var stored_event: Dictionary = event_log.get_event(event_id)
	for npc_id in ordered_ids:
		memory_agents[npc_id].observe_event(stored_event, "witnessed", 1.0)
	return stored_event


func attempt_social_interaction(initiator_id: String, target_id: String, intent: String, distance_m: float) -> Dictionary:
	## Authoritative interaction path. Returns a result contract that separates
	## the social decision from the committed event:
	##   decision          Dictionary - the raw social agent decision ({} when the
	##                     context was invalid before evaluation)
	##   decision_status   String - "accepted" | "declined" | "ignored" | "blocked" | ""
	##                     ("" means the interaction was never evaluated)
	##   committed_event   Dictionary - non-empty only when an event actually
	##                     entered the world event log
	##   cooldown_required bool - true only for committed outcomes
	## Only committed events mutate authoritative state; blocked or invalid
	## attempts never create events or memories and never require cooldown.
	var result := {
		"decision": {},
		"decision_status": "",
		"committed_event": {},
		"cooldown_required": false,
	}
	if not npc_agents.has(initiator_id) or not npc_agents.has(target_id):
		return result
	var initiator_state: Dictionary = npc_agents[initiator_id].snapshot()
	var target_state: Dictionary = npc_agents[target_id].snapshot()
	initiator_state["presence"] = _npc_presence(initiator_id)
	target_state["presence"] = _npc_presence(target_id)
	var decision: Dictionary = social_agent.evaluate_interaction(
		initiator_id,
		initiator_state,
		target_id,
		target_state,
		intent,
		distance_m,
		social_profiles.get(initiator_id, {}),
		social_profiles.get(target_id, {})
	)
	if decision.is_empty():
		return result
	result["decision"] = decision
	var status := str(decision.get("status", ""))
	result["decision_status"] = status
	if status == "blocked":
		return result

	var day := int(clock.day)
	var minute := int(clock.minute_of_day)
	var event_id := "d%d_m%d_social_%s_%s_%s_%s" % [day, minute, intent, initiator_id, target_id, status]
	var event := {
		"event_id": event_id,
		"event_type": "npc.social.interaction.%s" % status,
		"day": day,
		"minute_of_day": minute,
		"payload": decision.duplicate(true),
	}
	if not event_log.append_event(event):
		# A duplicate outcome id (same pair, intent, status, and minute) is not
		# a second world fact; the decision stays informational only.
		return result

	var stored_event: Dictionary = event_log.get_event(event_id)
	for npc_id in [initiator_id, target_id]:
		memory_agents[npc_id].observe_event(stored_event, "witnessed", 1.0)
	result["committed_event"] = stored_event
	result["cooldown_required"] = true
	return result