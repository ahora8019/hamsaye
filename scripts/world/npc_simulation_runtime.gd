extends Node
class_name HamsayeNpcSimulationRuntime
## Owns the single authoritative simulation world for every NPC in this slice.

const SimulationWorld = preload("res://scripts/simulation/simulation_world.gd")
const SocialAgent = preload("res://scripts/simulation/npc_social_interaction_agent.gd")
const SocialIntentScheduler = preload("res://scripts/simulation/npc_social_intent_scheduler.gd")
const DialogueContextAgent = preload("res://scripts/simulation/npc_dialogue_context_agent.gd")

## H-001: bodies further than this from their scheduled destination anchor are
## considered in transit and cannot commit social events.
const SCHEDULED_LOCATION_TOLERANCE_METERS: float = 3.0

@export var automatic_schedule: bool = true
@export var real_seconds_per_simulation_minute: float = 1.0

var simulation_world
var route_graph: Node
var actors: Dictionary = {}
var _minute_accumulator: float = 0.0
var _social_agent = SocialAgent.new()
var _social_intent_scheduler = SocialIntentScheduler.new()
var _dialogue_context_agent = DialogueContextAgent.new()
var _last_encounter_minute_by_pair: Dictionary = {}
var _last_interaction_minute_by_key: Dictionary = {}
const SOCIAL_ENCOUNTER_COOLDOWN_MINUTES: int = 30


func _ready() -> void:
	if route_graph == null and get_parent() != null:
		route_graph = get_parent().get_node_or_null("LocationRouteGraph")


func configure(npc_definitions: Array, start_day: int = 1, start_minute_of_day: int = 420) -> void:
	simulation_world = SimulationWorld.new(npc_definitions, start_day, start_minute_of_day)


func register_actor(actor: Node) -> bool:
	if simulation_world == null or actor == null:
		return false
	var npc_id := str(actor.get("npc_id"))
	if npc_id.is_empty() or not simulation_world.npc_agents.has(npc_id):
		return false
	if actors.has(npc_id):
		return false
	actors[npc_id] = actor
	actor.apply_npc_snapshot(get_npc_snapshot(npc_id), true)
	return true


func unregister_actor(npc_id: String) -> void:
	actors.erase(npc_id)


func get_npc_snapshot(npc_id: String) -> Dictionary:
	if simulation_world == null:
		return {}
	for npc_state in simulation_world.snapshot().get("npcs", []):
		if str(npc_state.get("npc_id", "")) == npc_id:
			return npc_state
	return {}


func advance_minutes(delta_minutes: int) -> Array:
	if simulation_world == null or delta_minutes <= 0:
		return []
	var events: Array = simulation_world.advance_minutes(delta_minutes)
	_dispatch_snapshot()
	events.append_array(evaluate_social_proximity())
	events.append_array(evaluate_autonomous_social_intents())
	return events


func _process(delta: float) -> void:
	if not automatic_schedule or simulation_world == null:
		return
	_minute_accumulator += delta
	var seconds_per_minute := maxf(real_seconds_per_simulation_minute, 0.05)
	while _minute_accumulator >= seconds_per_minute:
		_minute_accumulator -= seconds_per_minute
		advance_minutes(1)


func _dispatch_snapshot() -> void:
	if simulation_world == null:
		return
	var snapshot: Dictionary = simulation_world.snapshot()
	for npc_state in snapshot.get("npcs", []):
		var npc_id := str(npc_state.get("npc_id", ""))
		if actors.has(npc_id):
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
			# H-001: schedule destinations are not proof of arrival. Both bodies must
			# physically stand at their shared scheduled location before any encounter
			# is proposed; NPCs still in transit are skipped.
			if not _is_at_scheduled_location(first_id, first_body) or not _is_at_scheduled_location(second_id, second_body):
				continue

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
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var engaged_npcs: Dictionary = {}

	for first_index in range(npc_ids.size()):
		for second_index in range(first_index + 1, npc_ids.size()):
			var first_id := str(npc_ids[first_index])
			var second_id := str(npc_ids[second_index])
			if engaged_npcs.has(first_id) or engaged_npcs.has(second_id):
				continue
			var first_state: Dictionary = get_npc_snapshot(first_id)
			var second_state: Dictionary = get_npc_snapshot(second_id)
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

			var event: Dictionary = request_social_interaction(
				str(proposal.get("initiator_id", "")),
				str(proposal.get("target_id", "")),
				str(proposal.get("intent", ""))
			)
			if event.is_empty():
				continue
			engaged_npcs[first_id] = true
			engaged_npcs[second_id] = true
			created_events.append(event)

	return created_events


func build_dialogue_context(initiator_id: String, target_id: String, intent: String) -> Dictionary:
	if simulation_world == null or not actors.has(initiator_id) or not actors.has(target_id):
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
		absolute_minute
	)


func request_social_interaction(initiator_id: String, target_id: String, intent: String) -> Dictionary:
	if simulation_world == null or not actors.has(initiator_id) or not actors.has(target_id):
		return {}
	if initiator_id == target_id:
		return {}

	var initiator_body := actors[initiator_id].get_node_or_null("Body") as Node3D
	var target_body := actors[target_id].get_node_or_null("Body") as Node3D
	if initiator_body == null or target_body == null:
		return {}
	# H-001: both bodies must physically stand at their shared scheduled location;
	# being merely close to each other while in transit is not a valid interaction site.
	if not _is_at_scheduled_location(initiator_id, initiator_body) or not _is_at_scheduled_location(target_id, target_body):
		return {}
	var offset := Vector2(initiator_body.global_position.x - target_body.global_position.x, initiator_body.global_position.z - target_body.global_position.z)
	var distance_m := offset.length()
	if not is_finite(distance_m) or distance_m > SocialAgent.PROXIMITY_RADIUS_METERS:
		return {}

	var cooldown_key := "%s|%s|%s" % [initiator_id, target_id, intent]
	var clock_state: Dictionary = simulation_world.clock.snapshot()
	var absolute_minute := (int(clock_state.get("day", 1)) - 1) * 1440 + int(clock_state.get("minute_of_day", 0))
	var last_minute := int(_last_interaction_minute_by_key.get(cooldown_key, -1000000))
	if absolute_minute - last_minute < 5:
		return {}

	# H-002: only committed events advance cooldowns or reach callers. Blocked
	# decisions stay decisions and are never mistaken for committed events.
	var result: Dictionary = simulation_world.attempt_social_interaction(initiator_id, target_id, intent, distance_m)
	if str(result.get("kind", "")) != "event":
		return {}
	var event: Dictionary = result.get("event", {})
	if event.is_empty():
		return {}
	_last_interaction_minute_by_key[cooldown_key] = absolute_minute
	return event


## H-001: a body counts as "at" its scheduled location only when it physically
## stands within tolerance of that location's route-graph anchor. Fails closed
## when the route graph is unavailable or the NPC has no active scheduled location.
func _is_at_scheduled_location(npc_id: String, body: Node3D) -> bool:
	if route_graph == null or body == null:
		return false
	var scheduled_location := str(get_npc_snapshot(npc_id).get("location_id", ""))
	if scheduled_location.is_empty() or not route_graph.has_location(scheduled_location):
		return false
	var offset: Vector3 = body.global_position - route_graph.get_location_position(scheduled_location)
	offset.y = 0.0
	if not is_finite(offset.x) or not is_finite(offset.z):
		return false
	return offset.length() <= SCHEDULED_LOCATION_TOLERANCE_METERS
