class_name CultivationTimeSettlementService
extends RefCounted

const MAX_INTEGER := 9223372036854775807
const FLOOR_EPSILON := 0.000000001

var _character_state
var _cultivation_state
var _wallet
var _rules
var _feature_unlock_resolver
var _character_progression_service

var _cultivation_remainder := 0.0
var _insight_remainders: Dictionary = {}


func _init(dependencies: Dictionary = {}) -> void:
	_character_state = dependencies.get("character_state")
	_cultivation_state = dependencies.get("cultivation_state")
	_wallet = dependencies.get("wallet")
	_rules = dependencies.get("rules")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_character_progression_service = dependencies.get(
		"character_progression_service"
	)


func is_valid() -> bool:
	return (
		_object_has_methods(_character_state, ["to_dictionary"])
		and _object_has_methods(
			_cultivation_state,
			["is_valid", "to_dictionary", "can_restore_snapshot", "restore_snapshot"]
		)
		and bool(_cultivation_state.call("is_valid"))
		and _object_has_methods(
			_wallet,
			["can_apply_delta", "apply_delta", "to_dictionary", "restore_snapshot"]
		)
		and _object_has_methods(
			_rules,
			[
				"is_valid",
				"cultivation_per_minute",
				"insight_per_minute",
				"normalize_technique_growth",
				"get_plot",
				"get_crop",
				"crop_growth_multiplier",
			]
		)
		and bool(_rules.call("is_valid"))
		and _object_has_methods(_feature_unlock_resolver, ["is_unlocked"])
		and _object_has_methods(
			_character_progression_service,
			["preview_character_growth", "apply_character_growth"]
		)
	)


func settle_elapsed(elapsed_seconds: float) -> Dictionary:
	var empty_result := _success_result(elapsed_seconds)
	if not is_valid():
		return _failure("invalid_dependencies", elapsed_seconds)
	if not is_finite(elapsed_seconds) or elapsed_seconds < 0.0:
		return _failure("invalid_elapsed", elapsed_seconds)
	if is_zero_approx(elapsed_seconds):
		return empty_result

	var cultivation_before: Dictionary = _cultivation_state.call("to_dictionary")
	var plan := _build_plan(cultivation_before, elapsed_seconds)
	if not bool(plan.get("success", false)):
		return _failure(String(plan.get("error", "settlement_plan_failed")), elapsed_seconds)
	var cultivation_gain := int(plan.get("cultivation_gain", 0))
	var character_preview = _character_progression_service.call(
		"preview_character_growth", _character_state, 0, cultivation_gain
	)
	if not _progression_succeeded(character_preview):
		return _failure("character_growth_preflight_failed", elapsed_seconds)
	var wallet_delta: Dictionary = plan.get("wallet_delta", {})
	if not bool(_wallet.call("can_apply_delta", wallet_delta)):
		return _failure("wallet_preflight_failed", elapsed_seconds)
	var cultivation_after: Dictionary = plan.get("cultivation", {})
	if not bool(_cultivation_state.call("can_restore_snapshot", cultivation_after)):
		return _failure("invalid_cultivation_plan", elapsed_seconds)

	var character_cultivation_before := int(_character_state.get("cultivation"))
	var wallet_before: Dictionary = _wallet.call("to_dictionary")
	var character_result = _character_progression_service.call(
		"apply_character_growth", _character_state, 0, cultivation_gain
	)
	if not _progression_succeeded(character_result):
		return _failure("character_growth_commit_failed", elapsed_seconds)
	if not bool(_cultivation_state.call("restore_snapshot", cultivation_after)):
		return _rollback_failure(
			"cultivation_commit_failed",
			elapsed_seconds,
			character_cultivation_before,
			cultivation_before,
			wallet_before,
		)
	if not bool(_wallet.call("apply_delta", wallet_delta)):
		return _rollback_failure(
			"wallet_commit_failed",
			elapsed_seconds,
			character_cultivation_before,
			cultivation_before,
			wallet_before,
		)

	_cultivation_remainder = float(plan.get("cultivation_remainder", 0.0))
	var technique_id := String(plan.get("study_technique_id", ""))
	_insight_remainders[technique_id] = float(plan.get("insight_remainder", 0.0))
	var result := _success_result(elapsed_seconds)
	result["changed"] = bool(plan.get("changed", false)) or cultivation_gain > 0
	result["cultivation_gained"] = (
		int(_character_state.get("cultivation")) - character_cultivation_before
	)
	result["insight_generated"] = int(plan.get("insight_gain", 0))
	result["technique_levels_gained"] = int(plan.get("technique_levels_gained", 0))
	result["harvested_materials"] = (
		(plan.get("harvested_materials", {}) as Dictionary).duplicate(true)
	)
	return result


