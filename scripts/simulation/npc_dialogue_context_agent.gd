extends RefCounted
class_name HamsayeNpcDialogueContextAgent
## Builds a bounded, evidence-aware dialogue context. It does not generate prose or mutate world state.

const SocialAgent = preload("res://scripts/simulation/npc_social_interaction_agent.gd")

const ALLOWED_INTENTS: Array[String] = ["greeting", "brief_question", "invite_to_talk"]
const ALLOWED_SOURCES: Array[String] = ["witnessed", "told", "inferred", "public"]
const RELEVANT_EVENT_TYPES: Array[String] = [
	"npc.activity.changed",
	"npc.social.encounter",
	"npc.social.interaction.accepted",
	"npc.social.conversation.completed"
]
const MAX_MEMORY_AGE_MINUTES: int = 180
const MIN_INFERENCE_CONFIDENCE: float = 0.6


func build_context(
	initiator_id: String,
	initiator_state: Dictionary,
	target_id: String,
	target_state: Dictionary,
	intent: String,
	absolute_minute: int
) -> Dictionary:
	if initiator_id.is_empty() or target_id.is_empty() or initiator_id == target_id:
		return {}
	if not ALLOWED_INTENTS.has(intent) or absolute_minute < 0:
		return {}

	# Presence locations decide where the conversation happens; scheduled
	# destinations are only a fallback for states without presence data.
	var location_id := SocialAgent.resolve_presence_location(initiator_state)
	if location_id.is_empty() or location_id != SocialAgent.resolve_presence_location(target_state):
		return {}
	if str(initiator_state.get("social_availability", "available")) != "available":
		return {}
	if str(target_state.get("social_availability", "available")) != "available":
		return {}

	var evidence := _find_recent_evidence(initiator_state.get("memories", []), location_id, absolute_minute)
	if not evidence.is_empty():
		var target_knows_event := _has_event(target_state.get("memories", []), str(evidence.get("event_id", "")))
		return {
			"initiator_id": initiator_id,
			"target_id": target_id,
			"intent": intent,
			"location_id": location_id,
			"topic_id": _topic_for_memory(evidence),
			"evidence_event_id": str(evidence.get("event_id", "")),
			"evidence_source": str(evidence.get("source", "")),
			"evidence_confidence": float(evidence.get("confidence", 0.0)),
			"shared_knowledge": target_knows_event,
			"opening_mode": _opening_mode(str(evidence.get("source", ""))),
		}

	return {
		"initiator_id": initiator_id,
		"target_id": target_id,
		"intent": intent,
		"location_id": location_id,
		"topic_id": _topic_for_activity(str(initiator_state.get("activity_id", ""))),
		"evidence_event_id": "",
		"evidence_source": "",
		"evidence_confidence": 0.0,
		"shared_knowledge": false,
		"opening_mode": "neutral",
	}


func _find_recent_evidence(memories_value: Variant, location_id: String, absolute_minute: int) -> Dictionary:
	if not memories_value is Array:
		return {}
	var selected: Dictionary = {}
	var selected_time := -1
	for memory_value in memories_value:
		if not memory_value is Dictionary:
			continue
		var memory: Dictionary = memory_value
		if not RELEVANT_EVENT_TYPES.has(str(memory.get("event_type", ""))):
			continue
		var source := str(memory.get("source", ""))
		if not ALLOWED_SOURCES.has(source):
			continue
		var confidence_value = memory.get("confidence", 0.0)
		if not (confidence_value is int or confidence_value is float):
			continue
		var confidence := float(confidence_value)
		if not is_finite(confidence) or confidence < 0.0 or confidence > 1.0:
			continue
		if source == "inferred" and confidence < MIN_INFERENCE_CONFIDENCE:
			continue

		var event_day := int(memory.get("event_day", 0))
		var event_minute := int(memory.get("event_minute", -1))
		if event_day < 1 or event_minute < 0 or event_minute >= 1440:
			continue
		var event_time := (event_day - 1) * 1440 + event_minute
		var age := absolute_minute - event_time
		if age < 0 or age > MAX_MEMORY_AGE_MINUTES or event_time <= selected_time:
			continue
		var details_value = memory.get("details", {})
		if not details_value is Dictionary:
			continue
		var details: Dictionary = details_value
		if not _memory_matches_location(details, location_id):
			continue
		selected = memory
		selected_time = event_time
	return selected


func _memory_matches_location(details: Dictionary, location_id: String) -> bool:
	if details.has("location_id"):
		return str(details.get("location_id", "")) == location_id
	if details.has("location_ids"):
		var locations = details.get("location_ids", [])
		return locations is Array and locations.has(location_id)
	return false


func _has_event(memories_value: Variant, event_id: String) -> bool:
	if event_id.is_empty() or not memories_value is Array:
		return false
	for memory_value in memories_value:
		if memory_value is Dictionary and str(memory_value.get("event_id", "")) == event_id:
			return true
	return false


func _topic_for_memory(memory: Dictionary) -> String:
	var event_type := str(memory.get("event_type", ""))
	if event_type == "npc.social.encounter":
		return "recent_encounter"
	if event_type == "npc.social.interaction.accepted":
		return "recent_interaction"
	if event_type == "npc.social.conversation.completed":
		return "shared_conversation"
	var details: Dictionary = memory.get("details", {})
	return _topic_for_activity(str(details.get("activity_id", "")))


func _topic_for_activity(activity_id: String) -> String:
	var normalized := activity_id.to_lower()
	if normalized in ["studying", "class", "attending_class", "homework", "school"]:
		return "school_day"
	if normalized in ["having_lunch", "eating", "coffee", "cooking", "ordering_food"]:
		return "cafe_life"
	if normalized in ["walking", "relaxing", "sitting", "playing"]:
		return "surroundings"
	return "everyday_life"


func _opening_mode(source: String) -> String:
	match source:
		"witnessed":
			return "mention"
		"told", "public":
			return "ask"
		"inferred":
			return "tentative"
		_:
			return "neutral"
