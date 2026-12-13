extends SceneTree

const SoundEventBus = preload("res://scripts/simulation/npc_sound_event_bus.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_emits_validated_transient_sound_events()
	_test_rejects_malformed_events_without_mutation()
	_test_expires_events_at_the_exact_boundary()
	_test_returns_isolated_sorted_snapshots()
	_test_capacity_is_bounded_and_deterministic()

	if failures > 0:
		push_error("NPC sound event bus tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye NPC sound event bus tests passed.")
	quit(0)


func _test_emits_validated_transient_sound_events() -> void:
	var bus = SoundEventBus.new()
	var event: Dictionary = bus.emit_sound("mina", Vector3(1.0, 0.0, 2.0), 0.7, "footstep", 10.0, 0.8)
	_expect(not event.is_empty(), "A valid sound event must be accepted.")
	_expect(str(event.get("source_id", "")) == "mina", "Sound event must retain its source id.")
	_expect(str(event.get("sound_type", "")) == "footstep", "Sound event must retain its semantic type.")
	_expect(float(event.get("loudness", 0.0)) == 0.7, "Sound event must retain its loudness.")
	_expect(bus.get_active_events(10.2).size() == 1, "A sound must remain active inside its lifetime.")


func _test_rejects_malformed_events_without_mutation() -> void:
	var bus = SoundEventBus.new()
	_expect(bus.emit_sound("", Vector3.ZERO, 0.5, "footstep", 0.0).is_empty(), "Empty source ids must be rejected.")
	_expect(bus.emit_sound("mina", Vector3(NAN, 0.0, 0.0), 0.5, "footstep", 0.0).is_empty(), "Non-finite positions must be rejected.")
	_expect(bus.emit_sound("mina", Vector3.ZERO, 0.0, "footstep", 0.0).is_empty(), "Zero loudness must be rejected.")
	_expect(bus.emit_sound("mina", Vector3.ZERO, 1.1, "footstep", 0.0).is_empty(), "Loudness above one must be rejected.")
	_expect(bus.emit_sound("mina", Vector3.ZERO, 0.5, "", 0.0).is_empty(), "Empty sound types must be rejected.")
	_expect(bus.emit_sound("mina", Vector3.ZERO, 0.5, "footstep", NAN).is_empty(), "Non-finite timestamps must be rejected.")
	_expect(bus.emit_sound("mina", Vector3.ZERO, 0.5, "footstep", 0.0, -1.0).is_empty(), "Non-positive lifetimes must be rejected.")
	_expect(bus.get_active_events(0.0).is_empty(), "Rejected events must not mutate the bus.")


func _test_expires_events_at_the_exact_boundary() -> void:
	var bus = SoundEventBus.new()
	bus.emit_sound("yui", Vector3.ZERO, 0.4, "footstep", 4.0, 0.5)
	_expect(bus.get_active_events(4.499).size() == 1, "An event must remain active just before expiry.")
	_expect(bus.get_active_events(4.5).is_empty(), "An event must expire at its exact expiry timestamp.")
	_expect(bus.get_active_events(4.6).is_empty(), "Expired events must not reappear.")


func _test_returns_isolated_sorted_snapshots() -> void:
	var bus = SoundEventBus.new()
	bus.emit_sound("yui", Vector3.ZERO, 0.4, "footstep", 1.0, 2.0)
	bus.emit_sound("mina", Vector3.ONE, 0.5, "voice", 1.0, 2.0)
	var events: Array = bus.get_active_events(1.5)
	_expect(events.size() == 2, "Both active events must be returned.")
	if events.size() == 2:
		_expect(str(events[0].get("sound_id", "")) < str(events[1].get("sound_id", "")), "Active event snapshots must be ordered by stable sound id.")
		events[0]["source_id"] = "tampered"
	_expect(str(bus.get_active_events(1.5)[0].get("source_id", "")) != "tampered", "Mutating a returned event must not mutate the bus.")


func _test_capacity_is_bounded_and_deterministic() -> void:
	var first = SoundEventBus.new()
	var second = SoundEventBus.new()
	var first_ids: Array[String] = []
	var second_ids: Array[String] = []
	for index in range(140):
		var first_event: Dictionary = first.emit_sound("npc", Vector3(float(index), 0.0, 0.0), 0.5, "test", 0.0, 5.0)
		var second_event: Dictionary = second.emit_sound("npc", Vector3(float(index), 0.0, 0.0), 0.5, "test", 0.0, 5.0)
		first_ids.append(str(first_event.get("sound_id", "")))
		second_ids.append(str(second_event.get("sound_id", "")))
	_expect(first_ids == second_ids, "Identical event sequences must produce identical sound ids.")
	_expect(first.get_active_events(1.0).size() == 128, "The active event buffer must remain bounded.")
	_expect(str(first.get_active_events(1.0)[0].get("sound_id", "")) == first_ids[12], "Overflow must evict the oldest events deterministically.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
