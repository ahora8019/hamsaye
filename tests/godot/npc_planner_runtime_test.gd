extends SceneTree

const Runtime = preload("res://scripts/world/npc_simulation_runtime.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var runtime = Runtime.new()
	runtime.configure([{"npc_id": "mina", "schedule": [{"activity_id": "morning_class", "location_id": "school", "start_minute": 421, "end_minute": 500}]}], 1, 420)
	_expect(runtime.add_npc_goal("mina", {
		"goal_id": "schedule_goal",
		"kind": "short_term",
		"action": "study",
		"need": "",
		"priority": 0.5,
		"preferred_activity": "morning_class",
	}), "Runtime should accept a goal tied to an authored schedule activity.")
	_expect(runtime.add_npc_goal("mina", {
		"goal_id": "fallback_goal",
		"kind": "short_term",
		"action": "wander",
		"need": "",
		"priority": 0.55,
	}), "Runtime should accept a competing fallback goal.")
	_expect(runtime.register_npc_behavior_option("mina", {
		"option_id": "study_option",
		"action": "study",
		"serves_needs": [],
	}), "Runtime should expose validated behavior option registration.")
	_expect(runtime.get_npc_planner_suggestion("mina").is_empty(), "No planner output should exist before the first scheduled evaluation.")

	runtime.advance_minutes(4)
	_expect(runtime.get_npc_planner_suggestion("mina").is_empty(), "Planner cadence must not evaluate before its five-minute boundary.")
	var first_events: Array = runtime.advance_minutes(1)
	var first: Dictionary = runtime.get_npc_planner_suggestion("mina")
	_expect(first.get("kind") == "suggestion" and first.get("status") == "suggested", "The five-minute planner tick should publish an advisory suggestion.")
	_expect(first.get("source_id") == "schedule_goal" and first.get("action") == "study", "The planner should select the highest-ranked registered goal.")
	_expect(first.get("evaluation_minute") == 425, "The planner output must record its authoritative evaluation minute.")
	_expect(first_events.is_empty(), "A planner suggestion alone must not emit world events.")
	_expect(runtime.get_npc_snapshot("mina").get("memories", []).is_empty(), "A planner suggestion alone must not create NPC memories.")

	_expect(runtime.cancel_npc_goal("mina", "schedule_goal"), "An active goal should be cancellable through the runtime.")
	_expect(runtime.get_npc_planner_suggestion("mina").is_empty(), "Cancelling the goal must immediately clear its stale suggestion.")
	_expect(not runtime.cancel_npc_goal("mina", "eat_lunch"), "A goal cannot be cancelled twice.")
	_expect(runtime.add_npc_goal("mina", {
		"goal_id": "finish_homework",
		"kind": "short_term",
		"action": "study",
		"need": "",
		"priority": 0.3,
	}), "A replacement goal should be accepted after the previous goal is cancelled.")
	_expect(runtime.submit_npc_interrupt("mina", {
		"interrupt_id": "teacher_call",
		"reason": "teacher_calls",
		"action": "answer_teacher",
		"priority": 1.0,
	}), "Runtime should accept a validated interrupt proposal.")
	runtime.advance_minutes(4)
	_expect(runtime.get_npc_planner_suggestion("mina").is_empty(), "The cancelled goal must not reappear before the next planner cadence.")
	runtime.advance_minutes(1)
	var interrupted: Dictionary = runtime.get_npc_planner_suggestion("mina")
	_expect(interrupted.get("source") == "interrupt" and interrupted.get("source_id") == "teacher_call", "A high-priority interrupt should supersede the current goal suggestion at the next cadence.")
	_expect(interrupted.get("superseded_previous") == true, "The planner should expose that the prior suggestion was superseded.")
	_expect(runtime.get_npc_planner_suggestion("mina").get("action") == "answer_teacher", "The runtime should expose the latest advisory action.")
	var committed_action_count := 0
	for event in runtime.get("simulation_world").event_log.snapshot():
		if str(event.get("event_type", "")) == "npc.need.action.committed":
			committed_action_count += 1
	_expect(committed_action_count == 0, "Neither goal evaluation nor interrupts may commit gameplay actions.")

	runtime.free()
	if failures > 0:
		push_error("Hamsaye NPC planner runtime tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC planner runtime tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
