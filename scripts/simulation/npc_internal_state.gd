extends RefCounted
class_name HamsayeNpcInternalState

## Deterministic internal state for one NPC: needs, emotional state, and
## threshold crossings. Pure data + math; it never references the world,
## scenes, or other NPCs, and identical time inputs always produce
## identical outputs. No random-number state is involved.

const EMOTIONAL_STATES: Array[String] = [
	"calm", "content", "restless", "exhausted", "famished", "stressed", "lonely",
]
const CORE_NEEDS: Array[String] = ["hunger", "energy", "social_need", "stress"]

# Watched thresholds fire once per crossing via pop_threshold_events().
const WATCHED_THRESHOLDS: Dictionary = {
	"hunger": [0.85],
	"energy": [0.15],
	"social_need": [0.8],
	"stress": [0.8],
}

# Initial tuning values; documented constants, not canon.
const DEFAULT_NEEDS: Dictionary = {
	"hunger": 0.3,
	"energy": 0.8,
	"social_need": 0.3,
	"stress": 0.2,
}
const STRESS_BASELINE: float = 0.2
const HUNGER_RISE_PER_MINUTE_AWAKE: float = 0.0008
const HUNGER_RISE_PER_MINUTE_SLEEPING: float = 0.0004
const ENERGY_DRAIN_PER_MINUTE_AWAKE: float = 0.0008
const ENERGY_RECOVER_PER_MINUTE_SLEEPING: float = 0.002
const SOCIAL_RISE_PER_MINUTE_AWAKE: float = 0.0006
const STRESS_RELAX_PER_MINUTE: float = 0.0005

var _needs: Dictionary = {}
var _custom_needs: Dictionary = {}
var _threshold_events: Array = []


func _init() -> void:
	for need_name in DEFAULT_NEEDS:
		_needs[need_name] = DEFAULT_NEEDS[need_name]


func get_need(need_name: String) -> float:
	return _needs.get(need_name, -1.0)


func set_need(need_name: String, value: Variant) -> bool:
	if not _needs.has(need_name):
		return false
	if not _is_valid_need_value(value):
		return false
	_needs[need_name] = float(value)
	return true


## Registers a new need for future extension. config keys:
##   initial (required, [0, 1]); awake_drift_per_minute (required, finite,
##   may be negative); sleeping_drift_per_minute (optional, default 0.0);
##   higher_is_urgent (optional bool, default true). Custom needs share the
##   validation and snapshot contract with core needs but do not emit
##   threshold events. Core needs cannot be shadowed.
func register_custom_need(need_name: String, config: Dictionary) -> bool:
	var clean_name: String = need_name.strip_edges()
	if clean_name.is_empty() or CORE_NEEDS.has(clean_name) or _custom_needs.has(clean_name):
		return false
	if not _is_valid_need_value(config.get("initial")):
		return false
	var awake_drift: Variant = config.get("awake_drift_per_minute")
	if not _is_finite_number(awake_drift):
		return false
	var sleeping_drift: float = 0.0
	if config.has("sleeping_drift_per_minute"):
		if not _is_finite_number(config.get("sleeping_drift_per_minute")):
			return false
		sleeping_drift = float(config["sleeping_drift_per_minute"])
	var higher_is_urgent: bool = true
	if config.has("higher_is_urgent"):
		if not config["higher_is_urgent"] is bool:
			return false
		higher_is_urgent = config["higher_is_urgent"]
	_custom_needs[clean_name] = {
		"initial": float(config["initial"]),
		"awake_drift_per_minute": float(awake_drift),
		"sleeping_drift_per_minute": sleeping_drift,
		"higher_is_urgent": higher_is_urgent,
	}
	_needs[clean_name] = float(config["initial"])
	return true


func custom_need_names() -> Array[String]:
	var names: Array[String] = []
	for need_name in _custom_needs:
		names.append(need_name)
	return names


