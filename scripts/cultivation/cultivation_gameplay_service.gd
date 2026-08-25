class_name CultivationGameplayService
extends RefCounted

const STATUS_ACCEPTED := "accepted"
const STATUS_NO_OP := "no_op"
const STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const STATUS_TECHNICAL_FAILURE := "technical_failure"

var _character_state
var _cultivation_state
var _wallet
var _rules
var _active_battle_query: Callable


func _init(dependencies: Dictionary = {}) -> void:
	_character_state = dependencies.get("character_state")
	_cultivation_state = dependencies.get("cultivation_state")
	_wallet = dependencies.get("wallet")
	_rules = dependencies.get("rules")
	var query_value: Variant = dependencies.get("active_battle_query")
	if typeof(query_value) == TYPE_CALLABLE:
		_active_battle_query = query_value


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
			["get_gold", "can_apply_delta", "apply_delta", "to_dictionary", "restore_snapshot"]
		)
		and _object_has_methods(
			_rules,
			[
				"is_valid",
				"get_path",
				"get_technique",
				"is_technique_qualified",
				"available_root_points",
				"root_ids",
				"array_level_cap",
				"array_upgrade_gold_cost",
				"root_reset_gold_cost",
				"favored_basic_technique_id",
			]
		)
		and bool(_rules.call("is_valid"))
	)


func snapshot() -> Dictionary:
	if not is_valid():
		return {}
	var cultivation: Dictionary = _cultivation_state.call("to_dictionary")
	return {
		"cultivation": cultivation,
		"available_root_points": int(
			_rules.call(
				"available_root_points", cultivation, int(_character_state.get("global_layer"))
			)
		),
		"cultivation_per_minute": float(
			_rules.call("cultivation_per_minute", cultivation)
		),
		"insight_per_minute": float(_rules.call("insight_per_minute", cultivation)),
	}.duplicate(true)


func request_select_path(path_id: String) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	if (_rules.call("get_path", path_id) as Dictionary).is_empty():
		return _reject("unknown_path")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	if String(next.get("selected_path_id", "")) == path_id:
		return _no_op()
	next["selected_path_id"] = path_id
	return _commit_state(next)


func request_select_study_technique(technique_id: String) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	if (_rules.call("get_technique", technique_id) as Dictionary).is_empty():
		return _reject("unknown_technique")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	if not bool(_rules.call("is_technique_qualified", next, technique_id)):
		return _reject("root_requirement_not_met")
	if String(next.get("selected_study_technique_id", "")) == technique_id:
		return _no_op()
	next["selected_study_technique_id"] = technique_id
	return _commit_state(next)


func request_upgrade_array() -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	var current_level := int(next.get("spirit_gathering_array_level", -1))
	var cap := int(
		_rules.call(
			"array_level_cap", String(_character_state.get("major_realm"))
		)
	)
	if current_level < 0 or cap < 0:
		return _technical("invalid_array_state")
	if current_level >= cap:
		return _reject("array_realm_cap_reached")
	var cost := int(_rules.call("array_upgrade_gold_cost", current_level))
	if cost < 0:
		return _technical("invalid_array_cost")
	next["spirit_gathering_array_level"] = current_level + 1
	var result := _commit_wallet_and_state({"gold": -cost}, next)
	result["gold_cost"] = cost
	result["new_level"] = current_level + 1 if bool(result.get("success", false)) else current_level
	return result


func request_allocate_root(root_id: String, points: int = 1) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	if points <= 0 or not root_id in (_rules.call("root_ids") as Array):
		return _reject("invalid_root_allocation")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	var available := int(
		_rules.call(
			"available_root_points", next, int(_character_state.get("global_layer"))
		)
	)
	if available < points:
		return _reject("insufficient_root_points")
	var roots: Dictionary = (next["spiritual_root_allocations"] as Dictionary).duplicate(true)
	var current := int(roots.get(root_id, -1))
	if current < 0 or points > 9223372036854775807 - current:
		return _technical("root_allocation_overflow")
	roots[root_id] = current + points
	next["spiritual_root_allocations"] = roots
	return _commit_state(next)


