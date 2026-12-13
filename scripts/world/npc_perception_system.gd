extends Node
class_name HamsayeNpcPerceptionSystem
## Deterministic, physics-backed line-of-sight queries between NPC actors.
## This first pass is omnidirectional visual awareness; it does not model hearing,
## gaze direction, lighting, stealth, or semantic event understanding.

const DEFAULT_MAX_DISTANCE_M: float = 12.0
const EYE_HEIGHT_M: float = 1.4
const WORLD_COLLISION_MASK: int = 1


func scan(
	observer_id: String,
	observer_body: Node3D,
	candidate_actors: Array,
	max_distance_m: float = DEFAULT_MAX_DISTANCE_M
) -> Dictionary:
	return scan_directional(observer_id, observer_body, candidate_actors, max_distance_m, 360.0)


func scan_directional(
	observer_id: String,
	observer_body: Node3D,
	candidate_actors: Array,
	max_distance_m: float = DEFAULT_MAX_DISTANCE_M,
	field_of_view_degrees: float = 120.0
) -> Dictionary:
	var result := {
		"observer_id": observer_id,
		"visible_npc_ids": [],
		"observations": {},
	}
	if observer_id.is_empty() or observer_body == null or not observer_body.is_inside_tree():
		return result
	if not is_finite(max_distance_m) or max_distance_m <= 0.0:
		return result
	if not is_finite(field_of_view_degrees) or field_of_view_degrees <= 0.0 or field_of_view_degrees > 360.0:
		return result

	var facing_direction := -observer_body.global_basis.z
	facing_direction.y = 0.0
	if field_of_view_degrees < 360.0:
		if facing_direction.length_squared() <= 0.000001:
			return result
		facing_direction = facing_direction.normalized()
	var minimum_facing_dot := cos(deg_to_rad(field_of_view_degrees * 0.5))

	var world := observer_body.get_world_3d()
	if world == null:
		return result
	var space_state := world.direct_space_state
	var observer_position := observer_body.global_position
	var observer_eye := observer_position + Vector3.UP * EYE_HEIGHT_M
	var candidates_by_id: Dictionary = {}

	for candidate_value in candidate_actors:
		if not candidate_value is Node3D:
			continue
		var candidate := candidate_value as Node3D
		if candidate == null or candidate == observer_body:
			continue
		var candidate_id := str(candidate.get("npc_id"))
		if candidate_id.is_empty() or candidate_id == observer_id:
			continue
		candidates_by_id[candidate_id] = candidate

	var visible_ids: Array = candidates_by_id.keys()
	visible_ids.sort()
	var observations: Dictionary = {}
	var detected_ids: Array[String] = []

	for candidate_id_value in visible_ids:
		var candidate_id := str(candidate_id_value)
		var candidate: Node3D = candidates_by_id[candidate_id]
		var target_body := candidate.get_node_or_null("Body") as Node3D
		if target_body == null or not target_body.is_inside_tree():
			continue
		var target_position := target_body.global_position
		var horizontal_offset := Vector2(
			target_position.x - observer_position.x,
			target_position.z - observer_position.z
		)
		var distance_m := horizontal_offset.length()
		if not is_finite(distance_m) or distance_m > max_distance_m:
			continue
		if field_of_view_degrees < 360.0:
			if distance_m <= 0.0001:
				continue
			var target_direction := Vector3(horizontal_offset.x, 0.0, horizontal_offset.y).normalized()
			if facing_direction.dot(target_direction) + 0.00001 < minimum_facing_dot:
				continue
		var target_eye := target_position + Vector3.UP * EYE_HEIGHT_M
		if not _has_line_of_sight(space_state, observer_body, observer_eye, target_eye, target_body):
			continue

		detected_ids.append(candidate_id)
		observations[candidate_id] = {
			"distance_m": distance_m,
			"line_of_sight": true,
		}

	result["visible_npc_ids"] = detected_ids
	result["observations"] = observations
	return result


func _has_line_of_sight(
	space_state: PhysicsDirectSpaceState3D,
	observer_body: Node3D,
	from_position: Vector3,
	to_position: Vector3,
	target_body: Node3D
) -> bool:
	var excluded_rids: Array[RID] = [observer_body.get_rid(), target_body.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(
		from_position,
		to_position,
		WORLD_COLLISION_MASK,
		excluded_rids
	)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()
