extends SceneTree

const SimulationClock = preload("res://scripts/simulation/simulation_clock.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_initial_state()
	_test_advances_minutes()
	_test_rolls_over_to_next_day()
	_test_rejects_non_positive_deltas()

	if failures > 0:
		push_error("Hamsaye simulation clock tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye simulation clock tests passed.")
	quit(0)


func _test_initial_state() -> void:
	var clock = SimulationClock.new()
	_expect(clock.snapshot() == {"day": 1, "minute_of_day": 420}, "Clock should start at day 1, 07:00.")


func _test_advances_minutes() -> void:
	var clock = SimulationClock.new(3, 8 * 60 + 15)
	_expect(clock.advance_minutes(35), "Positive time delta should be accepted.")
	_expect(clock.snapshot() == {"day": 3, "minute_of_day": 8 * 60 + 50}, "Clock should advance by the requested minutes.")


func _test_rolls_over_to_next_day() -> void:
	var clock = SimulationClock.new(2, 23 * 60 + 59)
	_expect(clock.advance_minutes(2), "Midnight-crossing delta should be accepted.")
	_expect(clock.snapshot() == {"day": 3, "minute_of_day": 1}, "Clock should roll over and preserve remaining minutes.")


func _test_rejects_non_positive_deltas() -> void:
	var clock = SimulationClock.new(4, 600)
	_expect(not clock.advance_minutes(0), "Zero-minute delta must be rejected.")
	_expect(not clock.advance_minutes(-5), "Negative-minute delta must be rejected.")
	_expect(clock.snapshot() == {"day": 4, "minute_of_day": 600}, "Rejected deltas must not mutate time.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
