extends RefCounted
class_name HamsayeNpcDecisionAgent

## Autonomous decision foundation for one NPC. It consumes an internal
## needs snapshot and a prioritized goal list (for example the output of
## HamsayeNpcGoalAgent.prioritize()), scores registered behavior options
## against those candidates, and returns one explicit advisory suggestion.
## Suggestions are never world events: the agent holds no world or scene
## references, mutates nothing outside itself, and every output record is
## marked kind "suggestion" so callers must route it through the game's
## own execution layer. Interrupts let urgent stimuli replace the current
## suggestion deterministically. No player inputs, no relationship
## scoring, no random-number state, no LLM or cloud dependency.

const OPTION_FIT_BONUS: float = 0.05
const INTERRUPT_BOOST: float = 0.2

var _valid_needs: Array[String] = []
var _options: Dictionary = {}
var _option_order: Array[String] = []
var _queued_interrupts: Array[Dictionary] = []
var _known_interrupt_ids: Dictionary = {}
var _current_decision: Dictionary = {}
var _decision_counter: int = 0


func _init(valid_need_names: Array[String] = ["hunger", "energy", "social_need", "stress"]) -> void:
	_valid_needs = valid_need_names.duplicate()


## Registers a behavior option: {"option_id": String, "action": String,
## "serves_needs": Array[String] (optional)}. The action must match the
## action id of candidate goals; serves_needs may only name needs declared
## in the constructor. Unknown, duplicate, or malformed options are
## rejected without mutation.
func register_option(option: Variant) -> bool:
	if not option is Dictionary:
		return false
	var option_id_value: Variant = option.get("option_id")
	var action_value: Variant = option.get("action")
	var serves_value: Variant = option.get("serves_needs", [])
	if not option_id_value is String or not action_value is String:
		return false
	if not serves_value is Array:
		return false
	var option_id: String = option_id_value.strip_edges()
	var action: String = action_value.strip_edges()
	if option_id.is_empty() or action.is_empty():
		return false
	if _options.has(option_id):
		return false
	var serves: Array[String] = []
	for need_name in serves_value:
		if not need_name is String:
			return false
		var clean: String = need_name.strip_edges()
		if clean.is_empty() or not _valid_needs.has(clean):
			return false
		serves.append(clean)
	_options[option_id] = {
		"option_id": option_id,
		"action": action,
		"serves_needs": serves,
	}
	_option_order.append(option_id)
	return true


func registered_option_ids() -> Array[String]:
	var ids: Array[String] = []
	for option_id in _option_order:
		ids.append(option_id)
	return ids


## Queues an interrupt: {"interrupt_id": String, "reason": String,
## "action": String, "priority": finite [0, 1]}. Ids stay reserved after
## consumption, so an interrupt can never be replayed.
func submit_interrupt(interrupt: Variant) -> bool:
	if not interrupt is Dictionary:
		return false
	var id_value: Variant = interrupt.get("interrupt_id")
	var reason_value: Variant = interrupt.get("reason")
	var action_value: Variant = interrupt.get("action")
	var priority_value: Variant = interrupt.get("priority")
	if not id_value is String or not reason_value is String or not action_value is String:
		return false
	var interrupt_id: String = id_value.strip_edges()
	var reason: String = reason_value.strip_edges()
	var action: String = action_value.strip_edges()
	if interrupt_id.is_empty() or reason.is_empty() or action.is_empty():
		return false
	if not _is_unit_interval(priority_value):
		return false
	if _known_interrupt_ids.has(interrupt_id):
		return false
	_known_interrupt_ids[interrupt_id] = true
	_queued_interrupts.append({
		"interrupt_id": interrupt_id,
		"reason": reason,
		"action": action,
		"priority": float(priority_value),
	})
	return true


func cancel_interrupt(interrupt_id: String) -> bool:
	for index in _queued_interrupts.size():
		if _queued_interrupts[index]["interrupt_id"] == interrupt_id:
			_queued_interrupts.remove_at(index)
			return true
	return false


func pending_interrupt_ids() -> Array[String]:
	var ids: Array[String] = []
	for interrupt in _queued_interrupts:
		ids.append(interrupt["interrupt_id"])
	return ids


func current_decision() -> Dictionary:
	if _current_decision.is_empty():
		return {}
	return _current_decision.duplicate()


