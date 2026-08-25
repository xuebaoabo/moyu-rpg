class_name AlchemyService
extends RefCounted

const STATUS_ACCEPTED := "accepted"
const STATUS_NO_OP := "no_op"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"
const MAX_INTEGER := 9223372036854775807

var _character_state
var _cultivation_state
var _wallet
var _rules
var _feature_unlock_resolver
var _character_progression_service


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
			[
				"get_material",
				"can_apply_delta",
				"apply_delta",
				"to_dictionary",
				"restore_snapshot",
			]
		)
		and _object_has_methods(
			_rules,
			[
				"is_valid",
				"get_crop",
				"get_plot",
				"get_recipe",
				"get_pill",
				"effective_root_level",
				"is_technique_qualified",
				"normalize_technique_growth",
				"permanent_pill_cap",
			]
		)
		and bool(_rules.call("is_valid"))
		and _object_has_methods(_feature_unlock_resolver, ["is_unlocked"])
		and _object_has_methods(
			_character_progression_service,
			["preview_character_growth", "apply_character_growth"]
		)
	)


func is_plot_unlocked(plot_index: int) -> bool:
	if not is_valid():
		return false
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


func request_select_crop(
	plot_index: int, crop_id: String, confirm_discard_progress: bool = false
) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	if not is_plot_unlocked(plot_index):
		return _reject("garden_plot_locked")
	if (_rules.call("get_crop", crop_id) as Dictionary).is_empty():
		return _reject("unknown_crop")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	var plots: Array = (next["garden_plots"] as Array).duplicate(true)
	var plot: Dictionary = (plots[plot_index] as Dictionary).duplicate(true)
	if plot.get("crop_id") == crop_id:
		return _no_op()
	var progress := float(plot.get("progress_seconds", 0.0))
	if progress > 0.0 and not confirm_discard_progress:
		return _reject("crop_progress_discard_confirmation_required")
	plot["crop_id"] = crop_id
	plot["progress_seconds"] = 0.0
	plots[plot_index] = plot
	next["garden_plots"] = plots
	return _commit_state(next)


func request_craft(recipe_id: String) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	var recipe: Dictionary = _rules.call("get_recipe", recipe_id)
	if recipe.is_empty():
		return _reject("unknown_recipe")
	var cultivation: Dictionary = _cultivation_state.call("to_dictionary")
	var required_root_value: Variant = recipe.get("required_root_id")
	if required_root_value != null and int(
		_rules.call(
			"effective_root_level", cultivation, String(required_root_value)
		)
	) < int(recipe.get("required_effective_root_level", 0)):
		return _reject("root_requirement_not_met")
	var materials: Dictionary = {}
	for ingredient_value in recipe.get("ingredients", []) as Array:
		if typeof(ingredient_value) != TYPE_DICTIONARY:
			return _technical("invalid_recipe")
		var ingredient: Dictionary = ingredient_value
		var resource_id := String(ingredient.get("resource_id", ""))
		var amount := int(ingredient.get("amount", 0))
		if resource_id.is_empty() or amount <= 0:
			return _technical("invalid_recipe")
		materials[resource_id] = int(materials.get(resource_id, 0)) - amount
	var output_id := String(recipe.get("output_resource_id", ""))
	var output_amount := int(recipe.get("output_amount", 0))
	if output_id.is_empty() or output_amount <= 0:
		return _technical("invalid_recipe")
	if output_amount > MAX_INTEGER - int(materials.get(output_id, 0)):
		return _technical("recipe_delta_overflow")
	materials[output_id] = int(materials.get(output_id, 0)) + output_amount
	var delta := {"materials": materials}
	if not bool(_wallet.call("can_apply_delta", delta)):
		return _reject("wallet_preflight_failed")
	if not bool(_wallet.call("apply_delta", delta)):
		return _technical("wallet_commit_failed")
	var result := _accepted()
	result["recipe_id"] = recipe_id
	result["output_resource_id"] = output_id
	result["output_amount"] = output_amount
	return result


func request_consume_pill(pill_id: String) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	var pill: Dictionary = _rules.call("get_pill", pill_id)
	if pill.is_empty():
		return _reject("unknown_pill")
	if int(_wallet.call("get_material", pill_id)) <= 0:
		return _reject("insufficient_pill")
	match String(pill.get("effect_type", "")):
		"cultivation_instant":
			return _consume_cultivation_pill(pill_id, pill)
		"insight_instant":
			return _consume_insight_pill(pill_id, pill)
		"hp_percent_per_consumption", "defense_percent_per_consumption":
			return _consume_permanent_pill(pill_id)
		_:
			return _technical("unsupported_pill_effect")


