extends RefCounted
class_name HamsayeNpcSocialInteractionAgent
## Creates deterministic proximity proposals; it never mutates authoritative world state.

const PROXIMITY_RADIUS_METERS: float = 2.5


## Shared presence contract resolver. NPC state snapshots carry a "presence"
## dictionary produced by the simulation world ("observed_at_location",
## "in_transit", or "unverified"). States without presence fall back to their
## scheduled location id, preserving the behaviour of tests and callers that
## build state dictionaries directly. A future perception or location-resolver
## layer only needs to feed the world's observed-location registry; this
## resolution rule stays the single seam to replace.
static func resolve_presence_location(state: Dictionary) -> String:
	var presence_value = state.get("presence", {})
	if presence_value is Dictionary and not presence_value.is_empty():
		if str(presence_value.get("status", "")) != "observed_at_location":
			return ""
		return str(presence_value.get("location_id", ""))
	return str(state.get("location_id", ""))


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


const ALLOWED_INTENTS: Array[String] = ["greeting", "brief_question", "invite_to_talk"]


func evaluate_interaction(
	initiator_id: String,
	initiator_state: Dictionary,
	target_id: String,
	target_state: Dictionary,
	intent: String,
	distance_m: float,
	initiator_profile: Dictionary = {},
	target_profile: Dictionary = {}
) -> Dictionary:
	if initiator_id.is_empty() or target_id.is_empty() or initiator_id == target_id:
		return {}
	if not ALLOWED_INTENTS.has(intent) or not is_finite(distance_m):
		return {}
	if distance_m < 0.0 or distance_m > PROXIMITY_RADIUS_METERS:
		return {}

	# Presence locations, not scheduled destinations, decide whether two NPCs
	# share one interaction site. An NPC that is in transit is present nowhere.
	var initiator_location := resolve_presence_location(initiator_state)
	var target_location := resolve_presence_location(target_state)
	if initiator_location.is_empty() or initiator_location != target_location:
		return {}

	var initiator_availability := str(initiator_state.get("social_availability", "available"))
	var target_availability := str(target_state.get("social_availability", "available"))
	if initiator_availability != "available" or target_availability != "available":
		return _decision("blocked", "participant_busy", initiator_id, target_id, intent, distance_m, initiator_location)

	if _contains_intent(initiator_profile.get("blocked_intents", []), intent):
		return _decision("blocked", "initiator_boundary", initiator_id, target_id, intent, distance_m, initiator_location)
	if _contains_intent(target_profile.get("blocked_intents", []), intent):
		return _decision("blocked", "target_boundary", initiator_id, target_id, intent, distance_m, initiator_location)

	var response_policy := str(target_profile.get("response_policy", "accept"))
	if response_policy == "decline":
		return _decision("declined", "target_declined", initiator_id, target_id, intent, distance_m, initiator_location)
	if response_policy == "ignore":
		return _decision("ignored", "target_did_not_respond", initiator_id, target_id, intent, distance_m, initiator_location)
	if response_policy != "accept":
		return _decision("blocked", "invalid_response_policy", initiator_id, target_id, intent, distance_m, initiator_location)
	return _decision("accepted", "target_accepted", initiator_id, target_id, intent, distance_m, initiator_location)


func _contains_intent(value: Variant, intent: String) -> bool:
	if not value is Array:
		return false
	return value.has(intent)


func _decision(status: String, reason: String, initiator_id: String, target_id: String, intent: String, distance_m: float, location_id: String) -> Dictionary:
	return {
		"status": status,
		"reason": reason,
		"initiator_id": initiator_id,
		"target_id": target_id,
		"intent": intent,
		"distance_m": distance_m,
		"location_id": location_id,
	}
