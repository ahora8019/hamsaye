extends Node
class_name HamsayeLocationRouteGraph
## Lightweight deterministic pedestrian route graph for the first playable slice.
## Positions are provisional world-space destination anchors, not final navigation meshes.

const LOCATION_POSITIONS: Dictionary = {
	"school": Vector3(0.0, 0.0, -8.0),
	"residential": Vector3(-12.0, 0.0, -2.0),
	"cafe": Vector3(17.0, 0.0, 14.0),
	"bookshop": Vector3(26.0, 0.0, 14.0),
	"park": Vector3(18.0, 0.0, -25.0)
}

const ROUTES: Dictionary = {
	"school": ["residential", "park"],
	"residential": ["school", "cafe"],
	"cafe": ["residential", "bookshop"],
	"bookshop": ["cafe", "park"],
	"park": ["bookshop", "school"]
}


func has_location(location_id: String) -> bool:
	return LOCATION_POSITIONS.has(location_id)


func get_location_position(location_id: String) -> Vector3:
	return LOCATION_POSITIONS.get(location_id, Vector3.ZERO)


## Returns a location only when the physical body is within the arrival radius
## of its world anchor. A schedule target alone never establishes presence.
func get_location_at_position(position: Vector3, arrival_radius: float = 1.25) -> String:
	if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
		return ""
	if not is_finite(arrival_radius) or arrival_radius < 0.0:
		return ""
	var location_ids: Array = LOCATION_POSITIONS.keys()
	location_ids.sort()
	for location_value in location_ids:
		var location_id := str(location_value)
		var anchor: Vector3 = LOCATION_POSITIONS[location_id]
		var offset := Vector2(position.x - anchor.x, position.z - anchor.z)
		if offset.length() <= arrival_radius:
			return location_id
	return ""


func get_neighbors(location_id: String) -> Array:
	if not has_location(location_id):
		return []
	return ROUTES.get(location_id, []).duplicate()


func find_route(origin_id: String, destination_id: String) -> Array:
	if not has_location(origin_id) or not has_location(destination_id):
		return []
	if origin_id == destination_id:
		return [origin_id]

	var frontier: Array[String] = [origin_id]
	var visited: Dictionary = {origin_id: true}
	var previous: Dictionary = {}

	while not frontier.is_empty():
		var current_id: String = frontier.pop_front()
		for neighbor_value in get_neighbors(current_id):
			var neighbor_id := str(neighbor_value)
			if visited.has(neighbor_id):
				continue
			visited[neighbor_id] = true
			previous[neighbor_id] = current_id
			if neighbor_id == destination_id:
				return _reconstruct_route(previous, origin_id, destination_id)
			frontier.append(neighbor_id)

	return []


func _reconstruct_route(previous: Dictionary, origin_id: String, destination_id: String) -> Array:
	var reversed_route: Array[String] = [destination_id]
	var current_id := destination_id
	while current_id != origin_id:
		if not previous.has(current_id):
			return []
		current_id = str(previous[current_id])
		reversed_route.append(current_id)
	reversed_route.reverse()
	return reversed_route
