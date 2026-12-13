extends Node
class_name HamsayeLocationRouteGraph
## Lightweight deterministic pedestrian route graph for the first playable slice.
## Route anchors are movement targets; authored regions determine physical presence.

const LOCATION_POSITIONS: Dictionary = {
	"school": Vector3(0.0, 0.0, -8.0),
	"residential": Vector3(-12.0, 0.0, -2.0),
	"cafe": Vector3(17.0, 0.0, 14.0),
	"bookshop": Vector3(26.0, 0.0, 14.0),
	"park": Vector3(18.0, 0.0, -25.0)
}

## X/Z region centers and half-extents. Regions describe coarse districts,
## not building interiors or visibility/occlusion.
const LOCATION_REGIONS: Dictionary = {
	"school": {"center": Vector2(0.0, -12.5), "half_extents": Vector2(10.0, 10.0)},
	"residential": {"center": Vector2(-22.5, -7.0), "half_extents": Vector2(10.0, 13.0)},
	"cafe": {"center": Vector2(17.0, 10.5), "half_extents": Vector2(3.5, 7.0)},
	"bookshop": {"center": Vector2(26.0, 10.5), "half_extents": Vector2(3.5, 7.0)},
	"park": {"center": Vector2(23.0, -25.0), "half_extents": Vector2(11.0, 10.0)}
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


## Resolves physical presence from coarse authored district bounds, not from
## proximity to a destination anchor. The tolerance accommodates small actor
## offsets at region edges. If bounds overlap, the nearest region center wins.
func get_location_at_position(position: Vector3, boundary_tolerance: float = 1.25) -> String:
	if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
		return ""
	if not is_finite(boundary_tolerance) or boundary_tolerance < 0.0:
		return ""

	var location_ids: Array = LOCATION_REGIONS.keys()
	location_ids.sort()
	var best_location := ""
	var best_distance_squared := INF
	for location_value in location_ids:
		var location_id := str(location_value)
		var region: Dictionary = LOCATION_REGIONS[location_id]
		var center: Vector2 = region["center"]
		var half_extents: Vector2 = region["half_extents"]
		var offset := Vector2(position.x, position.z) - center
		if absf(offset.x) > half_extents.x + boundary_tolerance:
			continue
		if absf(offset.y) > half_extents.y + boundary_tolerance:
			continue
		var distance_squared := offset.length_squared()
		if distance_squared < best_distance_squared:
			best_distance_squared = distance_squared
			best_location = location_id
	return best_location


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
	var route: Array = [destination_id]
	var current_id := destination_id
	while current_id != origin_id:
		if not previous.has(current_id):
			return []
		current_id = str(previous[current_id])
		route.push_front(current_id)
	return route
