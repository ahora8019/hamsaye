extends SceneTree

const InternalState = preload("res://scripts/simulation/npc_internal_state.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_starts_with_validated_default_needs()
	_test_rejects_invalid_need_values_without_mutation()
	_test_same_time_input_gives_same_output()
	_test_needs_drift_with_elapsed_time_and_sleep()
	_test_emotional_state_follows_needs_deterministically()
	_test_threshold_crossings_are_reported_once()
	_test_custom_needs_are_extensible_but_validated()
	_test_snapshot_is_an_isolated_copy()

	if failures > 0:
		push_error("Hamsaye NPC internal state tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC internal state tests passed.")
	quit(0)


func _test_starts_with_validated_default_needs() -> void:
	var state = InternalState.new()
	var snapshot: Dictionary = state.snapshot()
	var needs: Dictionary = snapshot["needs"]
	_expect(needs.has("hunger"), "Core needs must include hunger.")
	_expect(needs.has("energy"), "Core needs must include energy.")
	_expect(needs.has("social_need"), "Core needs must include social_need.")
	_expect(needs.has("stress"), "Core needs must include stress.")
	for need_name in needs:
		var value: float = needs[need_name]
		_expect(is_finite(value) and value >= 0.0 and value <= 1.0, "Every core need must start inside [0, 1].")
	_expect(InternalState.EMOTIONAL_STATES.has(snapshot["emotional_state"]), "Emotional state must be one of the documented states.")


func _test_rejects_invalid_need_values_without_mutation() -> void:
	var state = InternalState.new()
	var before: Dictionary = state.snapshot()
	_expect(not state.set_need("hunger", NAN), "NaN hunger must be rejected.")
	_expect(not state.set_need("hunger", INF), "Infinite hunger must be rejected.")
	_expect(not state.set_need("hunger", -0.1), "Negative hunger must be rejected.")
	_expect(not state.set_need("hunger", 1.5), "Hunger above 1 must be rejected.")
	_expect(not state.set_need("hunger", "0.4"), "Non-numeric hunger must be rejected.")
	_expect(not state.set_need("grudge_meter", 0.9), "Unknown needs must be rejected.")
	_expect(state.set_need("hunger", 0.4), "A finite in-range value must be accepted.")
	_expect(state.get_need("hunger") == 0.4, "Accepted values must be stored exactly.")
	var after: Dictionary = state.snapshot()
	for need_name in before["needs"]:
		if need_name != "hunger":
			_expect(after["needs"][need_name] == before["needs"][need_name], "Rejected writes must not disturb other needs.")


func _test_same_time_input_gives_same_output() -> void:
	var stepped = InternalState.new()
	var batched = InternalState.new()
	stepped.advance_minutes(60)
	stepped.advance_minutes(120)
	batched.advance_minutes(180)
	var stepped_snapshot: Dictionary = stepped.snapshot()
	var batched_snapshot: Dictionary = batched.snapshot()
	_expect(stepped_snapshot["needs"] == batched_snapshot["needs"], "Identical time input must produce identical needs regardless of batching.")
	_expect(stepped_snapshot["emotional_state"] == batched_snapshot["emotional_state"], "Emotional state must be identical for identical time input.")
	var replayed = InternalState.new()
	replayed.advance_minutes(180)
	_expect(replayed.snapshot()["needs"] == batched_snapshot["needs"], "A fresh run with the same input must be reproducible.")


func _test_needs_drift_with_elapsed_time_and_sleep() -> void:
	var awake = InternalState.new()
	var start_hunger: float = awake.get_need("hunger")
	var start_energy: float = awake.get_need("energy")
	var start_social: float = awake.get_need("social_need")
	awake.advance_minutes(120)
	_expect(awake.get_need("hunger") > start_hunger, "Hunger must rise while awake.")
	_expect(awake.get_need("energy") < start_energy, "Energy must drain while awake.")
	_expect(awake.get_need("social_need") > start_social, "Social need must rise while awake.")

	var sleeping = InternalState.new()
	sleeping.advance_minutes(120, true)
	_expect(sleeping.get_need("energy") > sleeping.get_need("hunger") - 1.0, "Sleeping must be representable.")
	_expect(sleeping.get_need("energy") > 0.5, "Energy must recover while sleeping.")
	_expect(sleeping.get_need("hunger") > start_hunger and sleeping.get_need("hunger") < awake.get_need("hunger"), "Hunger must rise more slowly while sleeping than awake.")

	var saturated = InternalState.new()
	saturated.advance_minutes(5000, true)
	_expect(saturated.get_need("energy") == 1.0, "Energy must clamp at 1 while sleeping long enough.")
	var drained = InternalState.new()
	drained.advance_minutes(5000)
	_expect(drained.get_need("energy") == 0.0, "Energy must clamp at 0 after long wakefulness.")
	_expect(drained.get_need("hunger") == 1.0, "Hunger must clamp at 1 after long wakefulness.")


func _test_emotional_state_follows_needs_deterministically() -> void:
	var state = InternalState.new()
	state.set_need("stress", 0.9)
	_expect(state.snapshot()["emotional_state"] == "stressed", "High stress must dominate the emotional state.")
	state.set_need("stress", 0.2)
	state.set_need("energy", 0.1)
	_expect(state.snapshot()["emotional_state"] == "exhausted", "Very low energy must surface as exhaustion when stress is low.")
	state.set_need("energy", 0.8)
	state.set_need("hunger", 0.9)
	_expect(state.snapshot()["emotional_state"] == "famished", "Very high hunger must surface as famished when other needs are fine.")
	state.set_need("hunger", 0.3)
	state.set_need("social_need", 0.85)
	_expect(state.snapshot()["emotional_state"] == "lonely", "High social need must surface as lonely when other needs are fine.")
	state.set_need("social_need", 0.2)
	_expect(state.snapshot()["emotional_state"] == "content", "Comfortable needs must surface as content.")
	_expect(state.snapshot()["emotional_state"] == "content", "Repeated reads without input changes must be stable.")


func _test_threshold_crossings_are_reported_once() -> void:
	var state = InternalState.new()
	state.advance_minutes(1000)
	var events: Array = state.pop_threshold_events()
	var hunger_crossings: int = 0
	for event in events:
		if event["need"] == "hunger" and event["direction"] == "up" and event["threshold"] == 0.85:
			hunger_crossings += 1
	_expect(hunger_crossings == 1, "A rising hunger threshold must be reported exactly once.")
	_expect(state.pop_threshold_events().is_empty(), "Threshold events must be consumed by the pop call and not re-reported.")

	var calming = InternalState.new()
	calming.set_need("stress", 0.95)
	var relax_events: Array = calming.pop_threshold_events()
	_expect(relax_events.is_empty(), "Explicit writes must not fabricate threshold events.")
	calming.advance_minutes(400)
	var down_events: Array = calming.pop_threshold_events()
	var stress_down: bool = false
	for event in down_events:
		if event["need"] == "stress" and event["direction"] == "down" and event["threshold"] == 0.8:
			stress_down = true
	_expect(stress_down, "A falling stress value must be reported as a downward crossing exactly once.")


func _test_custom_needs_are_extensible_but_validated() -> void:
	var state = InternalState.new()
	_expect(state.register_custom_need("", {"initial": 0.1, "awake_drift_per_minute": 0.001}) == false, "Empty custom need names must be rejected.")
	_expect(state.register_custom_need("focus", {"initial": 1.5, "awake_drift_per_minute": 0.001}) == false, "Out-of-range initial values must be rejected.")
	_expect(state.register_custom_need("focus", {"initial": 0.2, "awake_drift_per_minute": NAN}) == false, "Non-finite drift must be rejected.")
	_expect(state.register_custom_need("focus", {"initial": 0.2, "awake_drift_per_minute": -0.0005}), "A valid custom need must register.")
	_expect(state.register_custom_need("focus", {"initial": 0.1, "awake_drift_per_minute": 0.001}) == false, "Duplicate custom needs must be rejected.")
	_expect(state.register_custom_need("hunger", {"initial": 0.1, "awake_drift_per_minute": 0.001}) == false, "Custom needs must not shadow core needs.")
	var before: float = state.get_need("focus")
	state.advance_minutes(100)
	_expect(state.get_need("focus") < before, "Custom need drift must be applied by advance_minutes.")
	_expect(not state.set_need("focus", 2.0), "Custom needs must validate writes.")
	_expect(state.set_need("focus", 0.7), "Custom needs must accept validated writes.")
	_expect(state.snapshot()["needs"].has("focus"), "Custom needs must appear in the snapshot.")
	_expect(state.snapshot()["emotional_state"] is String, "Custom needs must not break the emotional state contract.")


func _test_snapshot_is_an_isolated_copy() -> void:
	var state = InternalState.new()
	var snapshot: Dictionary = state.snapshot()
	snapshot["needs"]["hunger"] = 0.99
	snapshot["emotional_state"] = "tampered"
	_expect(state.get_need("hunger") != 0.99, "Mutating a returned snapshot must not touch internal state.")
	_expect(state.snapshot()["emotional_state"] != "tampered", "Mutating a returned snapshot must not change derived state.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
