extends RefCounted
class_name HamsayeWorldEventLog

var _events: Array[Dictionary] = []
var _event_ids: Dictionary = {}


func append_event(event: Dictionary) -> bool:
	var event_id: String = str(event.get("event_id", ""))
	var event_type: String = str(event.get("event_type", ""))
	var day: int = int(event.get("day", 0))
	var minute_of_day: int = int(event.get("minute_of_day", -1))

	if event_id.is_empty() or event_type.is_empty():
		return false
	if day < 1 or minute_of_day < 0 or minute_of_day >= 24 * 60:
		return false
	if _event_ids.has(event_id):
		return false

	var stored_event: Dictionary = event.duplicate(true)
	stored_event["sequence"] = _events.size() + 1
	_events.append(stored_event)
	_event_ids[event_id] = true
	return true


func snapshot() -> Array:
	return _events.duplicate(true)


func size() -> int:
	return _events.size()


func get_event(event_id: String) -> Dictionary:
	for event in _events:
		if str(event.get("event_id", "")) == event_id:
			return event.duplicate(true)
	return {}
