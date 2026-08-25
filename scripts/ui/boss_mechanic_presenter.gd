class_name BossMechanicPresenter
extends RefCounted


static func create_projection(
	stage: Dictionary,
	enemy_snapshot: Dictionary,
	runtime_snapshot: Dictionary
) -> Dictionary:
	var hidden := _hidden_projection()
	if String(enemy_snapshot.get("enemy_type_id", "")) != "boss":
		return hidden

	var mechanic_config := _dictionary_copy(enemy_snapshot.get("boss_mechanic"))
	if mechanic_config.is_empty() or runtime_snapshot.is_empty():
		return hidden
	var mechanic_id := String(mechanic_config.get("id", ""))
	var mechanic_type := String(mechanic_config.get("type", ""))
	if (
		mechanic_id.is_empty()
		or mechanic_type.is_empty()
		or String(enemy_snapshot.get("boss_mechanic_id", "")) != mechanic_id
		or String(runtime_snapshot.get("boss_mechanic_id", "")) != mechanic_id
		or String(runtime_snapshot.get("mechanic_type", "")) != mechanic_type
		or not bool(runtime_snapshot.get("active", false))
	):
		return hidden

	var enemy_name := String(enemy_snapshot.get("enemy_display_name_zh", ""))
	if enemy_name.is_empty():
		enemy_name = String(stage.get("enemy_display_name_zh", ""))
	var description := String(mechanic_config.get("description_zh", ""))
	if enemy_name.is_empty() or description.is_empty():
		return hidden

	return {
		"visible": true,
		"header": "Boss · %s" % enemy_name,
		"description": "机制：%s" % description,
		"state": _format_current_state(mechanic_type, runtime_snapshot),
	}


static func _format_current_state(
	mechanic_type: String, runtime_snapshot: Dictionary
) -> String:
	match mechanic_type:
		"periodic_atk_stack":
			return "当前：%d层 / ATK %s" % [
				maxi(0, int(runtime_snapshot.get("stacks", 0))),
				_format_multiplier_bonus(
					float(runtime_snapshot.get("effective_atk_multiplier", 1.0))
				),
			]
		"periodic_max_hp_regeneration":
			return "当前：持续再生"
		"timed_defense_overload":
			if String(runtime_snapshot.get("phase", "")) == "fortified":
				return "当前：坚甲 / DEF %s" % _format_multiplier_bonus(
					float(runtime_snapshot.get("effective_def_multiplier", 1.0))
				)
			if String(runtime_snapshot.get("phase", "")) == "overload":
				return "当前：过载 / 受到伤害 %s" % _format_multiplier_bonus(
					float(runtime_snapshot.get("incoming_damage_multiplier", 1.0))
				)
		"post_critical_defense_stack":
			return "当前：%d层 / DEF %s" % [
				maxi(0, int(runtime_snapshot.get("stacks", 0))),
				_format_multiplier_bonus(
					float(runtime_snapshot.get("effective_def_multiplier", 1.0))
				),
			]
		"periodic_damage_reduction_window":
			if bool(runtime_snapshot.get("shield_active", false)):
				return "当前：护盾开启 / 受到伤害 %s" % _format_multiplier_bonus(
					float(runtime_snapshot.get("incoming_damage_multiplier", 1.0))
				)
			return "当前：护盾关闭"
	return "当前：机制运行中"


static func _format_multiplier_bonus(multiplier: float) -> String:
	if not is_finite(multiplier):
		multiplier = 1.0
	var percentage := (multiplier - 1.0) * 100.0
	var magnitude := absf(percentage)
	var formatted := (
		str(roundi(magnitude))
		if is_equal_approx(magnitude, float(roundi(magnitude)))
		else "%.1f" % magnitude
	)
	return "%s%s%%" % ["+" if percentage >= 0.0 else "-", formatted]


static func _hidden_projection() -> Dictionary:
	return {
		"visible": false,
		"header": "",
		"description": "",
		"state": "",
	}


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)