func request_reset_roots() -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	if _active_battle_query.is_valid() and bool(_active_battle_query.call()):
		return _reject("active_battle")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	var roots: Dictionary = (next["spiritual_root_allocations"] as Dictionary).duplicate(true)
	var has_allocation := false
	for root_id in roots:
		has_allocation = has_allocation or int(roots[root_id]) > 0
		roots[root_id] = 0
	if not has_allocation:
		return _no_op()
	next["spiritual_root_allocations"] = roots
	var equipped: Array = (
		(next["equipped_inheritance_technique_ids"] as Array).duplicate(true)
	)
	for index in range(equipped.size()):
		var technique_value: Variant = equipped[index]
		if technique_value != null and not bool(
			_rules.call("is_technique_qualified", next, String(technique_value))
		):
			equipped[index] = null
	next["equipped_inheritance_technique_ids"] = equipped
	var selected_id := String(next.get("selected_study_technique_id", ""))
	if not bool(_rules.call("is_technique_qualified", next, selected_id)):
		var fallback := String(
			_rules.call(
				"favored_basic_technique_id", String(next.get("selected_path_id", ""))
			)
		)
		if fallback.is_empty():
			return _technical("invalid_study_fallback")
		next["selected_study_technique_id"] = fallback
	var cost := int(
		_rules.call("root_reset_gold_cost", int(_character_state.get("global_layer")))
	)
	if cost < 0:
		return _technical("invalid_root_reset_cost")
	var result := _commit_wallet_and_state({"gold": -cost}, next)
	result["gold_cost"] = cost
	return result


func request_equip_inheritance(slot_index: int, technique_id: String) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	if slot_index < 0 or slot_index >= 2:
		return _reject("invalid_inheritance_slot")
	var technique: Dictionary = _rules.call("get_technique", technique_id)
	if technique.is_empty() or String(technique.get("category", "")) != "inheritance":
		return _reject("invalid_inheritance_technique")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	if not bool(_rules.call("is_technique_qualified", next, technique_id)):
		return _reject("root_requirement_not_met")
	var techniques: Dictionary = next["techniques"]
	if int((techniques[technique_id] as Dictionary).get("level", 0)) <= 0:
		return _reject("technique_not_learned")
	var equipped: Array = (
		(next["equipped_inheritance_technique_ids"] as Array).duplicate(true)
	)
	if equipped[slot_index] == technique_id:
		return _no_op()
	if technique_id in equipped:
		return _reject("duplicate_inheritance_technique")
	equipped[slot_index] = technique_id
	next["equipped_inheritance_technique_ids"] = equipped
	return _commit_state(next)


func request_unequip_inheritance(slot_index: int) -> Dictionary:
	if not is_valid():
		return _technical("invalid_dependencies")
	if slot_index < 0 or slot_index >= 2:
		return _reject("invalid_inheritance_slot")
	var next: Dictionary = _cultivation_state.call("to_dictionary")
	var equipped: Array = (
		(next["equipped_inheritance_technique_ids"] as Array).duplicate(true)
	)
	if equipped[slot_index] == null:
		return _no_op()
	equipped[slot_index] = null
	next["equipped_inheritance_technique_ids"] = equipped
	return _commit_state(next)


func _commit_state(next: Dictionary) -> Dictionary:
	if not bool(_cultivation_state.call("can_restore_snapshot", next)):
		return _technical("invalid_cultivation_plan")
	if not bool(_cultivation_state.call("restore_snapshot", next)):
		return _technical("cultivation_commit_failed")
	return _accepted()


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
	var state_rollback := bool(
		_cultivation_state.call("restore_snapshot", state_before)
	)
	return _technical(
		"cultivation_commit_failed"
		if wallet_rollback and state_rollback
		else "rollback_failed"
	)


static func _accepted() -> Dictionary:
	return {
		"success": true,
		"changed": true,
		"status": STATUS_ACCEPTED,
		"error": "",
	}


static func _no_op() -> Dictionary:
	return {
		"success": true,
		"changed": false,
		"status": STATUS_NO_OP,
		"error": "",
	}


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
