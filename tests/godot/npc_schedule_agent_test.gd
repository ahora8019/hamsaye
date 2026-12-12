extends SceneTree

const ScheduleAgent = preload("res://scripts/simulation/npc_schedule_agent.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_selects_activity_inside_window()
	_test_uses_half_open_time_windows()
	_test_falls_back_to_idle()
	_test_emits_only_real_transitions()
	_test_resolves_overlaps_deterministically()

	if failures > 0:
		push_error("NPC schedule agent tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC schedule agent tests passed.")
	quit(0)


func _test_selects_activity_inside_window() -> void:
	var agent = ScheduleAgent.new("npc_a", [
		{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 540}
	])
	var transition: Dictionary = agent.update_for_minute(500)
	_expect(transition.get("activity_id") == "class", "Agent should select the scheduled class.")
	_expect(transition.get("location_id") == "room_1", "Agent should carry the activity location.")


func _test_uses_half_open_time_windows() -> void:
	var agent = ScheduleAgent.new("npc_a", [
		{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 540}
	])
	_expect(agent.update_for_minute(480).get("activity_id") == "class", "Activity should start at its start minute.")
	_expect(agent.update_for_minute(540).get("activity_id") == "idle", "Activity should end at its end minute.")


func _test_falls_back_to_idle() -> void:
	var agent = ScheduleAgent.new("npc_b", [])
	var transition: Dictionary = agent.update_for_minute(600)
	_expect(transition.get("activity_id") == "idle", "Agent without a matching schedule should idle.")
	_expect(transition.get("location_id") == "", "Idle fallback should not invent a location.")


func _test_emits_only_real_transitions() -> void:
	var agent = ScheduleAgent.new("npc_c", [
		{"activity_id": "study", "location_id": "library", "start_minute": 600, "end_minute": 720}
	])
	var first: Dictionary = agent.update_for_minute(610)
	var second: Dictionary = agent.update_for_minute(611)
	_expect(not first.is_empty(), "First activity selection should emit a transition.")
	_expect(second.is_empty(), "Same activity on the next tick should not emit a duplicate transition.")


func _test_resolves_overlaps_deterministically() -> void:
	var agent = ScheduleAgent.new("npc_d", [
		{"activity_id": "club", "location_id": "gym", "start_minute": 600, "end_minute": 700, "priority": 1},
		{"activity_id": "class", "location_id": "room_2", "start_minute": 600, "end_minute": 700, "priority": 5}
	])
	var transition: Dictionary = agent.update_for_minute(650)
	_expect(transition.get("activity_id") == "class", "Higher-priority overlapping activity should win.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
