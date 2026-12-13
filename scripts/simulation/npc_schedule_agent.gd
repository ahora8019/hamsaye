extends RefCounted
class_name HamsayeNpcScheduleAgent

const IDLE_ACTIVITY_ID: String = "idle"

var npc_id: String
var schedule: Array[Dictionary]
var current_activity_id: String = ""
var current_location_id: String = ""
var current_social_availability: String = "available"
var current_is_sleeping: bool = false


func _init(agent_id: String, schedule_blocks: Array = []) -> void:
	npc_id = agent_id
	schedule = []
	for block in schedule_blocks:
		if block is Dictionary:
			schedule.append(block.duplicate(true))


func update_for_minute(minute_of_day: int) -> Dictionary:
	var resolved := _resolve_activity(posmod(minute_of_day, 24 * 60))
	var next_activity_id: String = str(resolved.get("activity_id", IDLE_ACTIVITY_ID))
	var next_location_id: String = str(resolved.get("location_id", ""))
	var next_social_availability: String = str(resolved.get("social_availability", "available"))
	var next_is_sleeping: bool = bool(resolved.get("is_sleeping", false))

	if next_activity_id == current_activity_id and next_location_id == current_location_id and next_social_availability == current_social_availability and next_is_sleeping == current_is_sleeping:
		return {}

	var previous_activity_id := current_activity_id
	current_activity_id = next_activity_id
	current_location_id = next_location_id
	current_social_availability = next_social_availability
	current_is_sleeping = next_is_sleeping

	return {
		"event_type": "npc.activity.changed",
		"npc_id": npc_id,
		"previous_activity_id": previous_activity_id,
		"activity_id": current_activity_id,
		"location_id": current_location_id,
		"minute_of_day": posmod(minute_of_day, 24 * 60),
		"is_sleeping": current_is_sleeping,
	}


func snapshot() -> Dictionary:
	return {
		"npc_id": npc_id,
		"activity_id": current_activity_id,
		"location_id": current_location_id,
		"social_availability": current_social_availability,
		"is_sleeping": current_is_sleeping,
	}


func _resolve_activity(minute_of_day: int) -> Dictionary:
	var selected: Dictionary = {}
	var selected_priority: int = -2147483648
	var selected_id: String = ""

	for block in schedule:
		var start_minute: int = int(block.get("start_minute", -1))
		var end_minute: int = int(block.get("end_minute", -1))
		if start_minute < 0 or end_minute <= start_minute or end_minute > 24 * 60:
			continue
		if minute_of_day < start_minute or minute_of_day >= end_minute:
			continue

		var candidate_id: String = str(block.get("activity_id", ""))
		if candidate_id.is_empty():
			continue
		var candidate_priority: int = int(block.get("priority", 0))

		if candidate_priority > selected_priority:
			selected = block
			selected_priority = candidate_priority
			selected_id = candidate_id
		elif candidate_priority == selected_priority and (selected_id.is_empty() or candidate_id < selected_id):
			selected = block
			selected_id = candidate_id

	if selected.is_empty():
		return {"activity_id": IDLE_ACTIVITY_ID, "location_id": "", "social_availability": "available"}

	return {
		"activity_id": str(selected.get("activity_id", IDLE_ACTIVITY_ID)),
		"location_id": str(selected.get("location_id", "")),
		"social_availability": _validated_social_availability(str(selected.get("social_availability", "available"))),
		"is_sleeping": _resolve_sleeping(selected),
	}


func _resolve_sleeping(block: Dictionary) -> bool:
	var explicit_value: Variant = block.get("sleeping")
	if explicit_value is bool:
		return explicit_value
	var activity_id := str(block.get("activity_id", "")).strip_edges().to_lower()
	return activity_id in ["sleep", "sleeping", "asleep"]


func _validated_social_availability(value: String) -> String:
	if value in ["available", "busy", "unavailable"]:
		return value
	return "unavailable"
