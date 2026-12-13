extends CharacterBody3D
class_name HamsayeNpcMovementController
## Minimal collision-aware waypoint locomotion.
## Route selection is supplied by the location adapter; this controller does not perform pathfinding.

@export var move_speed: float = 2.4
@export var arrival_radius: float = 0.65
@export var gravity: float = 18.0

var route_graph: Node
var waypoints: Array[Vector3] = []
var waypoint_index: int = 0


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
	return not waypoints.is_empty()


func clear_destination() -> void:
	_clear_destination()


func get_desired_velocity() -> Vector3:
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
	var desired_velocity := get_desired_velocity()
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


func _clear_destination() -> void:
	waypoints.clear()
	waypoint_index = 0
	velocity.x = 0.0
	velocity.z = 0.0
