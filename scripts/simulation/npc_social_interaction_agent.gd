extends RefCounted
class_name HamsayeNpcSocialInteractionAgent
## Creates deterministic proximity proposals; it never mutates authoritative world state.

const PROXIMITY_RADIUS_METERS: float = 2.5


func propose_pair(npc_a_id: String, position_a: Vector3, npc_b_id: String, position_b: Vector3) -> Dictionary:
	if npc_a_id.is_empty() or npc_b_id.is_empty() or npc_a_id == npc_b_id:
		return {}
	if not _is_finite_vector(position_a) or not _is_finite_vector(position_b):
		return {}

	var offset := Vector2(position_a.x - position_b.x, position_a.z - position_b.z)
	var distance_m := offset.length()
	if distance_m > PROXIMITY_RADIUS_METERS:
		return {}

	var participants: Array[String] = [npc_a_id, npc_b_id]
	participants.sort()
	return {
		"participant_ids": participants,
		"distance_m": distance_m,
	}


func _is_finite_vector(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)
