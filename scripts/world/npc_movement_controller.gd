extends CharacterBody3D
class_name HamsayeNpcMovementController
## Semantic destinations come from the route graph. In a live world, each
## route segment is followed with NavigationAgent3D; isolated unit tests may
## use the explicit waypoint fallback when no navigation region is configured.

@export var move_speed: float = 2.4
@export var arrival_radius: float = 0.65
@export var gravity: float = 18.0

const MAX_STUCK_REPATHS: int = 2
const STUCK_TIMEOUT_SECONDS: float = 2.5
const MIN_PROGRESS_DISTANCE: float = 0.12
const MAX_UNREACHABLE_FRAMES: int = 3

var route_graph: Node
var waypoints: Array[Vector3] = []
var waypoint_index: int = 0
var navigation_region: NavigationRegion3D
var navigation_agent: NavigationAgent3D
var navigation_required: bool = false
var navigation_failed: bool = false
var navigation_failure_reason: String = ""
var navigation_arrived: bool = false
var navigation_repath_count: int = 0

var _navigation_pending: bool = false
var _navigation_active: bool = false
var _navigation_query_started: bool = false
var _unreachable_frames: int = 0
var _stuck_elapsed: float = 0.0
var _last_progress_position: Vector3 = Vector3.ZERO


func _ready() -> void:
	# NavigationAgent3D reads the transform of its immediate Node3D parent.
	# Keep the CharacterBody origin at capsule center for physics/perception,
	# but place the pathfinding query origin at the capsule feet on the NavMesh.
	var navigation_anchor := Node3D.new()
	navigation_anchor.name = "NavigationAnchor"
	navigation_anchor.position = _get_navigation_anchor_offset()
	add_child(navigation_anchor)

	navigation_agent = NavigationAgent3D.new()
	navigation_agent.name = "NavigationAgent3D"
	navigation_agent.path_desired_distance = 0.35
	navigation_agent.target_desired_distance = maxf(arrival_radius, 0.1)
	navigation_agent.radius = 0.35
	navigation_agent.height = 1.8
	navigation_agent.max_speed = move_speed
	# RVO avoidance is intentionally off until crowd profiling justifies its
	# per-agent cost. CharacterBody3D collision remains authoritative.
	navigation_agent.avoidance_enabled = false
	navigation_anchor.add_child(navigation_agent)


func _get_navigation_anchor_offset() -> Vector3:
	var collision_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision_shape == null or collision_shape.shape == null:
		return Vector3(0.0, -0.9, 0.0)

	var offset := collision_shape.position
	if collision_shape.shape is CapsuleShape3D:
		offset.y -= (collision_shape.shape as CapsuleShape3D).height * 0.5
	elif collision_shape.shape is BoxShape3D:
		offset.y -= (collision_shape.shape as BoxShape3D).size.y * 0.5
	elif collision_shape.shape is SphereShape3D:
		offset.y -= (collision_shape.shape as SphereShape3D).radius
	elif collision_shape.shape is CylinderShape3D:
		offset.y -= (collision_shape.shape as CylinderShape3D).height * 0.5
	else:
		offset.y -= 0.9
	return offset


func configure_navigation(region: NavigationRegion3D) -> void:
	if region == navigation_region:
		return
	navigation_region = region
	navigation_required = region != null
	if navigation_required and waypoint_index < waypoints.size():
		# The world-root region may be added deferred while the FirstSlice
		# scene is building. Preserve the active semantic destination and
		# upgrade it from fallback locomotion to NavigationAgent3D.
		_navigation_pending = true
		_navigation_active = false
		_navigation_query_started = false


func is_using_navigation_agent() -> bool:
	return navigation_required and navigation_agent != null and navigation_region != null


func set_destination(destination: Dictionary) -> bool:
	_clear_destination()
	if not bool(destination.get("valid", false)) or route_graph == null:
		return false

	var target_value = destination.get("target_position")
	if not target_value is Vector3:
		return false

	var route_value = destination.get("route", [])
	if route_value is Array and not route_value.is_empty():
		for location_value in route_value:
			var location_id := str(location_value)
			if not route_graph.has_location(location_id):
				_clear_destination()
				return false
			waypoints.append(route_graph.get_location_position(location_id))
	else:
		waypoints.append(target_value)

	# The first route node is commonly the NPC's current location.
	_advance_reached_waypoints()
	if waypoints.is_empty() or waypoint_index >= waypoints.size():
		return false

	if navigation_required:
		_navigation_pending = true
		_try_start_navigation()
		# A valid semantic destination is accepted even while the world bake
		# is pending. No waypoint fallback is used in a live navigation world.
		return true
	return true


func clear_destination() -> void:
	_clear_destination()


func get_desired_velocity() -> Vector3:
	if navigation_required:
		return Vector3(velocity.x, 0.0, velocity.z)
	_advance_reached_waypoints()
	if waypoint_index >= waypoints.size():
		return Vector3.ZERO

	var offset: Vector3 = waypoints[waypoint_index] - global_position
	offset.y = 0.0
	if offset.length() <= arrival_radius:
		_advance_reached_waypoints()
		if waypoint_index >= waypoints.size():
			return Vector3.ZERO
		offset = waypoints[waypoint_index] - global_position
		offset.y = 0.0

	if offset.length_squared() <= 0.0001:
		return Vector3.ZERO
	return offset.normalized() * maxf(move_speed, 0.0)


