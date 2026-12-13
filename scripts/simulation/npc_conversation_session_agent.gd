extends RefCounted
class_name HamsayeNpcConversationSessionAgent
## Deterministic, in-memory turn-taking state. It never writes world events or memories.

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
const TERMINAL_RESPONSES: Dictionary = {
	"decline": "declined",
	"ignore": "ignored",
	"disengage": "disengaged"
}
const MAX_RETAINED_SESSIONS: int = 64
const MAX_SESSION_DURATION_MINUTES: int = 15

var _sessions: Dictionary = {}
var _active_pair_sessions: Dictionary = {}


func begin(accepted_event: Dictionary, dialogue_context: Dictionary, absolute_minute: int) -> Dictionary:
	if absolute_minute < 0:
		return {}
	if str(accepted_event.get("event_type", "")) != "npc.social.interaction.accepted":
		return {}
	var event_id := str(accepted_event.get("event_id", "")).strip_edges()
	var payload_value: Variant = accepted_event.get("payload", {})
	if event_id.is_empty() or not payload_value is Dictionary:
		return {}
	var payload: Dictionary = payload_value
	var initiator_id := str(payload.get("initiator_id", "")).strip_edges()
	var target_id := str(payload.get("target_id", "")).strip_edges()
	var location_id := str(payload.get("location_id", "")).strip_edges()
	if initiator_id.is_empty() or target_id.is_empty() or initiator_id == target_id or location_id.is_empty():
		return {}
	if str(dialogue_context.get("initiator_id", "")) != initiator_id:
		return {}
	if str(dialogue_context.get("target_id", "")) != target_id:
		return {}
	if str(dialogue_context.get("location_id", "")) != location_id:
		return {}

	var pair_key := _pair_key(initiator_id, target_id)
	if _active_pair_sessions.has(pair_key):
		return {}
	var session_id := "conversation:%s" % event_id
	if _sessions.has(session_id):
		return {}

	var session := {
		"session_id": session_id,
		"interaction_event_id": event_id,
		"initiator_id": initiator_id,
		"target_id": target_id,
		"participant_ids": [initiator_id, target_id],
		"location_id": location_id,
		"topic_id": str(dialogue_context.get("topic_id", "everyday_life")),
		"opening_mode": str(dialogue_context.get("opening_mode", "neutral")),
		"started_at_minute": absolute_minute,
		"status": "active",
		"next_speaker_id": target_id,
		"turns": [],
	}
	_sessions[session_id] = session
	_active_pair_sessions[pair_key] = session_id
	_prune_terminal_sessions()
	return session.duplicate(true)


func submit_turn(session_id: String, speaker_id: String, response_type: String, absolute_minute: int = -1) -> Dictionary:
	if not _sessions.has(session_id):
		return {"accepted": false, "reason": "unknown_session"}
	var session: Dictionary = _sessions[session_id]
	if str(session.get("status", "")) != "active":
		return {"accepted": false, "reason": "session_not_active"}
	if not ALLOWED_RESPONSES.has(response_type):
		return {"accepted": false, "reason": "invalid_response"}
	if speaker_id != str(session.get("next_speaker_id", "")):
		return {"accepted": false, "reason": "not_your_turn"}
	if absolute_minute >= 0 and absolute_minute < int(session.get("started_at_minute", 0)):
		return {"accepted": false, "reason": "invalid_timestamp"}
	if absolute_minute >= 0 and absolute_minute - int(session.get("started_at_minute", 0)) > MAX_SESSION_DURATION_MINUTES:
		session["status"] = "expired"
		_release_pair(session)
		return {"accepted": false, "reason": "session_expired"}

	var turn: Dictionary = {
		"turn_index": session["turns"].size() + 1,
		"speaker_id": speaker_id,
		"response_type": response_type,
	}
	if absolute_minute >= 0:
		turn["absolute_minute"] = absolute_minute
	session["turns"].append(turn)

	if TERMINAL_RESPONSES.has(response_type):
		session["status"] = TERMINAL_RESPONSES[response_type]
		session["ended_by"] = speaker_id
		_release_pair(session)
	else:
		session["next_speaker_id"] = (
			str(session.get("initiator_id", ""))
			if speaker_id == str(session.get("target_id", ""))
			else str(session.get("target_id", ""))
		)
	return {"accepted": true, "status": str(session.get("status", "")), "session": session.duplicate(true)}


