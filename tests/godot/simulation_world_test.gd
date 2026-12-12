extends SceneTree

const SimulationWorld = preload("res://scripts/simulation/simulation_world.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_initializes_npcs_at_world_time()
	_test_does_not_repeat_unchanged_activity()
	_test_advances_clock_and_agents_together()
	_test_processes_intermediate_schedule_transitions()
	_test_emits_transitions_in_stable_npc_order()
	_test_adds_day_to_transition_events()
	_test_rejects_invalid_deltas_without_mutation()
	_test_snapshots_npcs_in_stable_order()

	if failures > 0:
		push_error("Hamsaye simulation world tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye simulation world tests passed.")
	quit(0)


func _test_initializes_npcs_at_world_time() -> void:
	var world = SimulationWorld.new([
		{
			"npc_id": "npc_a",
			"schedule": [
				{"activity_id": "morning_walk", "location_id": "park", "start_minute": 400, "end_minute": 450}
			]
		}
	])
	var state: Dictionary = world.snapshot()["npcs"][0]
	_expect(state.get("activity_id") == "morning_walk", "NPC should resolve its activity at the world's initial time.")
	_expect(state.get("location_id") == "park", "Initial NPC state should include its scheduled location.")


func _test_advances_clock_and_agents_together() -> void:
	var world = SimulationWorld.new([
		{
			"npc_id": "npc_a",
			"schedule": [
				{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 540}
			]
		}
	], 1, 479)
	var events: Array = world.advance_minutes(1)
	var snapshot: Dictionary = world.snapshot()
	_expect(snapshot["clock"] == {"day": 1, "minute_of_day": 480}, "World clock should advance by the requested delta.")
	_expect(snapshot["npcs"][0]["activity_id"] == "class", "NPC schedule should resolve against the advanced world time.")
	_expect(events.size() == 1, "Entering a scheduled activity should emit one transition.")


func _test_emits_transitions_in_stable_npc_order() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_z", "schedule": [
			{"activity_id": "study", "location_id": "library", "start_minute": 600, "end_minute": 700}
		]},
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "club", "location_id": "gym", "start_minute": 600, "end_minute": 700}
		]}
	], 1, 599)
	var events: Array = world.advance_minutes(1)
	_expect(events.size() == 2, "Both NPCs should emit a transition at the same world minute.")
	_expect(events[0].get("npc_id") == "npc_a", "Events should be ordered by NPC id, not input order.")
	_expect(events[1].get("npc_id") == "npc_z", "Stable ordering should include every transitioning NPC.")


func _test_adds_day_to_transition_events() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "night_shift", "location_id": "station", "start_minute": 0, "end_minute": 10}
		]}
	], 2, 23 * 60 + 59)
	var events: Array = world.advance_minutes(1)
	_expect(events.size() == 1, "Crossing midnight into a scheduled activity should emit a transition.")
	_expect(events[0].get("day") == 3, "Transition event should carry the new in-game day.")
	_expect(events[0].get("minute_of_day") == 0, "Transition event should carry the new minute of day.")


func _test_rejects_invalid_deltas_without_mutation() -> void:
	var world = SimulationWorld.new([], 4, 600)
	var before: Dictionary = world.snapshot()
	_expect(world.advance_minutes(0).is_empty(), "Zero-minute advance should emit no events.")
	_expect(world.advance_minutes(-10).is_empty(), "Negative-minute advance should emit no events.")
	_expect(world.snapshot() == before, "Rejected deltas must not change clock or NPC state.")


func _test_snapshots_npcs_in_stable_order() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_c", "schedule": []},
		{"npc_id": "npc_a", "schedule": []},
		{"npc_id": "npc_b", "schedule": []}
	])
	var npcs: Array = world.snapshot()["npcs"]
	_expect(npcs[0]["npc_id"] == "npc_a", "Snapshots should sort NPCs by id.")
	_expect(npcs[1]["npc_id"] == "npc_b", "Snapshots should keep deterministic order.")
	_expect(npcs[2]["npc_id"] == "npc_c", "Snapshots should include all registered NPCs.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _test_does_not_repeat_unchanged_activity() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "study", "location_id": "library", "start_minute": 400, "end_minute": 500}
		]}
	], 1, 420)
	var events: Array = world.advance_minutes(1)
	_expect(events.is_empty(), "World should not repeat an activity event while an NPC remains in the same activity.")


func _test_processes_intermediate_schedule_transitions() -> void:
	var world = SimulationWorld.new([
		{"npc_id": "npc_a", "schedule": [
			{"activity_id": "class", "location_id": "room_1", "start_minute": 480, "end_minute": 500},
			{"activity_id": "club", "location_id": "gym", "start_minute": 520, "end_minute": 540}
		]}
	], 1, 479)
	var events: Array = world.advance_minutes(61)
	_expect(events.size() == 4, "Large time advances should preserve every intermediate activity transition.")
	if events.size() == 4:
		_expect(events[0]["minute_of_day"] == 480, "First transition should occur at the class start.")
		_expect(events[0]["activity_id"] == "class", "First transition should enter class.")
		_expect(events[1]["minute_of_day"] == 500, "Second transition should occur when class ends.")
		_expect(events[1]["activity_id"] == "idle", "Second transition should enter idle fallback.")
		_expect(events[2]["minute_of_day"] == 520, "Third transition should occur at club start.")
		_expect(events[2]["activity_id"] == "club", "Third transition should enter club.")
		_expect(events[3]["minute_of_day"] == 540, "Fourth transition should occur when club ends.")
		_expect(events[3]["activity_id"] == "idle", "Fourth transition should return to idle.")