func _physics_process(delta: float) -> void:
	var desired_velocity := Vector3.ZERO
	if navigation_required:
		desired_velocity = _get_navigation_desired_velocity(delta)
	else:
		desired_velocity = get_desired_velocity()

	_apply_movement_velocity(desired_velocity, delta)


func _get_navigation_desired_velocity(delta: float) -> Vector3:
	if _navigation_pending and not _navigation_active:
		_try_start_navigation()
	if not _navigation_active or navigation_agent == null:
		return Vector3.ZERO

	var next_position := Vector3.ZERO
	if not _navigation_query_started:
		# First call after a target change requests/updates the path.
		next_position = navigation_agent.get_next_path_position()
		_navigation_query_started = true
	else:
		if navigation_agent.is_navigation_finished():
			if navigation_agent.is_target_reachable():
				var horizontal_target_offset: Vector3 = waypoints[waypoint_index] - global_position
				horizontal_target_offset.y = 0.0
				if horizontal_target_offset.length() <= arrival_radius:
					_advance_navigation_waypoint()
				else:
					_unreachable_frames += 1
					if _unreachable_frames > MAX_UNREACHABLE_FRAMES:
						_fail_navigation("finished_outside_arrival_radius")
				return Vector3.ZERO
			else:
				_unreachable_frames += 1
				if _unreachable_frames > MAX_UNREACHABLE_FRAMES:
					_fail_navigation("unreachable_segment")
				return Vector3.ZERO
			if not _navigation_active:
				return Vector3.ZERO
			# A new route segment was assigned; query it on the next physics frame.
			return Vector3.ZERO
		next_position = navigation_agent.get_next_path_position()

	var offset := next_position - global_position
	offset.y = 0.0
	if offset.length_squared() <= 0.0001:
		_unreachable_frames += 1
		if _unreachable_frames > MAX_UNREACHABLE_FRAMES and navigation_agent.get_current_navigation_path().size() <= 1:
			_fail_navigation("empty_navigation_path")
		return Vector3.ZERO

	var desired := offset.normalized() * maxf(move_speed, 0.0)
	_update_stuck_state(delta, desired)
	return desired


func _try_start_navigation() -> bool:
	if not navigation_required or navigation_region == null or navigation_agent == null:
		return false
	if not bool(navigation_region.get("is_navigation_ready")):
		return false
	var map := navigation_agent.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) <= 0:
		return false
	if waypoint_index >= waypoints.size():
		_fail_navigation("missing_route_segment")
		return false

	_navigation_pending = false
	_navigation_active = true
	_navigation_query_started = false
	_unreachable_frames = 0
	_stuck_elapsed = 0.0
	_last_progress_position = global_position
	navigation_agent.target_position = waypoints[waypoint_index]
	return true


func _advance_navigation_waypoint() -> void:
	waypoint_index += 1
	_unreachable_frames = 0
	_navigation_query_started = false
	_stuck_elapsed = 0.0
	_last_progress_position = global_position
	if waypoint_index >= waypoints.size():
		_navigation_active = false
		_navigation_pending = false
		navigation_arrived = true
		return
	navigation_agent.target_position = waypoints[waypoint_index]


func _update_stuck_state(delta: float, desired_velocity: Vector3) -> void:
	if global_position.distance_to(_last_progress_position) >= MIN_PROGRESS_DISTANCE:
		_last_progress_position = global_position
		_stuck_elapsed = 0.0
		return
	if desired_velocity.length_squared() <= 0.01:
		return
	_stuck_elapsed += delta
	if _stuck_elapsed < STUCK_TIMEOUT_SECONDS:
		return
	if navigation_repath_count < MAX_STUCK_REPATHS and waypoint_index < waypoints.size():
		navigation_repath_count += 1
		_stuck_elapsed = 0.0
		_navigation_query_started = false
		_last_progress_position = global_position
		navigation_agent.target_position = waypoints[waypoint_index]
		return
	_fail_navigation("stuck")


func _apply_movement_velocity(desired_velocity: Vector3, delta: float) -> void:
	var horizontal_direction := Vector2(desired_velocity.x, desired_velocity.z)
	if horizontal_direction.length_squared() > 0.0001:
		var target_yaw := atan2(-desired_velocity.x, -desired_velocity.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(delta * 8.0, 1.0))
	velocity.x = desired_velocity.x
	velocity.z = desired_velocity.z
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()


func _advance_reached_waypoints() -> void:
	while waypoint_index < waypoints.size():
		var offset: Vector3 = waypoints[waypoint_index] - global_position
		offset.y = 0.0
		if offset.length() > arrival_radius:
			return
		waypoint_index += 1


func _fail_navigation(reason: String) -> void:
	navigation_failed = true
	navigation_failure_reason = reason
	_navigation_pending = false
	_navigation_active = false
	velocity.x = 0.0
	velocity.z = 0.0


func _clear_destination() -> void:
	waypoints.clear()
	waypoint_index = 0
	navigation_failed = false
	navigation_failure_reason = ""
	navigation_arrived = false
	navigation_repath_count = 0
	_navigation_pending = false
	_navigation_active = false
	_navigation_query_started = false
	_unreachable_frames = 0
	_stuck_elapsed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
