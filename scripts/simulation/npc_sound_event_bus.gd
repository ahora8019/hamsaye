extends RefCounted
class_name HamsayeNpcSoundEventBus

## Short-lived acoustic observations. This bus is intentionally not the
## authoritative world event log and never writes to NPC memory.
const MAX_ACTIVE_EVENTS: int = 128
const MAX_DURATION_SECONDS: float = 5.0

var _events: Array[Dictionary] = []
var _next_sequence: int = 1


func emit_sound(
	source_id: String,
	position: Vector3,
	loudness: float,
	sound_type: String,
	now_seconds: float,
	duration_seconds: float = 0.8
) -> Dictionary:
	var clean_source := source_id.strip_edges()
	var clean_type := sound_type.strip_edges()
	if clean_source.is_empty() or clean_type.is_empty():
		return {}
	if not _is_finite_vector3(position):
		return {}
	if not is_finite(loudness) or loudness <= 0.0 or loudness > 1.0:
		return {}
	if not is_finite(now_seconds) or now_seconds < 0.0:
		return {}
	if not is_finite(duration_seconds) or duration_seconds <= 0.0 or duration_seconds > MAX_DURATION_SECONDS:
		return {}
	var expires_at := now_seconds + duration_seconds
	if not is_finite(expires_at):
		return {}

	_prune_expired(now_seconds)
	var sound_id := "sound_%06d" % _next_sequence
	_next_sequence += 1
	var event := {
		"sound_id": sound_id,
		"source_id": clean_source,
		"position": position,
		"loudness": loudness,
		"sound_type": clean_type,
		"emitted_at_seconds": now_seconds,
		"expires_at_seconds": expires_at,
	}
	_events.append(event)
	while _events.size() > MAX_ACTIVE_EVENTS:
		_events.pop_front()
	return event.duplicate(true)


func get_active_events(now_seconds: float) -> Array:
	if not is_finite(now_seconds) or now_seconds < 0.0:
		return []
	_prune_expired(now_seconds)
	return _events.duplicate(true)


func clear() -> void:
	_events.clear()
	_next_sequence = 1


func _prune_expired(now_seconds: float) -> void:
	for index in range(_events.size() - 1, -1, -1):
		if float(_events[index].get("expires_at_seconds", 0.0)) <= now_seconds:
			_events.remove_at(index)


func _is_finite_vector3(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)
