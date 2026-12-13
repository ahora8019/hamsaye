extends RefCounted
class_name HamsayeWorldEventLog

var _events: Array[Dictionary] = []
var _event_ids: Dictionary = {}


func append_event(event: Dictionary) -> bool:
	var event_id_value = event.get("event_id")
	var event_type_value = event.get("event_type")
	var day_value = event.get("day")
	var minute_value = event.get("minute_of_day")
	var payload_value = event.get("payload", {})
	if not event_id_value is String or not event_type_value is String:
		return false
	if not day_value is int or not minute_value is int:
		return false
	if not payload_value is Dictionary:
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

	var stored_event: Dictionary = event.duplicate(true)
	# Store the same canonical identifiers used by validation and deduplication.
	# Otherwise get_event("id") cannot find an event originally submitted as " id ".
	stored_event["event_id"] = event_id
	stored_event["event_type"] = event_type
	stored_event["sequence"] = _events.size() + 1
	_events.append(stored_event)
	_event_ids[event_id] = true
	return true


func snapshot() -> Array:
	return _events.duplicate(true)


func size() -> int:
	return _events.size()


func get_event(event_id: String) -> Dictionary:
	var normalized_event_id := event_id.strip_edges()
	if normalized_event_id.is_empty():
		return {}
	for event in _events:
		if str(event.get("event_id", "")) == normalized_event_id:
			return event.duplicate(true)
	return {}
