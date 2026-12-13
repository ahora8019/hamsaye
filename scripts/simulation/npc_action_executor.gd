extends RefCounted
class_name HamsayeNpcActionExecutor

## A narrow execution boundary for explicitly registered action handlers.
## The executor has no world/scene reference: callers must validate current
## NPC/goal/decision state before invoking it, and handlers receive only a
## defensive context snapshot.

var _handlers: Dictionary = {}
var _completed_request_ids: Dictionary = {}
var _in_flight_request_ids: Dictionary = {}


func register_action(action_id: String, precondition: Callable, handler: Callable) -> bool:
	var clean_id := action_id.strip_edges()
	if clean_id.is_empty() or not precondition.is_valid() or not handler.is_valid():
		return false
	if _handlers.has(clean_id):
		return false
	_handlers[clean_id] = {
		"precondition": precondition,
		"handler": handler,
	}
	return true


func has_action(action_id: String) -> bool:
	return _handlers.has(action_id)


func has_completed_request(request_id: String) -> bool:
	return _completed_request_ids.has(request_id)


## Executes only a registered action after its precondition accepts the
## supplied snapshot. Request IDs are reserved while a handler is running and
## permanently remembered after a committed result, preventing replay.
func execute(request_id: String, action_id: String, context: Dictionary) -> Dictionary:
	var clean_request_id := request_id.strip_edges()
	var clean_action_id := action_id.strip_edges()
	if clean_request_id.is_empty() or clean_action_id.is_empty():
		return _rejected("invalid_request")
	if _completed_request_ids.has(clean_request_id) or _in_flight_request_ids.has(clean_request_id):
		return _rejected("duplicate_request")
	if not _handlers.has(clean_action_id):
		return _rejected("unregistered_action")

	var registration: Dictionary = _handlers[clean_action_id]
	var safe_context: Dictionary = context.duplicate(true)
	_in_flight_request_ids[clean_request_id] = true
	var precondition_result: Variant = registration["precondition"].call(safe_context.duplicate(true))
	if not precondition_result is bool or not precondition_result:
		_in_flight_request_ids.erase(clean_request_id)
		return _rejected("precondition_failed")

	var handler_result: Variant = registration["handler"].call(safe_context.duplicate(true))
	_in_flight_request_ids.erase(clean_request_id)
	if not handler_result is Dictionary or not bool(handler_result.get("committed", false)):
		return _rejected("handler_not_committed")

	_completed_request_ids[clean_request_id] = true
	return {
		"executed": true,
		"reason": "",
		"action": clean_action_id,
		"outcome": handler_result.duplicate(true),
	}


func _rejected(reason: String) -> Dictionary:
	return {
		"executed": false,
		"reason": reason,
		"action": "",
		"outcome": {},
	}
