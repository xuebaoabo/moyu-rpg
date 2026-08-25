class_name CombatLogFormatter
extends RefCounted

const UITextCatalogScript = preload("res://scripts/ui/ui_text_catalog.gd")

var _skill_names: Dictionary = {}
var _status_names: Dictionary = {}
var _boss_mechanic_names: Dictionary = {}


func _init(
	skills_config: Dictionary = {}, boss_mechanics_config: Dictionary = {}
) -> void:
	for skill_value in skills_config.get("skills", []):
		if typeof(skill_value) != TYPE_DICTIONARY:
			continue
		var skill: Dictionary = skill_value
		var skill_id := String(skill.get("id", ""))
		if not skill_id.is_empty():
			_skill_names[skill_id] = String(
				skill.get("display_name_zh", skill_id)
			)
	for status_value in skills_config.get("statuses", []):
		if typeof(status_value) != TYPE_DICTIONARY:
			continue
		var status: Dictionary = status_value
		var status_id := String(status.get("id", ""))
		if not status_id.is_empty():
			_status_names[status_id] = String(
				status.get("display_name_zh", status_id)
			)
	for mechanic_value in boss_mechanics_config.get("mechanics", []):
		if typeof(mechanic_value) != TYPE_DICTIONARY:
			continue
		var mechanic: Dictionary = mechanic_value
		var mechanic_id := String(mechanic.get("id", ""))
		if not mechanic_id.is_empty():
			_boss_mechanic_names[mechanic_id] = String(
				mechanic.get("display_name_zh", mechanic_id)
			)


func format_envelope(envelope: Dictionary) -> String:
	var event := _dictionary_copy(envelope.get("event"))
	var formatted_event := format_event(event)
	var battle_serial := int(envelope.get("battle_serial", 0))
	if battle_serial <= 0:
		return formatted_event
	return "第 %d 场 %s" % [battle_serial, formatted_event]


func format_event(event: Dictionary) -> String:
	var event_type := String(event.get("type", "unknown"))
	if event_type.is_empty():
		event_type = "unknown"
	var simulation_time := maxf(0.0, float(event.get("sim_time", 0.0)))
	var source_id := String(event.get("source_id", ""))
	var target_id := String(event.get("target_id", ""))
	var payload := _dictionary_copy(event.get("payload"))
	var message := _format_message(
		event_type, source_id, target_id, payload
	)
	return "[%.2f秒] %s" % [simulation_time, message]


func _format_message(
	event_type: String,
	source_id: String,
	target_id: String,
	payload: Dictionary
) -> String:
	match event_type:
		"battle_started":
			return "战斗开始（第 %d 关）" % int(payload.get("stage_number", 0))
		"skill_cast":
			return "%s施放%s" % [
				_unit_name(source_id),
				_skill_name(String(payload.get("skill_id", ""))),
			]
		"attack":
			return _format_attack(source_id, payload)
		"damage_dealt":
			return "%s对%s造成 %.1f 点伤害（剩余 %.1f）" % [
				_unit_name(source_id),
				_unit_name(target_id),
				float(payload.get("effective_damage", 0.0)),
				float(payload.get("target_hp_after", 0.0)),
			]
		"critical_hit":
			return "%s触发暴击" % _unit_name(source_id)
		"status_applied":
			var refresh_suffix := "（刷新）" if bool(payload.get("refreshed", false)) else ""
			return "%s对%s施加%s%s" % [
				_unit_name(source_id),
				_unit_name(target_id),
				_status_name(String(payload.get("status_id", ""))),
				refresh_suffix,
			]
		"status_tick":
			return "%s第 %d 次结算" % [
				_status_name(String(payload.get("status_id", ""))),
				int(payload.get("tick_number", 0)),
			]
		"boss_mechanic":
			return _format_boss_mechanic(payload)
		"unit_died":
			return "%s倒下" % _unit_name(target_id)
		"battle_ended":
			return "战斗结束：%s（%.2f 秒）" % [
				UITextCatalogScript.outcome_name(
					String(payload.get("outcome", ""))
				),
				float(payload.get("duration_seconds", 0.0)),
			]
		_:
			return "未识别事件（%s）" % event_type


