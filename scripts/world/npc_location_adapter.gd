extends Node
class_name HamsayeNpcLocationAdapter
## Bridges schedule snapshots to stable world destinations.
## It resolves targets only; movement and navigation execution remain separate systems.

var route_graph: Node


func resolve_npc_destination(npc_state: Dictionary, origin_location_id: String = "") -> Dictionary:
	var npc_id := str(npc_state.get("npc_id", ""))
	var activity_id := str(npc_state.get("activity_id", ""))
	var destination_id := str(npc_state.get("location_id", ""))

	if npc_id.is_empty() or activity_id.is_empty() or destination_id.is_empty():
		return {"valid": false, "reason": "missing_npc_activity_or_destination"}

	if route_graph == null or not route_graph.has_location(destination_id):
		return {"valid": false, "reason": "unknown_destination"}

	var route: Array = []
	if not origin_location_id.is_empty():
		if not route_graph.has_location(origin_location_id):
			return {"valid": false, "reason": "unknown_origin"}
		route = route_graph.find_route(origin_location_id, destination_id)
		if route.is_empty():
			return {"valid": false, "reason": "destination_unreachable"}

	return {
		"valid": true,
		"npc_id": npc_id,
		"activity_id": activity_id,
		"location_id": destination_id,
		"target_position": route_graph.get_location_position(destination_id),
		"route": route,
	}
