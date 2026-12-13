extends RefCounted
class_name HamsayeNpcPerceptionEvidenceAgent

## Bounded, short-lived sensory evidence owned by one NPC. This is not a
## long-term memory and does not assert that a sound's implied event occurred.
const MAX_ACTIVE_EVIDENCE: int = 64
const DEFAULT_TTL_SECONDS: float = 12.0
const MAX_TTL_SECONDS: float = 60.0

var npc_id: String
var _evidence: Array[Dictionary] = []
var _seen_sound_ids: Dictionary = {}


func _init(owner_npc_id: String) -> void:
	npc_id = owner_npc_id.strip_edges()


func observe_hearing(
	observation: Dictionary,
	observed_at_seconds: float,
	ttl_seconds: float = DEFAULT_TTL_SECONDS
) -> bool:
	if npc_id.is_empty():
		return false
	if not is_finite(observed_at_seconds) or observed_at_seconds < 0.0:
		return false
	if not is_finite(ttl_seconds) or ttl_seconds <= 0.0 or ttl_seconds > MAX_TTL_SECONDS:
		return false
	var expires_at := observed_at_seconds + ttl_seconds
	if not is_finite(expires_at):
		return false

	var sound_id_value: Variant = observation.get("sound_id")
	var source_id_value: Variant = observation.get("source_id")
	var sound_type_value: Variant = observation.get("sound_type", "unknown")
	var distance_value: Variant = observation.get("distance_m")
	var loudness_value: Variant = observation.get("received_loudness")
	var position_value: Variant = observation.get("position")
	var occluded_value: Variant = observation.get("occluded")
	if not sound_id_value is String or not source_id_value is String or not sound_type_value is String:
		return false
	if not distance_value is float and not distance_value is int:
		return false
	if not loudness_value is float and not loudness_value is int:
		return false
	if not position_value is Vector3 or not occluded_value is bool:
		return false

	var sound_id: String = sound_id_value.strip_edges()
	var source_id: String = source_id_value.strip_edges()
	var sound_type: String = sound_type_value.strip_edges()
	var distance_m := float(distance_value)
	var received_loudness := float(loudness_value)
	var position: Vector3 = position_value
	if sound_id.is_empty() or source_id.is_empty() or source_id == npc_id or sound_type.is_empty():
		return false
	if _seen_sound_ids.has(sound_id):
		return false
	if not is_finite(distance_m) or distance_m < 0.0:
		return false
	if not is_finite(received_loudness) or received_loudness <= 0.0 or received_loudness > 1.0:
		return false
	if not _is_finite_vector3(position):
		return false

	_prune_expired(observed_at_seconds)
	var record := {
		"evidence_type": "auditory_observation",
		"observer_id": npc_id,
		"sound_id": sound_id,
		"source_id": source_id,
		"sound_type": sound_type,
		"distance_m": distance_m,
		"received_loudness": received_loudness,
		"occluded": occluded_value,
		"position": position,
		"observed_at_seconds": observed_at_seconds,
		"expires_at_seconds": expires_at,
	}
	_evidence.append(record)
	_seen_sound_ids[sound_id] = true
	while _evidence.size() > MAX_ACTIVE_EVIDENCE:
		var removed: Dictionary = _evidence.pop_front()
		_seen_sound_ids.erase(str(removed.get("sound_id", "")))
	return true


func get_active_evidence(now_seconds: float) -> Array:
	if not is_finite(now_seconds) or now_seconds < 0.0:
		return []
	_prune_expired(now_seconds)
	var result: Array = _evidence.duplicate(true)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("sound_id", "")) < str(b.get("sound_id", ""))
	)
	return result


func clear() -> void:
	_evidence.clear()
	_seen_sound_ids.clear()


func size() -> int:
	return _evidence.size()


func _prune_expired(now_seconds: float) -> void:
	for index in range(_evidence.size() - 1, -1, -1):
		var record: Dictionary = _evidence[index]
		if float(record.get("expires_at_seconds", 0.0)) <= now_seconds:
			_seen_sound_ids.erase(str(record.get("sound_id", "")))
			_evidence.remove_at(index)


func _is_finite_vector3(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)
