extends Node3D
class_name HamsayeNpcActor
## Minimal scene-level bridge from deterministic schedule state to waypoint locomotion.

const SimulationWorld = preload("res://scripts/simulation/simulation_world.gd")

@export var automatic_schedule: bool = true
@export var real_seconds_per_simulation_minute: float = 1.0

var simulation_world
var route_graph: Node
var location_adapter: Node
var movement_controller: CharacterBody3D
var current_location_id: String = "school"
var _minute_accumulator: float = 0.0


func _ready() -> void:
	var slice := get_parent()
	route_graph = slice.get_node_or_null("LocationRouteGraph")
	location_adapter = slice.get_node_or_null("NpcLocationAdapter")
	movement_controller = get_node_or_null("Body") as CharacterBody3D

	if route_graph == null or location_adapter == null or movement_controller == null:
		push_error("NPC actor requires a route graph, location adapter, and Body controller.")
		set_process(false)
		return

	movement_controller.route_graph = route_graph
	movement_controller.global_position = global_position + Vector3(0.0, 0.9, 0.0)
	simulation_world = SimulationWorld.new([
		{
			"npc_id": "mina",
			"schedule": [
				{"activity_id": "morning_at_school", "location_id": "school", "start_minute": 420, "end_minute": 421},
				{"activity_id": "visit_cafe", "location_id": "cafe", "start_minute": 421, "end_minute": 720},
				{"activity_id": "afternoon_at_park", "location_id": "park", "start_minute": 720, "end_minute": 1080},
				{"activity_id": "evening_at_home", "location_id": "residential", "start_minute": 1080, "end_minute": 1440}
			]
		}
	], 1, 420)


func _process(delta: float) -> void:
	if not automatic_schedule or simulation_world == null:
		return
	_minute_accumulator += delta
	var seconds_per_minute := maxf(real_seconds_per_simulation_minute, 0.05)
	while _minute_accumulator >= seconds_per_minute:
		_minute_accumulator -= seconds_per_minute
		advance_schedule_minutes(1)


func advance_schedule_minutes(delta_minutes: int) -> Dictionary:
	if simulation_world == null or delta_minutes <= 0:
		return {}

	simulation_world.advance_minutes(delta_minutes)
	var npc_state: Dictionary = {}
	for candidate in simulation_world.snapshot().get("npcs", []):
		if str(candidate.get("npc_id", "")) == "mina":
			npc_state = candidate
			break

	if npc_state.is_empty():
		return {}
	var destination_id := str(npc_state.get("location_id", ""))
	if destination_id == current_location_id:
		return npc_state

	if destination_id.is_empty():
		movement_controller.clear_destination()
		current_location_id = ""
		return npc_state

	var resolved: Dictionary = location_adapter.resolve_npc_destination(npc_state, current_location_id)
	if not movement_controller.set_destination(resolved):
		push_warning("NPC schedule destination could not be applied: %s" % str(resolved.get("reason", "controller_rejected")))
		return {}

	current_location_id = destination_id
	return npc_state
