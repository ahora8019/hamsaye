extends RefCounted
class_name HamsayeSimulationClock

const MINUTES_PER_DAY: int = 24 * 60

var day: int
var minute_of_day: int


func _init(start_day: int = 1, start_minute_of_day: int = 7 * 60) -> void:
	day = maxi(1, start_day)
	minute_of_day = posmod(start_minute_of_day, MINUTES_PER_DAY)
	day += int(start_minute_of_day / MINUTES_PER_DAY)


func advance_minutes(delta_minutes: int) -> bool:
	if delta_minutes <= 0:
		return false

	var total_minutes: int = minute_of_day + delta_minutes
	day += int(total_minutes / MINUTES_PER_DAY)
	minute_of_day = total_minutes % MINUTES_PER_DAY
	return true


func snapshot() -> Dictionary:
	return {
		"day": day,
		"minute_of_day": minute_of_day,
	}
