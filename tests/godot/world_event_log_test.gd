extends SceneTree

const WorldEventLog = preload("res://scripts/simulation/world_event_log.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_appends_events_with_monotonic_sequence()
	_test_rejects_duplicate_event_ids()
	_test_rejects_malformed_events()
	_test_rejects_wrong_types_and_incompatible_payloads()
	_test_rejects_wrong_types_and_incompatible_payloads()
	_test_returns_defensive_copies()
	_test_snapshot_preserves_event_order()

	if failures > 0:
		push_error("Hamsaye world event log tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye world event log tests passed.")
	quit(0)


func _test_appends_events_with_monotonic_sequence() -> void:
	var log = WorldEventLog.new()
	var first_ok: bool = log.append_event({
		"event_id": "event_001",
		"event_type": "npc.activity.changed",
		"day": 1,
		"minute_of_day": 480,
		"payload": {"npc_id": "npc_a", "activity_id": "class"}
	})
	var second_ok: bool = log.append_event({
		"event_id": "event_002",
		"event_type": "school.bell.rang",
		"day": 1,
		"minute_of_day": 500,
		"payload": {}
	})
	var events: Array = log.snapshot()
	_expect(first_ok and second_ok, "Valid world events should be appended.")
	_expect(events.size() == 2, "Both valid events should be retained.")
	_expect(events[0]["sequence"] == 1, "First event should have sequence 1.")
	_expect(events[1]["sequence"] == 2, "Second event should have sequence 2.")


func _test_rejects_duplicate_event_ids() -> void:
	var log = WorldEventLog.new()
	var event := {
		"event_id": "same_id",
		"event_type": "test.event",
		"day": 1,
		"minute_of_day": 1
	}
	_expect(log.append_event(event), "First event id should be accepted.")
	_expect(not log.append_event(event), "Duplicate event id should be rejected.")
	_expect(log.snapshot().size() == 1, "Duplicate should not change the log.")


func _test_rejects_malformed_events() -> void:
	var log = WorldEventLog.new()
	_expect(not log.append_event({}), "Empty event should be rejected.")
	_expect(not log.append_event({"event_id": "x", "event_type": "test", "day": 0, "minute_of_day": 1}), "Day zero should be rejected.")
	_expect(not log.append_event({"event_id": "y", "event_type": "test", "day": 1, "minute_of_day": 1440}), "Minute outside the day should be rejected.")
	_expect(log.snapshot().is_empty(), "Invalid events should never enter the log.")


func _test_returns_defensive_copies() -> void:
	var log = WorldEventLog.new()
	var payload := {"nested": {"value": "original"}}
	log.append_event({
		"event_id": "copy_test",
		"event_type": "test.event",
		"day": 1,
		"minute_of_day": 5,
		"payload": payload
	})
	payload["nested"]["value"] = "mutated"
	var snapshot: Array = log.snapshot()
	snapshot[0]["payload"]["nested"]["value"] = "also_mutated"
	var fresh: Array = log.snapshot()
	_expect(fresh[0]["payload"]["nested"]["value"] == "original", "Log contents must be isolated from caller and snapshot mutation.")


func _test_snapshot_preserves_event_order() -> void:
	var log = WorldEventLog.new()
	log.append_event({"event_id": "first", "event_type": "test", "day": 1, "minute_of_day": 1})
	log.append_event({"event_id": "second", "event_type": "test", "day": 1, "minute_of_day": 2})
	var events: Array = log.snapshot()
	_expect(events[0]["event_id"] == "first" and events[1]["event_id"] == "second", "Snapshot should preserve append order.")



func _test_rejects_wrong_types_and_incompatible_payloads() -> void:
	var log = WorldEventLog.new()
	var valid_base := {"event_id": "strict_event", "event_type": "test.event", "day": 1, "minute_of_day": 10, "payload": {}}
	var bad_id: Dictionary = valid_base.duplicate(true)
	bad_id["event_id"] = 42
	var bad_type: Dictionary = valid_base.duplicate(true)
	bad_type["event_type"] = ["not", "a", "type"]
	var bad_day: Dictionary = valid_base.duplicate(true)
	bad_day["day"] = 1.5
	var bad_minute: Dictionary = valid_base.duplicate(true)
	bad_minute["minute_of_day"] = "10"
	var bad_payload: Dictionary = valid_base.duplicate(true)
	bad_payload["payload"] = ["not", "a", "dictionary"]
	var whitespace_id: Dictionary = valid_base.duplicate(true)
	whitespace_id["event_id"] = "   "
	_expect(not log.append_event(bad_id), "Non-string event identities must be rejected, not coerced.")
	_expect(not log.append_event(bad_type), "Non-string event types must be rejected, not coerced.")
	_expect(not log.append_event(bad_day), "Fractional timestamps must be rejected.")
	_expect(not log.append_event(bad_minute), "String timestamps must be rejected.")
	_expect(not log.append_event(bad_payload), "Incompatible event payloads must be rejected.")
	_expect(not log.append_event(whitespace_id), "Whitespace-only event identities must be rejected.")
	_expect(log.size() == 0, "Rejected event shapes must not mutate the authoritative log.")


func _test_rejects_wrong_types_and_incompatible_payloads() -> void:
	var log = WorldEventLog.new()
	var valid_base := {"event_id": "strict_event", "event_type": "test.event", "day": 1, "minute_of_day": 10, "payload": {}}
	var bad_id: Dictionary = valid_base.duplicate(true)
	bad_id["event_id"] = 42
	var bad_type: Dictionary = valid_base.duplicate(true)
	bad_type["event_type"] = ["not", "a", "type"]
	var bad_day: Dictionary = valid_base.duplicate(true)
	bad_day["day"] = 1.5
	var bad_minute: Dictionary = valid_base.duplicate(true)
	bad_minute["minute_of_day"] = "10"
	var bad_payload: Dictionary = valid_base.duplicate(true)
	bad_payload["payload"] = ["not", "a", "dictionary"]
	var whitespace_id: Dictionary = valid_base.duplicate(true)
	whitespace_id["event_id"] = "   "
	_expect(not log.append_event(bad_id), "Non-string event identities must be rejected, not coerced.")
	_expect(not log.append_event(bad_type), "Non-string event types must be rejected, not coerced.")
	_expect(not log.append_event(bad_day), "Fractional timestamps must be rejected.")
	_expect(not log.append_event(bad_minute), "String timestamps must be rejected.")
	_expect(not log.append_event(bad_payload), "Incompatible event payloads must be rejected.")
	_expect(not log.append_event(whitespace_id), "Whitespace-only event identities must be rejected.")
	_expect(log.size() == 0, "Rejected event shapes must not mutate the authoritative log.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