func can_complete(session_id: String, absolute_minute: int = -1) -> bool:
	if not _sessions.has(session_id):
		return false
	var session: Dictionary = _sessions[session_id]
	if str(session.get("status", "")) != "active":
		return false
	if absolute_minute >= 0 and absolute_minute - int(session.get("started_at_minute", 0)) > MAX_SESSION_DURATION_MINUTES:
		return false
	var turns_value: Variant = session.get("turns", [])
	if not turns_value is Array or turns_value.size() < 2:
		return false
	var speakers: Dictionary = {}
	for turn_value in turns_value:
		if turn_value is Dictionary:
			speakers[str(turn_value.get("speaker_id", ""))] = true
	return speakers.has(str(session.get("initiator_id", ""))) and speakers.has(str(session.get("target_id", "")))


func complete(session_id: String, absolute_minute: int = -1) -> Dictionary:
	if not can_complete(session_id, absolute_minute):
		return {}
	var session: Dictionary = _sessions[session_id]
	session["status"] = "completed"
	session["completed_turn_count"] = session["turns"].size()
	_release_pair(session)
	return session.duplicate(true)


func cancel(session_id: String, reason: String = "cancelled") -> Dictionary:
	if not _sessions.has(session_id):
		return {}
	var session: Dictionary = _sessions[session_id]
	if str(session.get("status", "")) != "active":
		return {}
	session["status"] = "cancelled"
	session["cancel_reason"] = reason.strip_edges()
	_release_pair(session)
	return session.duplicate(true)


func expire_sessions(absolute_minute: int) -> int:
	if absolute_minute < 0:
		return 0
	var expired_count := 0
	var session_ids: Array = _sessions.keys()
	session_ids.sort()
	for session_id_value in session_ids:
		var session_id := str(session_id_value)
		var session: Dictionary = _sessions[session_id]
		if str(session.get("status", "")) != "active":
			continue
		var elapsed := absolute_minute - int(session.get("started_at_minute", 0))
		if elapsed > MAX_SESSION_DURATION_MINUTES:
			session["status"] = "expired"
			_release_pair(session)
			expired_count += 1
	return expired_count


func cancel_for_participant(npc_id: String, reason: String = "participant_unregistered") -> int:
	var session_ids: Array = _sessions.keys()
	session_ids.sort()
	var cancelled_count := 0
	for session_id_value in session_ids:
		var session_id := str(session_id_value)
		var session: Dictionary = _sessions[session_id]
		if str(session.get("status", "")) != "active":
			continue
		if npc_id in session.get("participant_ids", []):
			if not cancel(session_id, reason).is_empty():
				cancelled_count += 1
	return cancelled_count


func get_session(session_id: String) -> Dictionary:
	if not _sessions.has(session_id):
		return {}
	return _sessions[session_id].duplicate(true)


func active_session_count() -> int:
	return _active_pair_sessions.size()


func has_active_pair(first_id: String, second_id: String) -> bool:
	return _active_pair_sessions.has(_pair_key(first_id, second_id))


func _release_pair(session: Dictionary) -> void:
	var pair_key := _pair_key(str(session.get("initiator_id", "")), str(session.get("target_id", "")))
	if str(_active_pair_sessions.get(pair_key, "")) == str(session.get("session_id", "")):
		_active_pair_sessions.erase(pair_key)


func _pair_key(first_id: String, second_id: String) -> String:
	var ids: Array[String] = [first_id, second_id]
	ids.sort()
	return "%s|%s" % [ids[0], ids[1]]


func _prune_terminal_sessions() -> void:
	if _sessions.size() <= MAX_RETAINED_SESSIONS:
		return
	var session_ids: Array = _sessions.keys()
	session_ids.sort()
	for session_id_value in session_ids:
		if _sessions.size() <= MAX_RETAINED_SESSIONS:
			break
		var session_id := str(session_id_value)
		var session: Dictionary = _sessions[session_id]
		if str(session.get("status", "")) != "active":
			_sessions.erase(session_id)
