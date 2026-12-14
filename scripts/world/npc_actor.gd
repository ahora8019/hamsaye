extends Node3D
class_name HamsayeNpcActor
## Scene-level presentation bridge for one NPC in the shared simulation runtime.

@export var npc_id: String = ""

var simulation_runtime: Node
var route_graph: Node
var location_adapter: Node
var perception_system: Node
var current_perception: Dictionary = {"visible_npc_ids": [], "observations": {}}
var current_hearing: Dictionary = {"heard_sound_ids": [], "observations": {}}
var _perception_accumulator: float = 0.0
const PERCEPTION_INTERVAL_SECONDS: float = 0.25
const FOOTSTEP_DISTANCE_METERS: float = 1.4
var _footstep_distance_accumulator: float = 0.0
var _last_footstep_position: Vector3 = Vector3.ZERO
var movement_controller: CharacterBody3D
var current_location_id: String = ""
var _reported_presence_location: String = ""
var _action_feedback_label: Label3D
var _action_feedback_remaining: float = 0.0


func _bind_navigation_region() -> void:
	if movement_controller == null or movement_controller.navigation_required:
		return
	var slice := get_parent()
	var world_root := slice.get_parent() if slice != null else null
	if world_root == null:
		return
	var navigation_region := world_root.get_node_or_null("NpcNavigationRegion") as NavigationRegion3D
	if navigation_region != null:
		movement_controller.configure_navigation(navigation_region)


func _ready() -> void:
	var slice := get_parent()
	route_graph = slice.get_node_or_null("LocationRouteGraph")
	location_adapter = slice.get_node_or_null("NpcLocationAdapter")
	perception_system = slice.get_node_or_null("NpcPerceptionSystem")
	simulation_runtime = slice.get_node_or_null("NpcSimulationRuntime")
	movement_controller = get_node_or_null("Body") as CharacterBody3D

	if route_graph == null or location_adapter == null or perception_system == null or simulation_runtime == null or movement_controller == null:
		push_error("NPC actor requires the shared runtime, route graph, location adapter, perception system, and Body controller.")
		set_process(false)
		return

	movement_controller.route_graph = route_graph
	_bind_navigation_region()
	movement_controller.global_position = global_position
	_last_footstep_position = movement_controller.global_position
	if not bool(simulation_runtime.call("register_actor", self)):
		push_error("NPC actor could not register with the shared runtime: %s" % npc_id)


func apply_npc_snapshot(npc_state: Dictionary, initial: bool = false) -> void:
	if npc_state.is_empty() or movement_controller == null:
		return
	_bind_navigation_region()
	var destination_id := str(npc_state.get("location_id", ""))
	if initial:
		current_location_id = destination_id
		_refresh_presence_from_physical_position()
		return
	if destination_id == current_location_id:
		_refresh_presence_from_physical_position()
		return
	# A schedule transition starts travel; the scheduled destination must not be
	# treated as physical presence until the body reaches its route anchor.
	simulation_runtime.call("report_npc_observed_location", npc_id, "")
	_reported_presence_location = ""
	if destination_id.is_empty():
		movement_controller.clear_destination()
		current_location_id = ""
		return

	var resolved: Dictionary = location_adapter.resolve_npc_destination(npc_state, current_location_id)
	if not movement_controller.set_destination(resolved):
		push_warning("NPC schedule destination could not be applied for %s: %s" % [npc_id, str(resolved.get("reason", "controller_rejected"))])
		return
	current_location_id = destination_id


func _physics_process(delta: float) -> void:
	_bind_navigation_region()
	if _action_feedback_remaining > 0.0:
		_action_feedback_remaining = maxf(0.0, _action_feedback_remaining - delta)
		if _action_feedback_remaining <= 0.0 and _action_feedback_label != null:
			_action_feedback_label.visible = false
	_refresh_presence_from_physical_position()
	_emit_footstep_sounds()
	_perception_accumulator += delta
	if _perception_accumulator >= PERCEPTION_INTERVAL_SECONDS:
		_perception_accumulator = fmod(_perception_accumulator, PERCEPTION_INTERVAL_SECONDS)
		_refresh_perception()


## Runtime calls this before registration so the next physical-position
## sample is reported even if the actor was previously unregistered.
func notify_action_committed(action_id: String) -> bool:
	var feedback_text := ""
	match action_id:
		"eat_snack":
			feedback_text = "Eating"
		"rest_in_park":
			feedback_text = "Resting"
		_:
			return false

	if _action_feedback_label == null:
		_action_feedback_label = Label3D.new()
		_action_feedback_label.name = "ActionFeedback"
		_action_feedback_label.position = Vector3(0.0, 2.2, 0.0)
		_action_feedback_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_action_feedback_label.font_size = 48
		_action_feedback_label.outline_size = 8
		add_child(_action_feedback_label)
	_action_feedback_label.text = feedback_text
	_action_feedback_label.visible = true
	_action_feedback_remaining = 2.0
	return true


func reset_presence_report_cache() -> void:
	_reported_presence_location = ""


func get_npc_id() -> String:
	return npc_id


func _refresh_perception() -> void:
	if perception_system == null or movement_controller == null:
		return
	var slice := get_parent()
	var candidates: Array = []
	for child in slice.get_children():
		if child == self or not child.has_method("get_npc_id"):
			continue
		candidates.append(child)
	current_perception = perception_system.call(
		"scan_directional", npc_id, movement_controller, candidates
	)
	var active_sound_events: Array = simulation_runtime.call("get_active_sound_events")
	current_hearing = perception_system.call(
		"scan_hearing", npc_id, movement_controller, active_sound_events
	)
	simulation_runtime.call("record_hearing_observations", npc_id, current_hearing)


func _emit_footstep_sounds() -> void:
	if simulation_runtime == null or movement_controller == null:
		return
	var current_position := movement_controller.global_position
	var offset := current_position - _last_footstep_position
	_last_footstep_position = current_position
	offset.y = 0.0
	var distance_m := offset.length()
	var horizontal_speed := Vector2(movement_controller.velocity.x, movement_controller.velocity.z).length()
	if not is_finite(distance_m) or distance_m <= 0.0001 or horizontal_speed < 0.25:
		return
	_footstep_distance_accumulator += distance_m
	while _footstep_distance_accumulator >= FOOTSTEP_DISTANCE_METERS:
		_footstep_distance_accumulator -= FOOTSTEP_DISTANCE_METERS
		var loudness := clampf(0.35 + horizontal_speed * 0.1, 0.35, 0.7)
		simulation_runtime.call(
			"publish_sound_event", npc_id, current_position, loudness, "footstep", 0.9
		)


func _refresh_presence_from_physical_position() -> void:
	if route_graph == null or simulation_runtime == null or movement_controller == null:
		return
	var observed_location := str(route_graph.call("get_location_at_position", movement_controller.global_position, 1.25))
	if observed_location == _reported_presence_location:
		return
	if bool(simulation_runtime.call("report_npc_observed_location", npc_id, observed_location)):
		_reported_presence_location = observed_location
