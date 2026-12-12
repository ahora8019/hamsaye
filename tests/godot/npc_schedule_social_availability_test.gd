extends SceneTree

const ScheduleAgent = preload("res://scripts/simulation/npc_schedule_agent.gd")
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_defaults_to_available_when_activity_does_not_specify_policy()
	_test_exposes_busy_policy_from_active_schedule()
	_test_returns_to_available_after_busy_activity_ends()
	if failures > 0:
		push_error("NPC schedule social availability tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC schedule social availability tests passed.")
	quit(0)


func _test_defaults_to_available_when_activity_does_not_specify_policy() -> void:
	var agent = ScheduleAgent.new("mina", [{"activity_id": "walk", "location_id": "park", "start_minute": 400, "end_minute": 500}])
	agent.update_for_minute(420)
	_expect(agent.snapshot().get("social_availability") == "available", "Existing schedules should remain socially available by default.")


func _test_exposes_busy_policy_from_active_schedule() -> void:
	var agent = ScheduleAgent.new("mina", [{"activity_id": "exam", "location_id": "school", "start_minute": 400, "end_minute": 500, "social_availability": "busy"}])
	agent.update_for_minute(420)
	_expect(agent.snapshot().get("social_availability") == "busy", "Active schedule may mark an NPC busy.")


func _test_returns_to_available_after_busy_activity_ends() -> void:
	var agent = ScheduleAgent.new("mina", [
		{"activity_id": "exam", "location_id": "school", "start_minute": 400, "end_minute": 420, "social_availability": "busy"},
		{"activity_id": "walk", "location_id": "park", "start_minute": 420, "end_minute": 500}
	])
	agent.update_for_minute(410)
	agent.update_for_minute(420)
	_expect(agent.snapshot().get("social_availability") == "available", "Availability should follow the newly active schedule block.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