## Evaluates behavior candidates and returns one advisory suggestion
## record. Goal candidates come from ranked_goals (entries shaped like
## prioritize() output); queued interrupts join as boosted candidates and
## a winning interrupt is consumed. Candidates rank by score, interrupts
## first on ties, then ascending source id. needs is the declared
## first-class input contract: the ranked goals already folded need
## urgency in, so this layer deliberately does not double-count it.
## context is reserved for future environment hints and stays unused.
## Malformed entries are skipped, scores clamp to [0, 1], caller data is
## never mutated, and identical inputs produce identical decisions.
func decide(needs: Variant, ranked_goals: Variant, context: Variant = {}) -> Dictionary:
	var needs_map: Dictionary = needs if needs is Dictionary else {}
	var goal_entries: Array = ranked_goals if ranked_goals is Array else []
	var candidates: Array = []
	for entry in goal_entries:
		var candidate: Dictionary = _goal_candidate(entry, needs_map)
		if not candidate.is_empty():
			candidates.append(candidate)
	for interrupt in _queued_interrupts:
		candidates.append({
			"source": "interrupt",
			"source_id": interrupt["interrupt_id"],
			"action": interrupt["action"],
			"score": clampf(float(interrupt["priority"]) + INTERRUPT_BOOST, 0.0, 1.0),
			"fit_bonus_applied": false,
		})
	_decision_counter += 1
	var decision_id: String = "dec_%04d" % _decision_counter
	if candidates.is_empty():
		var held: Dictionary = {
			"kind": "suggestion",
			"decision_id": decision_id,
			"status": "hold",
			"source": "",
			"source_id": "",
			"action": "",
			"score": 0.0,
			"fit_bonus_applied": false,
			"superseded_previous": _had_active_suggestion(),
		}
		_current_decision = held.duplicate()
		return held.duplicate()
	candidates.sort_custom(_candidate_before)
	var winner: Dictionary = candidates[0]
	if winner["source"] == "interrupt":
		cancel_interrupt(winner["source_id"])
	var decision: Dictionary = {
		"kind": "suggestion",
		"decision_id": decision_id,
		"status": "suggested",
		"source": winner["source"],
		"source_id": winner["source_id"],
		"action": winner["action"],
		"score": winner["score"],
		"fit_bonus_applied": winner["fit_bonus_applied"],
		"superseded_previous": _supersedes_current(winner),
	}
	_current_decision = decision.duplicate()
	return decision.duplicate()


func _goal_candidate(entry: Variant, needs: Dictionary) -> Dictionary:
	if not entry is Dictionary:
		return {}
	var goal_id_value: Variant = entry.get("goal_id")
	var action_value: Variant = entry.get("action")
	if not goal_id_value is String or not action_value is String:
		return {}
	var goal_id: String = goal_id_value.strip_edges()
	var action: String = action_value.strip_edges()
	if goal_id.is_empty() or action.is_empty():
		return {}
	var score: float = 0.0
	var score_value: Variant = entry.get("effective_priority", 0.0)
	if score_value is float or score_value is int:
		if is_finite(float(score_value)):
			score = clampf(float(score_value), 0.0, 1.0)
	var need_value: Variant = entry.get("need", "")
	var need: String = need_value.strip_edges() if need_value is String else ""
	var fit: bool = false
	var option: Dictionary = _option_for_action(action)
	if not option.is_empty():
		if need.is_empty() or option["serves_needs"].has(need):
			fit = true
			score = clampf(score + OPTION_FIT_BONUS, 0.0, 1.0)
	return {
		"source": "goal",
		"source_id": goal_id,
		"action": action,
		"score": score,
		"fit_bonus_applied": fit,
	}


func _option_for_action(action: String) -> Dictionary:
	for option_id in _option_order:
		var option: Dictionary = _options[option_id]
		if option["action"] == action:
			return option
	return {}


func _candidate_before(a: Dictionary, b: Dictionary) -> bool:
	if a["score"] != b["score"]:
		return a["score"] > b["score"]
	var rank_a: int = 0 if a["source"] == "interrupt" else 1
	var rank_b: int = 0 if b["source"] == "interrupt" else 1
	if rank_a != rank_b:
		return rank_a < rank_b
	return a["source_id"] < b["source_id"]


func _had_active_suggestion() -> bool:
	return not _current_decision.is_empty() and _current_decision["status"] == "suggested"


func _supersedes_current(winner: Dictionary) -> bool:
	if not _had_active_suggestion():
		return false
	return _current_decision["source"] != winner["source"] or _current_decision["source_id"] != winner["source_id"]


func _is_unit_interval(value: Variant) -> bool:
	if value is float or value is int:
		var as_float: float = float(value)
		if is_finite(as_float) and as_float >= 0.0 and as_float <= 1.0:
			return true
	return false
