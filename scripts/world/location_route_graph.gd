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