func runtime_remainder_snapshot() -> Dictionary:
	return {
		"cultivation": _cultivation_remainder,
		"insight_by_technique": _insight_remainders.duplicate(true),
	}


func restore_runtime_remainders(snapshot: Dictionary) -> bool:
	var cultivation_value: Variant = snapshot.get("cultivation")
	var insight_value: Variant = snapshot.get("insight_by_technique")
	if (
		(typeof(cultivation_value) != TYPE_INT and typeof(cultivation_value) != TYPE_FLOAT)
		or not is_finite(float(cultivation_value))
		or float(cultivation_value) < 0.0
		or float(cultivation_value) >= 1.0 + FLOOR_EPSILON
		or typeof(insight_value) != TYPE_DICTIONARY
	):
		return false
	var restored_insight: Dictionary = {}
	for technique_id_value in insight_value as Dictionary:
		var remainder_value: Variant = (insight_value as Dictionary)[technique_id_value]
		if (
			typeof(technique_id_value) != TYPE_STRING
			or (typeof(remainder_value) != TYPE_INT and typeof(remainder_value) != TYPE_FLOAT)
			or not is_finite(float(remainder_value))
			or float(remainder_value) < 0.0
			or float(remainder_value) >= 1.0 + FLOOR_EPSILON
		):
			return false
		restored_insight[String(technique_id_value)] = float(remainder_value)
	_cultivation_remainder = float(cultivation_value)
	_insight_remainders = restored_insight
	return true


func _build_plan(cultivation: Dictionary, elapsed_seconds: float) -> Dictionary:
	var cultivation_rate := float(_rules.call("cultivation_per_minute", cultivation))
	var insight_rate := float(_rules.call("insight_per_minute", cultivation))
	if (
		not is_finite(cultivation_rate)
		or cultivation_rate < 0.0
		or not is_finite(insight_rate)
		or insight_rate < 0.0
	):
		return {"success": false, "error": "invalid_cultivation_rate"}
	var cultivation_total := _cultivation_remainder + (
		elapsed_seconds * cultivation_rate / 60.0
	)
	if not is_finite(cultivation_total) or cultivation_total > float(MAX_INTEGER):
		return {"success": false, "error": "cultivation_overflow"}
	var cultivation_gain := floori(cultivation_total + FLOOR_EPSILON)
	var next_cultivation_remainder := maxf(
		0.0, cultivation_total - float(cultivation_gain)
	)

	var technique_id := String(cultivation.get("selected_study_technique_id", ""))
	var insight_total := float(_insight_remainders.get(technique_id, 0.0)) + (
		elapsed_seconds * insight_rate / 60.0
	)
	if not is_finite(insight_total) or insight_total > float(MAX_INTEGER):
		return {"success": false, "error": "insight_overflow"}
	var insight_gain := floori(insight_total + FLOOR_EPSILON)
	var next_insight_remainder := maxf(0.0, insight_total - float(insight_gain))
	var next := cultivation.duplicate(true)
	var techniques: Dictionary = (next["techniques"] as Dictionary).duplicate(true)
	var technique_value: Variant = techniques.get(technique_id)
	if typeof(technique_value) != TYPE_DICTIONARY:
		return {"success": false, "error": "invalid_study_technique"}
	var normalized: Dictionary = _rules.call(
		"normalize_technique_growth",
		(technique_value as Dictionary).duplicate(true),
		insight_gain,
		int(_character_state.get("global_layer")),
	)
	if normalized.is_empty():
		return {"success": false, "error": "technique_normalization_failed"}
	techniques[technique_id] = (normalized["state"] as Dictionary).duplicate(true)
	next["techniques"] = techniques

	var garden_plan := _build_garden_plan(next, elapsed_seconds)
	if not bool(garden_plan.get("success", false)):
		return garden_plan
	next["garden_plots"] = (garden_plan["garden_plots"] as Array).duplicate(true)
	return {
		"success": true,
		"error": "",
		"changed": (
			insight_gain > 0
			or bool(garden_plan.get("changed", false))
		),
		"cultivation": next,
		"cultivation_gain": cultivation_gain,
		"cultivation_remainder": next_cultivation_remainder,
		"study_technique_id": technique_id,
		"insight_gain": insight_gain,
		"insight_remainder": next_insight_remainder,
		"technique_levels_gained": int(normalized.get("levels_gained", 0)),
		"wallet_delta": {
			"materials": (garden_plan["harvested_materials"] as Dictionary).duplicate(true)
		},
		"harvested_materials": (
			(garden_plan["harvested_materials"] as Dictionary).duplicate(true)
		),
	}


