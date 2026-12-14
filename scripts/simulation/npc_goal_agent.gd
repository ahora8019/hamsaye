extends RefCounted
class_name HamsayeNpcGoalAgent

## Deterministic goals and priorities for one NPC. Goals are short-term or
## long-term intents tied (optionally) to an internal need and (optionally)
## to a preferred location. Prioritization is a pure function of the goals,
## the NPC's current needs, and an environment context dictionary; it never
## mutates stored goals, never reads the player, and never touches the
## world. No relationship scoring and no random-number state involved.

const GOAL_KINDS: Array[String] = ["short_term", "long_term"]
const GOAL_STATUSES: Array[String] = ["active", "cancelled", "completed"]
const NEED_URGENCY_WEIGHT: float = 0.5
const LOCATION_MATCH_BOOST: float = 0.1
const ACTIVITY_MATCH_BOOST: float = 0.1

var _valid_needs: Array[String] = []
var _goals: Dictionary = {}
var _order: Array[String] = []


func _init(valid_need_names: Array[String] = ["hunger", "energy", "social_need", "stress"]) -> void:
	_valid_needs = valid_need_names.duplicate()


func add_goal(goal: Variant) -> bool:
	if not goal is Dictionary:
		return false
	var goal_id_value: Variant = goal.get("goal_id")
	var kind_value: Variant = goal.get("kind")
	var action_value: Variant = goal.get("action")
	var need_value: Variant = goal.get("need", "")
	var preferred_value: Variant = goal.get("preferred_location", "")
	var preferred_activity_value: Variant = goal.get("preferred_activity", "")
	if not goal_id_value is String or not kind_value is String or not action_value is String:
		return false
	if not need_value is String or not preferred_value is String or not preferred_activity_value is String:
		return false
	var goal_id: String = goal_id_value.strip_edges()
	var action: String = action_value.strip_edges()
	var need: String = need_value.strip_edges()
	var preferred_location: String = preferred_value.strip_edges()
	var preferred_activity: String = preferred_activity_value.strip_edges()
	if goal_id.is_empty() or action.is_empty():
		return false
	if not GOAL_KINDS.has(kind_value):
		return false
	if not need.is_empty() and not _valid_needs.has(need):
		return false
	if not _is_unit_interval(goal.get("priority")):
		return false
	if _goals.has(goal_id):
		return false
	_goals[goal_id] = {
		"goal_id": goal_id,
		"kind": kind_value,
		"action": action,
		"need": need,
		"priority": float(goal["priority"]),
		"preferred_location": preferred_location,
		"preferred_activity": preferred_activity,
		"status": "active",
	}
	_order.append(goal_id)
	return true


func cancel_goal(goal_id: String) -> bool:
	return _transition(goal_id, "cancelled")


func complete_goal(goal_id: String) -> bool:
	return _transition(goal_id, "completed")


func update_priority(goal_id: String, value: Variant) -> bool:
	if not _goals.has(goal_id):
		return false
	if _goals[goal_id]["status"] != "active":
		return false
	if not _is_unit_interval(value):
		return false
	_goals[goal_id]["priority"] = float(value)
	return true


func active_goals() -> Array:
	var result: Array = []
	for goal_id in _order:
		var goal: Dictionary = _goals[goal_id]
		if goal["status"] == "active":
			result.append(goal.duplicate())
	return result


## Ranks active goals by effective priority, highest first, ties broken on
## ascending goal id. needs maps need names to [0, 1] values; unreadable or
## out-of-range entries are ignored. context may carry "location_id"; goals
## whose preferred_location matches receive a fixed boost. The returned
## entries are copies and include the derived "effective_priority"; the
## stored goals are never modified.
func prioritize(needs: Variant, context: Variant = {}) -> Array:
	if not needs is Dictionary:
		return []
	if not context is Dictionary:
		return []
	var location_value: Variant = context.get("location_id", "")
	var current_location: String = location_value if location_value is String else ""
	var activity_value: Variant = context.get("activity_id", "")
	var current_activity: String = activity_value if activity_value is String else ""
	var ranked: Array = []
	for goal_id in _order:
		var goal: Dictionary = _goals[goal_id]
		if goal["status"] != "active":
			continue
		var entry: Dictionary = goal.duplicate()
		var effective: float = goal["priority"]
		if goal["need"] != "":
			effective += _need_severity(needs, goal["need"]) * NEED_URGENCY_WEIGHT
		if current_location != "" and goal["preferred_location"] == current_location:
			effective += LOCATION_MATCH_BOOST
		if current_activity != "" and goal["preferred_activity"] == current_activity:
			effective += ACTIVITY_MATCH_BOOST
		entry["effective_priority"] = clampf(effective, 0.0, 1.0)
		ranked.append(entry)
	ranked.sort_custom(_rank_before)
	return ranked


func _rank_before(a: Dictionary, b: Dictionary) -> bool:
	if a["effective_priority"] != b["effective_priority"]:
		return a["effective_priority"] > b["effective_priority"]
	return a["goal_id"] < b["goal_id"]


func _need_severity(needs: Dictionary, need_name: String) -> float:
	var value: Variant = needs.get(need_name)
	if not _is_unit_interval(value):
		return 0.0
	var as_float: float = float(value)
	# Energy inverts: a low energy value means high urgency. Every other
	# known need is urgent in proportion to its value.
	if need_name == "energy":
		return 1.0 - as_float
	return as_float


func _transition(goal_id: String, new_status: String) -> bool:
	if not _goals.has(goal_id):
		return false
	if _goals[goal_id]["status"] != "active":
		return false
	if not GOAL_STATUSES.has(new_status) or new_status == "active":
		return false
	_goals[goal_id]["status"] = new_status
	return true


func _is_unit_interval(value: Variant) -> bool:
	if value is float or value is int:
		var as_float: float = float(value)
		if is_finite(as_float) and as_float >= 0.0 and as_float <= 1.0:
			return true
	return false