## Advances autonomous drift one simulated minute at a time so batched and
## stepped progression share one code path (same parity discipline as the
## world tick pipeline). Zero or negative deltas are no-ops.
func advance_minutes(delta_minutes: int, sleeping: bool = false) -> void:
	if delta_minutes <= 0:
		return
	for _minute in range(delta_minutes):
		var before: Dictionary = _needs.duplicate()
		_drift_one_minute(sleeping)
		_collect_threshold_crossings(before)


## Returns and clears buffered threshold-crossing events. Events are plain
## dictionaries {need, threshold, direction}; they are internal-state
## observations, not world events.
func pop_threshold_events() -> Array:
	var events: Array = _threshold_events.duplicate()
	_threshold_events.clear()
	return events


func snapshot() -> Dictionary:
	var needs_copy: Dictionary = {}
	for need_name in _needs:
		needs_copy[need_name] = _needs[need_name]
	return {
		"needs": needs_copy,
		"emotional_state": _derive_emotional_state(),
	}


func _drift_one_minute(sleeping: bool) -> void:
	if sleeping:
		_needs["hunger"] = _clamp01(_needs["hunger"] + HUNGER_RISE_PER_MINUTE_SLEEPING)
		_needs["energy"] = _clamp01(_needs["energy"] + ENERGY_RECOVER_PER_MINUTE_SLEEPING)
		# Social need does not accumulate during sleep.
	else:
		_needs["hunger"] = _clamp01(_needs["hunger"] + HUNGER_RISE_PER_MINUTE_AWAKE)
		_needs["energy"] = _clamp01(_needs["energy"] - ENERGY_DRAIN_PER_MINUTE_AWAKE)
		_needs["social_need"] = _clamp01(_needs["social_need"] + SOCIAL_RISE_PER_MINUTE_AWAKE)
	# Stress relaxes toward its baseline in both modes; stimuli raise it
	# only through validated set_need() writes.
	var stress: float = _needs["stress"]
	if stress > STRESS_BASELINE:
		_needs["stress"] = _clamp01(maxf(STRESS_BASELINE, stress - STRESS_RELAX_PER_MINUTE))
	elif stress < STRESS_BASELINE:
		_needs["stress"] = _clamp01(minf(STRESS_BASELINE, stress + STRESS_RELAX_PER_MINUTE))
	for need_name in _custom_needs:
		var config: Dictionary = _custom_needs[need_name]
		var drift: float = config["awake_drift_per_minute"] if not sleeping else config["sleeping_drift_per_minute"]
		_needs[need_name] = _clamp01(_needs[need_name] + drift)


func _collect_threshold_crossings(before: Dictionary) -> void:
	for need_name in WATCHED_THRESHOLDS:
		var thresholds: Array = WATCHED_THRESHOLDS[need_name]
		var was: float = before[need_name]
		var now: float = _needs[need_name]
		for threshold in thresholds:
			var mark: float = float(threshold)
			if was < mark and now >= mark:
				_threshold_events.append({"need": need_name, "threshold": mark, "direction": "up"})
			elif was >= mark and now < mark:
				_threshold_events.append({"need": need_name, "threshold": mark, "direction": "down"})


func _derive_emotional_state() -> String:
	# Documented precedence: stress, exhaustion, hunger, loneliness, then
	# general restlessness, then contentment, then calm.
	if _needs["stress"] >= 0.8:
		return "stressed"
	if _needs["energy"] <= 0.15:
		return "exhausted"
	if _needs["hunger"] >= 0.85:
		return "famished"
	if _needs["social_need"] >= 0.8:
		return "lonely"
	if _needs["hunger"] >= 0.6 or _needs["energy"] <= 0.4:
		return "restless"
	if _needs["energy"] >= 0.7 and _needs["stress"] <= 0.3 and _needs["hunger"] <= 0.6:
		return "content"
	return "calm"


func _is_valid_need_value(value: Variant) -> bool:
	if not _is_finite_number(value):
		return false
	var as_float: float = float(value)
	return as_float >= 0.0 and as_float <= 1.0


func _is_finite_number(value: Variant) -> bool:
	if value is float or value is int:
		return is_finite(float(value))
	return false


func _clamp01(value: float) -> float:
	return clampf(value, 0.0, 1.0)
