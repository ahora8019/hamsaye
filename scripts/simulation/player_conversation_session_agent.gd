extends RefCounted
class_name HamsayePlayerConversationSessionAgent
## Transient player-to-NPC turn state. Player text is preserved verbatim.
## This agent never writes authoritative world events or NPC memories.

const ALLOWED_NPC_RESPONSES: Array[String] = [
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
const MAX_PLAYER_UTTERANCE_CHARS: int = 1000
const MAX_SESSION_DURATION_MINUTES: int = 15
const MAX_RETAINED_SESSIONS: int = 64

var _sessions: Dictionary = {}
var _active_session_by_target: Dictionary = {}
var _next_session_sequence: int = 1


func begin(target_id: String, dialogue_context: Dictionary, absolute_minute: int) -> Dictionary:
	if target_id.strip_edges().is_empty() or absolute_minute < 0:
		return {}
	if str(dialogue_context.get("initiator_id", "")) != "player":
		return {}
	if str(dialogue_context.get("target_id", "")) != target_id:
		return {}
	var location_id := str(dialogue_context.get("location_id", "")).strip_edges()
	if location_id.is_empty() or _active_session_by_target.has(target_id):
		return {}

	var session_id := "player_conversation_%06d" % _next_session_sequence
	_next_session_sequence += 1
	var session := {
		"session_id": session_id,
		"player_id": "player",
		"target_id": target_id,
		"location_id": location_id,
		"topic_id": str(dialogue_context.get("topic_id", "everyday_life")),
		"opening_mode": str(dialogue_context.get("opening_mode", "neutral")),
		"started_at_minute": absolute_minute,
		"status": "active",
		"next_speaker_id": "player",
		"turns": [],
	}
	_sessions[session_id] = session
	_active_session_by_target[target_id] = session_id
	_prune_terminal_sessions()
	return session.duplicate(true)


func submit_player_utterance(session_id: String, utterance: String, absolute_minute: int) -> Dictionary:
	var validation := _validate_active_session(session_id, absolute_minute)
	if not bool(validation.get("valid", false)):
		return {"accepted": false, "reason": str(validation.get("reason", "session_not_active"))}
	var session: Dictionary = _sessions[session_id]
	if str(session.get("next_speaker_id", "")) != "player":
		return {"accepted": false, "reason": "not_your_turn"}
	# Validate blankness without modifying the original user-provided text.
	if utterance.strip_edges().is_empty():
		return {"accepted": false, "reason": "empty_utterance"}
	if utterance.length() > MAX_PLAYER_UTTERANCE_CHARS:
		return {"accepted": false, "reason": "utterance_too_long"}

	var turn := {
		"turn_index": session["turns"].size() + 1,
		"speaker_id": "player",
		"response_type": "utterance",
		"text": utterance,
		"absolute_minute": absolute_minute,
	}
	session["turns"].append(turn)
	session["next_speaker_id"] = str(session.get("target_id", ""))
	return {"accepted": true, "status": "active", "turn": turn.duplicate(true), "session": session.duplicate(true)}


func submit_npc_response(session_id: String, target_id: String, response_type: String, absolute_minute: int) -> Dictionary:
	var validation := _validate_active_session(session_id, absolute_minute)
	if not bool(validation.get("valid", false)):
		return {"accepted": false, "reason": str(validation.get("reason", "session_not_active"))}
	var session: Dictionary = _sessions[session_id]
	if target_id != str(session.get("target_id", "")):
		return {"accepted": false, "reason": "wrong_target"}
	if str(session.get("next_speaker_id", "")) != target_id:
		return {"accepted": false, "reason": "not_your_turn"}
	if not ALLOWED_NPC_RESPONSES.has(response_type):
		return {"accepted": false, "reason": "invalid_response"}

	var turn := {
		"turn_index": session["turns"].size() + 1,
		"speaker_id": target_id,
		"response_type": response_type,
		"absolute_minute": absolute_minute,
	}
	session["turns"].append(turn)
	if TERMINAL_RESPONSES.has(response_type):
		session["status"] = str(TERMINAL_RESPONSES[response_type])
		session["ended_by"] = target_id
		_release_target(session)
	else:
		session["next_speaker_id"] = "player"
	return {"accepted": true, "status": str(session.get("status", "")), "turn": turn.duplicate(true), "session": session.duplicate(true)}


func disengage(session_id: String, reason: String = "player_disengaged") -> Dictionary:
	if not _sessions.has(session_id):
		return {}
	var session: Dictionary = _sessions[session_id]
	if str(session.get("status", "")) != "active":
		return {}
	session["status"] = "disengaged"
	session["ended_by"] = "player"
	session["end_reason"] = reason.strip_edges()
	_release_target(session)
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
			_release_target(session)
			expired_count += 1
	return expired_count


func cancel_for_target(target_id: String, reason: String = "target_unregistered") -> int:
	if not _active_session_by_target.has(target_id):
		return 0
	var session_id := str(_active_session_by_target[target_id])
	var session: Dictionary = _sessions[session_id]
	session["status"] = "cancelled"
	session["cancel_reason"] = reason.strip_edges()
	_release_target(session)
	return 1


func get_session(session_id: String) -> Dictionary:
	if not _sessions.has(session_id):
		return {}
	return _sessions[session_id].duplicate(true)


func active_session_count() -> int:
	return _active_session_by_target.size()


func has_active_target(target_id: String) -> bool:
	return _active_session_by_target.has(target_id)


func _validate_active_session(session_id: String, absolute_minute: int) -> Dictionary:
	if not _sessions.has(session_id):
		return {"valid": false, "reason": "unknown_session"}
	if absolute_minute < 0:
		return {"valid": false, "reason": "invalid_timestamp"}
	var session: Dictionary = _sessions[session_id]
	if str(session.get("status", "")) != "active":
		return {"valid": false, "reason": "session_not_active"}
	var elapsed := absolute_minute - int(session.get("started_at_minute", 0))
	if elapsed < 0:
		return {"valid": false, "reason": "invalid_timestamp"}
	if elapsed > MAX_SESSION_DURATION_MINUTES:
		session["status"] = "expired"
		_release_target(session)
		return {"valid": false, "reason": "session_expired"}
	return {"valid": true, "reason": ""}


func _release_target(session: Dictionary) -> void:
	var target_id := str(session.get("target_id", ""))
	if str(_active_session_by_target.get(target_id, "")) == str(session.get("session_id", "")):
		_active_session_by_target.erase(target_id)


func _prune_terminal_sessions() -> void:
	if _sessions.size() <= MAX_RETAINED_SESSIONS:
		return
	var session_ids: Array = _sessions.keys()
	session_ids.sort()
	for session_id_value in session_ids:
		if _sessions.size() <= MAX_RETAINED_SESSIONS:
			break
		var session_id := str(session_id_value)
		if str(_sessions[session_id].get("status", "")) != "active":
			_sessions.erase(session_id)
