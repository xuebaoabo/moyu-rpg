class_name RangerHuntingRhythmRuntime
extends RefCounted

var _cooldown_reduction_seconds := 0.0
var _trigger_count := 0
var _time_epsilon := 0.0


func _init(
	_profession_level: int,
	profession_parameters: Dictionary,
	time_epsilon: float
) -> void:
	_cooldown_reduction_seconds = float(
		profession_parameters.get(
			"hunting_rhythm_cooldown_reduction_seconds", 0.0
		)
	)
	_time_epsilon = time_epsilon


func is_valid() -> bool:
	return _cooldown_reduction_seconds > 0.0 and _time_epsilon > 0.0


func on_player_critical_damage_packet_resolved(
	current_time: float, next_ready_times: Dictionary
) -> Dictionary:
	if not is_valid():
		return {}
	var earliest_ready_at := current_time + _time_epsilon
	var updated_times := next_ready_times.duplicate(true)
	var changed_skills: Array[String] = []
	var skill_ids: Array[String] = []
	for skill_id_value in updated_times:
		skill_ids.append(String(skill_id_value))
	skill_ids.sort()
	for skill_id in skill_ids:
		var ready_at := float(updated_times.get(skill_id, INF))
		if not is_finite(ready_at):
			continue
		var reduced_ready_at := maxf(
			earliest_ready_at, ready_at - _cooldown_reduction_seconds
		)
		if reduced_ready_at < ready_at:
			updated_times[skill_id] = reduced_ready_at
			changed_skills.append(skill_id)
	_trigger_count += 1
	return {
		"action": "hunting_rhythm_triggered",
		"cooldown_reduction_seconds": _cooldown_reduction_seconds,
		"trigger_count": _trigger_count,
		"changed_skill_ids": changed_skills,
		"next_ready_times": updated_times,
	}


func get_snapshot() -> Dictionary:
	return {
		"passive_id": "ranger_hunting_rhythm",
		"cooldown_reduction_seconds": _cooldown_reduction_seconds,
		"trigger_count": _trigger_count,
	}