func _format_boss_mechanic(payload: Dictionary) -> String:
	var mechanic_name := _boss_mechanic_name(
		String(payload.get("boss_mechanic_id", ""))
	)
	var mechanic_type := String(payload.get("mechanic_type", ""))
	var action := String(payload.get("action", ""))
	match action:
		"stack_added":
			var stat_name := (
				"ATK" if mechanic_type == "periodic_atk_stack" else "DEF"
			)
			return "%s：%d层 / %s %s" % [
				mechanic_name,
				maxi(0, int(payload.get("stacks", 0))),
				stat_name,
				_format_multiplier_bonus(
					float(
						payload.get(
							"effective_atk_multiplier",
							payload.get(
								"effective_def_multiplier",
								payload.get("effective_modifier", 1.0),
							),
						)
					)
				),
			]
		"heal_tick":
			return "%s：恢复 %.1f 生命（实际 %.1f）" % [
				mechanic_name,
				float(payload.get("requested_healing", 0.0)),
				float(payload.get("effective_healing", 0.0)),
			]
		"phase_changed":
			if String(payload.get("phase", "")) == "overload":
				return "%s：进入过载 / 受到伤害 %s" % [
					mechanic_name,
					_format_multiplier_bonus(
						float(
							payload.get(
								"incoming_damage_multiplier",
								payload.get("effective_modifier", 1.0),
							)
						)
					),
				]
		"stacks_refreshed":
			return "%s：%d层持续时间已刷新" % [
				mechanic_name,
				maxi(0, int(payload.get("stacks", 0))),
			]
		"stacks_cleared":
			return "%s结束：DEF 恢复正常" % mechanic_name
		"shield_activated":
			return "%s开启：受到伤害 %s" % [
				mechanic_name,
				_format_multiplier_bonus(
					float(
						payload.get(
							"incoming_damage_multiplier",
							payload.get("effective_modifier", 1.0),
						)
					)
				),
			]
		"shield_expired":
			return "%s结束" % mechanic_name
	return "%s：状态更新" % mechanic_name


func _format_multiplier_bonus(multiplier: float) -> String:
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


func _format_attack(source_id: String, payload: Dictionary) -> String:
	var source_name := _unit_name(source_id)
	match String(payload.get("attack_kind", "")):
		"basic_attack":
			return "%s发动普通攻击" % source_name
		"skill":
			var hit_number := int(payload.get("hit_number", 0))
			var hit_count := int(payload.get("hit_count", 0))
			if hit_number > 0 and hit_count > 1:
				return "%s的%s命中（%d/%d）" % [
					source_name,
					_skill_name(String(payload.get("skill_id", ""))),
					hit_number,
					hit_count,
				]
			return "%s的%s命中" % [
				source_name,
				_skill_name(String(payload.get("skill_id", ""))),
			]
		"status_tick":
			return "%s持续伤害生效" % _status_name(
				String(payload.get("status_id", ""))
			)
		_:
			return "%s发动攻击" % source_name


func _skill_name(skill_id: String) -> String:
	if _skill_names.has(skill_id):
		return String(_skill_names[skill_id])
	return skill_id if not skill_id.is_empty() else "未知技能"


func _status_name(status_id: String) -> String:
	if _status_names.has(status_id):
		return String(_status_names[status_id])
	return status_id if not status_id.is_empty() else "未知状态"


func _boss_mechanic_name(mechanic_id: String) -> String:
	if _boss_mechanic_names.has(mechanic_id):
		return String(_boss_mechanic_names[mechanic_id])
	return "首领机制"


func _unit_name(unit_id: String) -> String:
	return UITextCatalogScript.unit_name(unit_id)


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)