func _build_garden_plan(cultivation: Dictionary, elapsed_seconds: float) -> Dictionary:
	var plots: Array = (cultivation["garden_plots"] as Array).duplicate(true)
	var harvested: Dictionary = {}
	var changed := false
	for plot_index in range(plots.size()):
		if not _is_plot_unlocked(plot_index):
			continue
		var plot: Dictionary = (plots[plot_index] as Dictionary).duplicate(true)
		var crop_value: Variant = plot.get("crop_id")
		if crop_value == null:
			continue
		var crop_id := String(crop_value)
		var crop: Dictionary = _rules.call("get_crop", crop_id)
		var cycle_seconds := float(crop.get("base_cycle_seconds", 0.0))
		var multiplier := float(
			_rules.call("crop_growth_multiplier", cultivation, crop_id)
		)
		var growth := elapsed_seconds * multiplier
		var total_progress := float(plot.get("progress_seconds", 0.0)) + growth
		if (
			crop.is_empty()
			or cycle_seconds <= 0.0
			or multiplier <= 0.0
			or not is_finite(total_progress)
			or total_progress < 0.0
		):
			return {"success": false, "error": "garden_numeric_overflow"}
		var cycle_value := total_progress / cycle_seconds
		if cycle_value > float(MAX_INTEGER):
			return {"success": false, "error": "garden_cycle_overflow"}
		var completed_cycles := floori(cycle_value + FLOOR_EPSILON)
		var remaining := total_progress - completed_cycles * cycle_seconds
		if remaining < 0.0 and absf(remaining) <= FLOOR_EPSILON:
			remaining = 0.0
		if remaining < 0.0 or remaining >= cycle_seconds + FLOOR_EPSILON:
			return {"success": false, "error": "garden_remainder_invalid"}
		plot["progress_seconds"] = minf(remaining, cycle_seconds - FLOOR_EPSILON)
		plots[plot_index] = plot
		changed = changed or growth > 0.0
		if completed_cycles <= 0:
			continue
		var yield_amount := int(crop.get("yield_amount", 0))
		if yield_amount <= 0 or completed_cycles > MAX_INTEGER / yield_amount:
			return {"success": false, "error": "garden_harvest_overflow"}
		var resource_id := String(crop.get("yield_resource_id", ""))
		var amount := completed_cycles * yield_amount
		var current := int(harvested.get(resource_id, 0))
		if resource_id.is_empty() or amount > MAX_INTEGER - current:
			return {"success": false, "error": "garden_harvest_overflow"}
		harvested[resource_id] = current + amount
	return {
		"success": true,
		"error": "",
		"changed": changed,
		"garden_plots": plots,
		"harvested_materials": harvested,
	}


func _is_plot_unlocked(plot_index: int) -> bool:
	var plot: Dictionary = _rules.call("get_plot", plot_index)
	if plot.is_empty():
		return false
	var feature_value: Variant = plot.get("unlock_feature_id")
	return feature_value == null or bool(
		_feature_unlock_resolver.call(
			"is_unlocked",
			String(feature_value),
			int(_character_state.get("global_layer")),
		)
	)


func _rollback_failure(
	error: String,
	elapsed_seconds: float,
	character_cultivation_before: int,
	cultivation_before: Dictionary,
	wallet_before: Dictionary
) -> Dictionary:
	_character_state.set("cultivation", character_cultivation_before)
	var state_rollback := bool(
		_cultivation_state.call("restore_snapshot", cultivation_before)
	)
	var wallet_rollback := bool(_wallet.call("restore_snapshot", wallet_before))
	return _failure(
		error if state_rollback and wallet_rollback else "rollback_failed",
		elapsed_seconds,
	)


static func _success_result(elapsed_seconds: float) -> Dictionary:
	return {
		"success": true,
		"changed": false,
		"error": "",
		"elapsed_seconds": elapsed_seconds,
		"cultivation_gained": 0,
		"insight_generated": 0,
		"technique_levels_gained": 0,
		"harvested_materials": {},
	}


static func _failure(error: String, elapsed_seconds: float) -> Dictionary:
	var result := _success_result(elapsed_seconds)
	result["success"] = false
	result["error"] = error
	return result


static func _progression_succeeded(result: Variant) -> bool:
	return (
		typeof(result) == TYPE_OBJECT
		and result != null
		and result.has_method("is_success")
		and bool(result.call("is_success"))
	)


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(StringName(method_name)):
			return false
	return true
