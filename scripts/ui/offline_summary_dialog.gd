class_name OfflineSummaryDialog
extends PanelContainer

signal dismissed

@onready var _summary_text: Label = %OfflineSummaryText
@onready var _cap_notice: Label = %OfflineCapNotice
@onready var _no_farming_notice: Label = %OfflineNoFarmingNotice
@onready var _continue_button: Button = %OfflineContinueButton

var _presented: bool = false
var _displayed_result: Dictionary = {}


func _ready() -> void:
	_continue_button.pressed.connect(dismiss)


func present(result: Dictionary) -> bool:
	if _presented:
		return false
	if not bool(result.get("success", false)):
		return false
	var settled_seconds := int(result.get("settled_offline_seconds", 0))
	if settled_seconds <= 0:
		return false
	_presented = true
	_displayed_result = result.duplicate(true)
	_summary_text.text = _format_summary(_displayed_result)
	_cap_notice.visible = bool(
		_displayed_result.get("capped_to_7_days", false)
	)
	_no_farming_notice.visible = int(
		_displayed_result.get("farming_stage", 0)
	) == 0
	visible = true
	return true


func dismiss() -> void:
	if not visible:
		return
	visible = false
	dismissed.emit()


func has_been_presented() -> bool:
	return _presented


func get_displayed_result() -> Dictionary:
	return _displayed_result.duplicate(true)


static func format_duration(total_seconds: int) -> String:
	var remaining := maxi(0, total_seconds)
	var days := remaining / 86400
	remaining %= 86400
	var hours := remaining / 3600
	remaining %= 3600
	var minutes := remaining / 60
	var parts: Array[String] = []
	if days > 0:
		parts.append("%d 天" % days)
	if hours > 0:
		parts.append("%d 小时" % hours)
	if minutes > 0:
		parts.append("%d 分钟" % minutes)
	if parts.is_empty():
		parts.append("不足 1 分钟")
	return " ".join(parts)


static func _format_summary(result: Dictionary) -> String:
	var farming_stage := int(result.get("farming_stage", 0))
	var farming_stage_text := (
		"第 %d 关" % farming_stage if farming_stage > 0 else "无"
	)
	return "\n".join(
		[
			"离线时长：%s" % format_duration(
				int(result.get("settled_offline_seconds", 0))
			),
			"挂机关卡：%s" % farming_stage_text,
			"角色经验：+%d" % int(result.get("character_exp_gained", 0)),
			"修为：+%d" % int(result.get("cultivation_gained", 0)),
			"Gold：+%d" % int(result.get("gold_gained", 0)),
			"职业经验：+%d" % int(result.get("profession_exp_gained", 0)),
			"洞府修为：+%d" % int(result.get("cave_cultivation_gained", 0)),
			"功法参悟：+%d" % int(result.get("insight_generated", 0)),
			"功法升级：+%d" % int(result.get("technique_levels_gained", 0)),
			"药园收获：%s" % _format_harvested_materials(
				result.get("harvested_materials", {})
			),
			"获得装备数量：%d" % int(result.get("equipment_generated", 0)),
			"保留装备数量：%d" % int(result.get("equipment_retained", 0)),
			"自动分解装备数量：%d" % int(
				result.get("equipment_auto_salvaged", 0)
			),
			"装备精华：+%d" % int(
				result.get("equipment_essence_gained", 0)
			),
		]
	)


static func _format_harvested_materials(value: Variant) -> String:
	if typeof(value) != TYPE_DICTIONARY or (value as Dictionary).is_empty():
		return "无"
	var resource_ids: Array[String] = []
	for resource_id_value in value as Dictionary:
		resource_ids.append(String(resource_id_value))
	resource_ids.sort()
	var parts: Array[String] = []
	for resource_id in resource_ids:
		parts.append("%s +%d" % [resource_id, int((value as Dictionary)[resource_id])])
	return "，".join(parts)