func _consume_cultivation_pill(pill_id: String, pill: Dictionary) -> Dictionary:
	var global_layer := int(_character_state.get("global_layer"))
	var amount := int(pill.get("base_amount", -1))
	var per_layer := int(pill.get("amount_per_global_layer_after_first", -1))
	if global_layer <= 0 or amount < 0 or per_layer < 0:
		return _technical("invalid_cultivation_pill")
	var extra_layers := global_layer - 1
	if extra_layers > 0 and per_layer > (MAX_INTEGER - amount) / extra_layers:
		return _reject("numeric_overflow")
	amount += per_layer * extra_layers
	var preview = _character_progression_service.call(
		"preview_character_growth", _character_state, 0, amount
	)
	if not _progression_succeeded(preview):
		return _reject("character_growth_rejected")
	var wallet_before: Dictionary = _wallet.call("to_dictionary")
	var cultivation_before := int(_character_state.get("cultivation"))
	var delta := {"materials": {pill_id: -1}}
	if not bool(_wallet.call("can_apply_delta", delta)):
		return _reject("wallet_preflight_failed")
	if not bool(_wallet.call("apply_delta", delta)):
		return _technical("wallet_commit_failed")
	var result = _character_progression_service.call(
		"apply_character_growth", _character_state, 0, amount
	)
	if _progression_succeeded(result):
		var accepted := _accepted()
		accepted["cultivation_gained"] = (
			int(_character_state.get("cultivation")) - cultivation_before
		)
		return accepted
	_character_state.set("cultivation", cultivation_before)
	var rolled_back := bool(_wallet.call("restore_snapshot", wallet_before))
	return _technical("character_growth_commit_failed" if rolled_back else "rollback_failed")


func _consume_insight_pill(pill_id: String, pill: Dictionary) -> Dictionary:
	var amount := int(pill.get("amount", -1))
	if amount < 0:
		return _technical("invalid_insight_pill")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	var technique_id := String(next.get("selected_study_technique_id", ""))
	if not bool(_rules.call("is_technique_qualified", next, technique_id)):
		return _reject("selected_study_not_qualified")
	var techniques: Dictionary = next["techniques"].duplicate(true)
	var normalization: Dictionary = _rules.call(
		"normalize_technique_growth",
		(techniques[technique_id] as Dictionary).duplicate(true),
		amount,
		int(_character_state.get("global_layer")),
	)
	if normalization.is_empty():
		return _technical("technique_normalization_failed")
	if not bool(normalization.get("full_amount_accepted", false)):
		return _reject("insight_bank_capacity_exceeded")
	techniques[technique_id] = (
		(normalization["state"] as Dictionary).duplicate(true)
	)
	next["techniques"] = techniques
	var result := _commit_wallet_and_state(
		{"materials": {pill_id: -1}}, next
	)
	result["insight_granted"] = amount if bool(result.get("success", false)) else 0
	return result


func _consume_permanent_pill(pill_id: String) -> Dictionary:
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	var counts: Dictionary = next["pill_consumed_counts"].duplicate(true)
	var current := int(counts.get(pill_id, -1))
	var cap := int(
		_rules.call(
			"permanent_pill_cap",
			pill_id,
			String(_character_state.get("major_realm")),
		)
	)
	if current < 0 or cap < 0:
		return _technical("invalid_permanent_pill_state")
	if current >= cap:
		return _reject("permanent_pill_cap_reached")
	counts[pill_id] = current + 1
	next["pill_consumed_counts"] = counts
	var result := _commit_wallet_and_state(
		{"materials": {pill_id: -1}}, next
	)
	result["consumed_count"] = current + 1 if bool(result.get("success", false)) else current
	result["cap"] = cap
	return result


func _commit_state(next: Dictionary) -> Dictionary:
	if not bool(_cultivation_state.call("can_restore_snapshot", next)):
		return _technical("invalid_cultivation_plan")
	return (
		_accepted()
		if bool(_cultivation_state.call("restore_snapshot", next))
		else _technical("cultivation_commit_failed")
	)


func _commit_wallet_and_state(delta: Dictionary, next: Dictionary) -> Dictionary:
	if not bool(_cultivation_state.call("can_restore_snapshot", next)):
		return _technical("invalid_cultivation_plan")
	if not bool(_wallet.call("can_apply_delta", delta)):
		return _reject("wallet_preflight_failed")
	var wallet_before: Dictionary = _wallet.call("to_dictionary")
	var state_before: Dictionary = _cultivation_state.call("to_dictionary")
	if not bool(_wallet.call("apply_delta", delta)):
		return _technical("wallet_commit_failed")
	if bool(_cultivation_state.call("restore_snapshot", next)):
		return _accepted()
	var wallet_rollback := bool(_wallet.call("restore_snapshot", wallet_before))
	var state_rollback := bool(_cultivation_state.call("restore_snapshot", state_before))
	return _technical(
		"cultivation_commit_failed"
		if wallet_rollback and state_rollback
		else "rollback_failed"
	)


static func _progression_succeeded(result: Variant) -> bool:
	return (
		typeof(result) == TYPE_OBJECT
		and result != null
		and result.has_method("is_success")
		and bool(result.call("is_success"))
	)


static func _accepted() -> Dictionary:
	return {"success": true, "changed": true, "status": STATUS_ACCEPTED, "error": ""}


static func _no_op() -> Dictionary:
	return {"success": true, "changed": false, "status": STATUS_NO_OP, "error": ""}


static func _reject(error: String) -> Dictionary:
	return {
		"success": false,
		"changed": false,
		"status": STATUS_GAMEPLAY_REJECTION,
		"error": error,
	}


static func _technical(error: String) -> Dictionary:
	return {
		"success": false,
		"changed": false,
		"status": STATUS_TECHNICAL_FAILURE,
		"error": error,
	}


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(StringName(method_name)):
			return false
	return true
