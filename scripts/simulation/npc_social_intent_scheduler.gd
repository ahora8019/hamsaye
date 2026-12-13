extends RefCounted
class_name HamsayeNpcSocialIntentScheduler
## Deterministically proposes autonomous social intent; it never mutates world state.

const SocialAgent = preload("res://scripts/simulation/npc_social_interaction_agent.gd")
const REFUSAL_COOLDOWN_MINUTES: int = 30
const TEMPERAMENT_INTENTS := {
	"reserved": ["greeting"],
	"balanced": ["greeting", "brief_question"],
	"outgoing": ["greeting", "brief_question", "invite_to_talk"],
}


func propose_pair(
		first_id: String,
		first_state: Dictionary,
		first_profile: Dictionary,
		second_id: String,
		second_state: Dictionary,
		second_profile: Dictionary,
		absolute_minute: int
) -> Dictionary:
	if first_id.is_empty() or second_id.is_empty() or first_id == second_id:
		return {}
	if absolute_minute < 0:
		return {}
	# Autonomous proposals require one shared presence location. Scheduled
	# destinations alone are not enough: NPCs that are still travelling are
	# present nowhere and must not initiate social contact.
	var first_location := SocialAgent.resolve_presence_location(first_state)
	var second_location := SocialAgent.resolve_presence_location(second_state)
	if first_location.is_empty() or first_location != second_location:
		return {}
	if str(first_state.get("social_availability", "available")) != "available":
		return {}
	if str(second_state.get("social_availability", "available")) != "available":
		return {}

	var candidates := [
		{"id": first_id, "state": first_state, "profile": first_profile, "target_id": second_id},
		{"id": second_id, "state": second_state, "profile": second_profile, "target_id": first_id}
	]
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	for candidate in candidates:
		var profile: Dictionary = candidate["profile"]
		var initiative_value = profile.get("initiative", 0.0)
		if not (initiative_value is int or initiative_value is float):
			continue
		var initiative := float(initiative_value)
		if not is_finite(initiative) or initiative <= 0.0 or initiative > 1.0:
			continue
		var initiator_id := str(candidate["id"])
		var target_id := str(candidate["target_id"])
		if _is_recent_refusal(candidate["state"].get("memories", []), initiator_id, target_id, absolute_minute):
			continue
		if _roll(initiator_id, target_id, absolute_minute, "initiative") >= initiative:
			continue

		var temperament := str(profile.get("temperament", "balanced"))
		if not TEMPERAMENT_INTENTS.has(temperament):
			continue
		var available_intents: Array = TEMPERAMENT_INTENTS[temperament]
		var preferred_value = profile.get("preferred_intents", available_intents)
		if not preferred_value is Array:
			continue
		var filtered_intents: Array[String] = []
		for intent in available_intents:
			if preferred_value.has(intent):
				filtered_intents.append(intent)
		if filtered_intents.is_empty():
			continue
		var intent_index := int(floor(_roll(initiator_id, target_id, absolute_minute, "intent") * filtered_intents.size()))
		intent_index = mini(intent_index, filtered_intents.size() - 1)
		return {
			"initiator_id": initiator_id,
			"target_id": target_id,
			"intent": filtered_intents[intent_index],
			"location_id": first_location,
			"simulation_minute": absolute_minute,
		}
	return {}


func _is_recent_refusal(memories_value: Variant, initiator_id: String, target_id: String, absolute_minute: int) -> bool:
	if not memories_value is Array:
		return false
	for memory_value in memories_value:
		if not memory_value is Dictionary:
			continue
		var memory: Dictionary = memory_value
		var event_type := str(memory.get("event_type", ""))
		if event_type != "npc.social.interaction.declined" and event_type != "npc.social.interaction.ignored":
			continue
		var details_value = memory.get("details", {})
		if not details_value is Dictionary:
			continue
		var details: Dictionary = details_value
		if str(details.get("initiator_id", "")) != initiator_id or str(details.get("target_id", "")) != target_id:
			continue
		var event_minute := (int(memory.get("event_day", 1)) - 1) * 1440 + int(memory.get("event_minute", -1))
		var elapsed := absolute_minute - event_minute
		if elapsed >= 0 and elapsed < REFUSAL_COOLDOWN_MINUTES:
			return true
	return false


func _roll(initiator_id: String, target_id: String, absolute_minute: int, salt: String) -> float:
	var source := "%s|%s|%d|%s" % [initiator_id, target_id, absolute_minute, salt]
	var accumulator: int = 17
	for index in range(source.length()):
		accumulator = int(posmod(accumulator * 31 + source.unicode_at(index), 2147483647))
	return float(posmod(accumulator, 10000)) / 10000.0
