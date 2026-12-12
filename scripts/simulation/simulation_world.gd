extends RefCounted
class_name HamsayeSimulationWorld

const SimulationClock = preload("res://scripts/simulation/simulation_clock.gd")
const ScheduleAgent = preload("res://scripts/simulation/npc_schedule_agent.gd")
const WorldEventLog = preload("res://scripts/simulation/world_event_log.gd")

var clock
var npc_agents: Dictionary = {}
var event_log = WorldEventLog.new()


func _init(
	npc_definitions: Array = [],
	start_day: int = 1,
	start_minute_of_day: int = 7 * 60
) -> void:
	clock = SimulationClock.new(start_day, start_minute_of_day)

	for definition in npc_definitions:
		if not definition is Dictionary:
			continue

		var npc_id: String = str(definition.get("npc_id", ""))
		if npc_id.is_empty() or npc_agents.has(npc_id):
			continue

		var schedule: Array = []
		var schedule_value = definition.get("schedule", [])
		if schedule_value is Array:
			schedule = schedule_value

		var agent = ScheduleAgent.new(npc_id, schedule)
		# Resolve the initial state silently; construction is not a world event.
		agent.update_for_minute(clock.minute_of_day)
		npc_agents[npc_id] = agent


func advance_minutes(delta_minutes: int) -> Array:
	if delta_minutes <= 0:
		return []

	var events: Array = []
	var ordered_npc_ids: Array = npc_agents.keys()
	ordered_npc_ids.sort()

	# Process each simulation minute so large advances cannot skip schedule boundaries.
	for _minute in range(delta_minutes):
		clock.advance_minutes(1)
		for npc_id in ordered_npc_ids:
			var event: Dictionary = npc_agents[npc_id].update_for_minute(clock.minute_of_day)
			if event.is_empty():
				continue

			event["day"] = clock.day
			event["event_id"] = "d%d_m%d_npc_%s_activity_%s" % [clock.day, clock.minute_of_day, npc_id, event["activity_id"]]
			if event_log.append_event(event):
				events.append(event)

	return events


func snapshot() -> Dictionary:
	var npc_snapshots: Array = []
	var ordered_npc_ids: Array = npc_agents.keys()
	ordered_npc_ids.sort()

	for npc_id in ordered_npc_ids:
		npc_snapshots.append(npc_agents[npc_id].snapshot())

	return {
		"clock": clock.snapshot(),
		"npcs": npc_snapshots,
		"events": event_log.snapshot(),
	}
