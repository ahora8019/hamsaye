extends RefCounted
class_name HamsayeNpcMemoryAgent

const ALLOWED_SOURCES: Array[String] = ["witnessed", "told", "inferred", "public", "performed", "heard"]

var npc_id: String
var _memories: Array[Dictionary] = []
var _event_ids: Dictionary = {}


func _init(owner_npc_id: String) -> void:
	npc_id = owner_npc_id


func observe_event(event: Dictionary, source: String, confidence: float = 1.0) -> bool:
	if not ALLOWED_SOURCES.has(source):
		return false

	var event_id_value = event.get("event_id")
	var event_type_value = event.get("event_type")
	var day_value = event.get("day")
	var minute_value = event.get("minute_of_day")
	var payload_value = event.get("payload", {})
	if not event_id_value is String or not event_type_value is String:
		return false
	if not day_value is int or not minute_value is int or not payload_value is Dictionary:
		return false
	var event_id: String = event_id_value.strip_edges()
	var event_type: String = event_type_value.strip_edges()
	var day: int = day_value
	var minute_of_day: int = minute_value
	if event_id.is_empty() or event_type.is_empty():
		return false
	if day < 1 or minute_of_day < 0 or minute_of_day >= 24 * 60:
		return false
	if _event_ids.has(event_id):
		return false

	# H-006: non-finite confidence values (NaN, +/-inf) are invalid data. They
	# are rejected outright instead of being clamped, so no partially derived
	# memory can enter the authoritative state.
	if not is_finite(confidence):
		return false

	var details: Dictionary = payload_value.duplicate(true)

	var memory := {
		"npc_id": npc_id,
		"event_id": event_id,
		"event_type": event_type,
		"event_day": day,
		"event_minute": minute_of_day,
		"source": source,
		"confidence": clampf(confidence, 0.0, 1.0),
		"details": details,
	}
	_memories.append(memory)
	_event_ids[event_id] = true
	return true


func snapshot() -> Array:
	return _memories.duplicate(true)
