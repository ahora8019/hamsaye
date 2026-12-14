extends RefCounted
class_name HamsayeNpcResponseProposalAgent
## Produces a deterministic, non-authoritative response-action proposal.
## It never writes conversation turns, memories, or world events.

const ALLOWED_RESPONSES: Array[String] = [
	"answer",
	"ask_back",
	"disagree",
	"decline",
	"ignore",
	"change_topic",
	"disengage",
	"uncertainty"
]


func propose(session: Dictionary, dialogue_context: Dictionary, social_profile: Dictionary = {}) -> Dictionary:
	if str(session.get("status", "")) != "active":
		return {}
	var target_id := str(session.get("target_id", "")).strip_edges()
	var session_id := str(session.get("session_id", "")).strip_edges()
	if target_id.is_empty() or session_id.is_empty():
		return {}
	if str(session.get("next_speaker_id", "")) != target_id:
		return {}
	if str(dialogue_context.get("target_id", "")) != target_id:
		return {}
	if str(dialogue_context.get("location_id", "")) != str(session.get("location_id", "")):
		return {}
	var turns_value: Variant = session.get("turns", [])
	if not turns_value is Array or turns_value.is_empty():
		return {}
	var last_turn: Variant = turns_value.back()
	if not last_turn is Dictionary or str(last_turn.get("speaker_id", "")) != "player":
		return {}
	if str(last_turn.get("response_type", "")) != "utterance":
		return {}

	var response_type := _select_response(dialogue_context, social_profile)
	if not ALLOWED_RESPONSES.has(response_type):
		return {}
	return {
		"proposal_id": "%s_response_%d" % [session_id, turns_value.size() + 1],
		"session_id": session_id,
		"target_id": target_id,
		"response_type": response_type,
		"source": "deterministic_dialogue_policy",
		"authoritative": false,
		"confidence": 0.5,
		"reason": _reason_for(response_type, dialogue_context),
	}


func _select_response(dialogue_context: Dictionary, social_profile: Dictionary) -> String:
	var preferences_value: Variant = social_profile.get("response_preferences", [])
	if preferences_value is Array:
		for preference_value in preferences_value:
			var preference := str(preference_value)
			if ALLOWED_RESPONSES.has(preference):
				return preference
	if str(dialogue_context.get("opening_mode", "neutral")) == "ask":
		return "ask_back"
	if str(dialogue_context.get("topic_id", "")) == "recent_sound":
		return "ask_back"
	return "answer"


func _reason_for(response_type: String, dialogue_context: Dictionary) -> String:
	if response_type == "ask_back" and str(dialogue_context.get("topic_id", "")) == "recent_sound":
		return "auditory_observation_supports_a_question_only"
	if response_type == "ask_back" and str(dialogue_context.get("opening_mode", "")) == "ask":
		return "dialogue_context_requests_clarification"
	return "authored_response_preference" if response_type != "answer" else "neutral_default"
