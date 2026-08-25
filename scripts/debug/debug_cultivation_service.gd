class_name DebugCultivationService
extends RefCounted

var _character_state
var _cultivation_state
var _wallet
var _rules
var _gameplay_service
var _alchemy_service
var _time_settlement_service
var _contribution_calculator
var _final_stats_provider: Callable


func _init(dependencies: Dictionary = {}) -> void:
	_character_state = dependencies.get("character_state")
	_cultivation_state = dependencies.get("cultivation_state")
	_wallet = dependencies.get("wallet")
	_rules = dependencies.get("rules")
	_gameplay_service = dependencies.get("gameplay_service")
	_alchemy_service = dependencies.get("alchemy_service")
	_time_settlement_service = dependencies.get("time_settlement_service")
	_contribution_calculator = dependencies.get("contribution_calculator")
	var provider_value: Variant = dependencies.get("final_stats_provider")
	if typeof(provider_value) == TYPE_CALLABLE:
		_final_stats_provider = provider_value


func is_valid() -> bool:
	return (
		_object_has_methods(_character_state, ["to_dictionary"])
		and _object_has_methods(_cultivation_state, ["to_dictionary"])
		and _object_has_methods(_wallet, ["to_dictionary"])
		and _object_has_methods(
			_rules,
			[
				"inheritance_technique_ids",
				"root_ids",
				"recipe_ids",
				"pill_ids",
				"effective_root_level",
				"is_technique_qualified",
			]
		)
		and _object_has_methods(
			_gameplay_service,
			[
				"snapshot",
				"request_select_path",
				"request_select_study_technique",
				"request_upgrade_array",
				"request_allocate_root",
				"request_reset_roots",
				"request_equip_inheritance",
				"request_unequip_inheritance",
			]
		)
		and _object_has_methods(
			_alchemy_service,
			[
				"is_plot_unlocked",
				"request_select_crop",
				"request_craft",
				"request_consume_pill",
			]
		)
		and _object_has_methods(_time_settlement_service, ["settle_elapsed"])
		and _object_has_methods(_contribution_calculator, ["calculate"])
		and _final_stats_provider.is_valid()
	)


func snapshot() -> Dictionary:
	if not is_valid():
		return {}
	var cultivation: Dictionary = _cultivation_state.call("to_dictionary")
	var technique_qualification: Dictionary = {}
	for technique_id in _rules.call("inheritance_technique_ids") as Array:
		technique_qualification[String(technique_id)] = bool(
			_rules.call("is_technique_qualified", cultivation, String(technique_id))
		)
	var effective_roots: Dictionary = {}
	for root_id in _rules.call("root_ids") as Array:
		effective_roots[String(root_id)] = int(
			_rules.call("effective_root_level", cultivation, String(root_id))
		)
	var plot_unlocks: Array[bool] = []
	for plot_index in range(3):
		plot_unlocks.append(bool(_alchemy_service.call("is_plot_unlocked", plot_index)))
	return {
		"character": _character_state.call("to_dictionary"),
		"cultivation": cultivation,
		"gameplay": _gameplay_service.call("snapshot"),
		"wallet": _wallet.call("to_dictionary"),
		"effective_roots": effective_roots,
		"inheritance_qualification": technique_qualification,
		"plot_unlocks": plot_unlocks,
		"recipe_ids": _rules.call("recipe_ids"),
		"pill_ids": _rules.call("pill_ids"),
		"contribution": _contribution_calculator.call("calculate", cultivation),
		"final_stats": _final_stats_provider.call(),
	}.duplicate(true)


func execute(command_text: String) -> Dictionary:
	if not is_valid():
		return _failure("invalid_dependencies")
	var tokens := command_text.strip_edges().split(" ", false)
	if tokens.is_empty():
		return _failure("empty_command")
	match String(tokens[0]):
		"path":
			return _call_with_id(_gameplay_service, "request_select_path", tokens)
		"study":
			return _call_with_id(
				_gameplay_service, "request_select_study_technique", tokens
			)
		"array":
			return _dictionary_result(
				_gameplay_service.call("request_upgrade_array")
			)
		"root":
			if tokens.size() < 2:
				return _failure("missing_root_id")
			if tokens.size() >= 3 and not String(tokens[2]).is_valid_int():
				return _failure("invalid_root_points")
			var points := int(tokens[2]) if tokens.size() >= 3 else 1
			return _dictionary_result(
				_gameplay_service.call(
					"request_allocate_root", String(tokens[1]), points
				)
			)
		"reset_roots":
			return _dictionary_result(
				_gameplay_service.call("request_reset_roots")
			)
		"equip":
			if tokens.size() < 3 or not String(tokens[1]).is_valid_int():
				return _failure("usage_equip_slot_id")
			return _dictionary_result(
				_gameplay_service.call(
					"request_equip_inheritance",
					int(tokens[1]),
					String(tokens[2]),
				)
			)
		"unequip":
			if tokens.size() < 2 or not String(tokens[1]).is_valid_int():
				return _failure("usage_unequip_slot")
			return _dictionary_result(
				_gameplay_service.call(
					"request_unequip_inheritance", int(tokens[1])
				)
			)
		"crop":
			if tokens.size() < 3 or not String(tokens[1]).is_valid_int():
				return _failure("usage_crop_plot_id")
			return _dictionary_result(
				_alchemy_service.call(
					"request_select_crop",
					int(tokens[1]),
					String(tokens[2]),
					tokens.size() >= 4 and String(tokens[3]) == "confirm",
				)
			)
		"craft":
			return _call_with_id(_alchemy_service, "request_craft", tokens)
		"pill":
			return _call_with_id(
				_alchemy_service, "request_consume_pill", tokens
			)
		"advance":
			if tokens.size() < 2 or not String(tokens[1]).is_valid_float():
				return _failure("usage_advance_seconds")
			return _dictionary_result(
				_time_settlement_service.call(
					"settle_elapsed", float(tokens[1])
				)
			)
		_:
			return _failure("unknown_command")


static func _call_with_id(target, method_name: String, tokens: PackedStringArray) -> Dictionary:
	if tokens.size() < 2:
		return _failure("missing_id")
	return _dictionary_result(target.call(method_name, String(tokens[1])))


static func _dictionary_result(value: Variant) -> Dictionary:
	return (
		(value as Dictionary).duplicate(true)
		if typeof(value) == TYPE_DICTIONARY
		else _failure("invalid_service_result")
	)


static func _failure(error: String) -> Dictionary:
	return {"success": false, "changed": false, "error": error}


static func _object_has_methods(value: Variant, methods: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in methods:
		if not value.has_method(StringName(method_name)):
			return false
	return true
