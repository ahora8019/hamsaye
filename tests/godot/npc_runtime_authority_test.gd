extends SceneTree

var failures: int = 0

const Runtime = preload("res://scripts/world/npc_simulation_runtime.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var runtime = Runtime.new()
	runtime.configure([{"npc_id": "mina"}], 1, 420)
	var world = runtime.get("simulation_world")

	_expect(world.add_npc_goal("mina", {
		"goal_id": "eat_lunch",
		"kind": "short_term",
		"action": "eat",
		"need": "hunger",
		"priority": 0.6,
	}), "World should accept a valid goal proposal.")
	_expect(world.register_npc_behavior_option("mina", {
		"option_id": "eat_option",
		"action": "eat",
		"serves_needs": ["hunger"],
	}), "World should accept a valid advisory behavior option.")

	var event_count_before: int = world.event_log.size()
	var memories_before: Array = world.snapshot_npc("mina").get("memories", [])
	var suggestion: Dictionary = world.propose_npc_decision("mina")
	_expect(suggestion.get("kind") == "suggestion", "Decision evaluation should return an explicitly advisory suggestion.")
	_expect(suggestion.get("action") == "eat", "The decision should select the matching registered behavior option.")
	_expect(world.event_log.size() == event_count_before, "An advisory decision must not append a committed world event.")
	_expect(world.snapshot_npc("mina").get("memories", []) == memories_before, "An advisory decision must not create an NPC memory.")

	# Returned decisions are defensive copies, not handles into agent state.
	suggestion["action"] = "mutated_by_caller"
	_expect(world.decision_agents["mina"].current_decision().get("action") == "eat", "Mutating a returned suggestion must not mutate the agent's retained decision.")

	# Invalid frame deltas must not poison the real-time accumulator.
	runtime.set("automatic_schedule", true)
	runtime.set("real_seconds_per_simulation_minute", 1.0)
	runtime.call("_process", NAN)
	runtime.call("_process", -1.0)
	_expect(world.clock.snapshot().get("minute_of_day") == 420, "Non-finite and negative frame deltas must not advance simulation time.")
	runtime.call("_process", 1.0)
	_expect(world.clock.snapshot().get("minute_of_day") == 421, "A valid frame delta must still advance after invalid deltas were rejected.")

	# The public Runtime fast-forward path must preserve the same authoritative
	# state and emitted events as repeated one-minute advances.
	var definitions := [{"npc_id": "mina"}, {"npc_id": "yui"}]
	var batched_runtime = Runtime.new()
	var stepped_runtime = Runtime.new()
	batched_runtime.configure(definitions, 1, 1438)
	stepped_runtime.configure(definitions, 1, 1438)
	var batched_events: Array = batched_runtime.advance_minutes(5)
	var stepped_events: Array = []
	for _minute in range(5):
		stepped_events.append_array(stepped_runtime.advance_minutes(1))
	_expect(
		batched_runtime.get("simulation_world").snapshot() == stepped_runtime.get("simulation_world").snapshot(),
		"Runtime batch advancement must match repeated one-minute authoritative snapshots across day rollover."
	)
	_expect(batched_events == stepped_events, "Runtime batch advancement must emit the same ordered event sequence as stepped advancement.")

	runtime.free()
	batched_runtime.free()
	stepped_runtime.free()
	if failures > 0:
		push_error("NPC runtime authority tests failed: %d" % failures)
		quit(1)
		return
	print("Hamsaye NPC runtime authority tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
