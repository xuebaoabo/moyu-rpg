class_name EquipmentPanel
extends PanelContainer

signal close_requested
signal equipment_changed
signal operation_failed(message: String)

const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

const NO_PENDING_BATTLE_SERIAL := -1

const CORE_STAT_DISPLAY := {
	"hp": "生命",
	"atk": "攻击",
	"def": "防御",
	"aps": "攻速",
	"crit_rate": "暴击率",
	"crit_damage_multiplier": "暴击伤害",
	"penetration": "穿透",
	"haste": "技能急速",
}
const BUILD_DISPLAY := {
	"basic_attack_damage_multiplier": "普攻伤害",
	"skill_damage_multiplier": "技能伤害",
	"burn_damage_multiplier": "灼烧伤害",
	"boss_damage_multiplier": "Boss 伤害",
	"full_hp_damage_multiplier": "满生命伤害",
	"low_hp_damage_multiplier": "低生命伤害",
	"crit_heal_max_hp_ratio": "暴击回血",
}
const MAIN_STAT_DISPLAY := {
	"hp": "生命",
	"atk": "攻击",
	"def": "防御",
}

@onready var _inventory_list: ItemList = %InventoryList
@onready var _inventory_empty_label: Label = %InventoryEmptyLabel
@onready var _loadout_list: ItemList = %LoadoutList
@onready var _detail_text: RichTextLabel = %EquipmentDetailText
@onready var _comparison_text: RichTextLabel = %EquipmentComparisonText
@onready var _equip_button: Button = %EquipButton
@onready var _unequip_button: Button = %UnequipButton
@onready var _close_button: Button = %CloseButton
@onready var _operation_hint: Label = %EquipmentOperationHint
@onready var _active_battle_hint: Label = %ActiveBattleHint
@onready var _error_label: Label = %EquipmentErrorLabel

var _inventory
var _loadout
var _manager
var _equipment_repository
var _affix_repository
var _comparison_service
var _session_controller

var _configured: bool = false
var _selected_kind: String = ""
var _selected_instance_id: String = ""
var _selected_slot: int = EquipmentSlotScript.INVALID
var _inventory_view_instance_ids: Array[String] = []
var _inventory_render_index_by_id: Dictionary = {}
var _loadout_render_index_by_slot: Dictionary = {}
var _inventory_render_signature: Array[String] = []
var _loadout_render_signature: Array[String] = []
var _inventory_render_initialized: bool = false
var _loadout_render_initialized: bool = false
var _inventory_render_revision: int = 0
var _loadout_render_revision: int = 0
var _last_error: String = ""
var _pending_next_encounter_battle_serial: int = NO_PENDING_BATTLE_SERIAL


func configure(dependencies: Dictionary) -> bool:
	_inventory = dependencies.get("inventory")
	_loadout = dependencies.get("loadout")
	_manager = dependencies.get("equipment_manager")
	_equipment_repository = dependencies.get("equipment_repository")
	_affix_repository = dependencies.get("affix_repository")
	_comparison_service = dependencies.get("comparison_service")
	_session_controller = dependencies.get("session_controller")
	_invalidate_render_cache()
	_configured = _validate_dependencies()
	if not _configured:
		_last_error = "装备面板依赖不完整"
	if is_node_ready():
		refresh_view()
	return _configured


func _ready() -> void:
	_inventory_list.item_selected.connect(_on_inventory_item_selected)
	_loadout_list.item_selected.connect(_on_loadout_item_selected)
	_equip_button.pressed.connect(_on_equip_pressed)
	_unequip_button.pressed.connect(_on_unequip_pressed)
	_close_button.pressed.connect(close_panel)
	refresh_view()


func is_configured() -> bool:
	return _configured


func open_panel() -> bool:
	if not _configured:
		_set_error("装备面板尚未完成初始化")
		return false
	visible = true
	refresh_view()
	return true


func close_panel() -> void:
	visible = false
	close_requested.emit()


func refresh_view() -> void:
	if not is_node_ready():
		return
	if not _configured:
		_inventory_list.clear()
		_loadout_list.clear()
		_detail_text.text = "装备面板不可用"
		_comparison_text.text = ""
		_equip_button.disabled = true
		_unequip_button.disabled = true
		_refresh_error_label()
		return
	var items_value: Variant = _inventory.call("get_items")
	var loadout_value: Variant = _loadout.call("get_items_by_slot")
	if typeof(items_value) != TYPE_ARRAY or typeof(loadout_value) != TYPE_DICTIONARY:
		_set_error("装备所有权数据不可用")
		return
	var inventory_items: Array = items_value
	var items_by_slot: Dictionary = loadout_value
	var newest_first_items: Array = inventory_items.duplicate()
	newest_first_items.reverse()
	_normalize_selection(newest_first_items, items_by_slot)
	var inventory_signature := _inventory_signature(inventory_items)
	var loadout_signature := _loadout_signature(items_by_slot)
	if (
		not _inventory_render_initialized
		or inventory_signature != _inventory_render_signature
	):
		_inventory_render_signature = inventory_signature
		_inventory_render_initialized = true
		_refresh_inventory_list(newest_first_items)
	if (
		not _loadout_render_initialized
		or loadout_signature != _loadout_render_signature
	):
		_loadout_render_signature = loadout_signature
		_loadout_render_initialized = true
		_refresh_loadout_list(items_by_slot)
	_sync_list_selections()
	_refresh_detail()
	_refresh_operation_hint_lifecycle()
	_refresh_battle_hint()
	_refresh_error_label()


func select_inventory_item(instance_id: String) -> bool:
	if not _configured or not bool(_inventory.call("has_item", instance_id)):
		return false
	_selected_kind = "inventory"
	_selected_instance_id = instance_id
	_selected_slot = EquipmentSlotScript.INVALID
	_clear_error()
	refresh_view()
	return true


func select_loadout_slot(slot: int) -> bool:
	if not _configured or not EquipmentSlotScript.is_valid(slot):
		return false
	_selected_kind = "loadout"
	_selected_slot = slot
	var item = _loadout.call("get_item", slot)
	_selected_instance_id = "" if item == null else String(item.instance_id)
	_clear_error()
	refresh_view()
	return true


func equip_selected() -> bool:
	return _perform_equip()


func unequip_selected() -> bool:
	return _perform_unequip()


func get_selected_instance_id() -> String:
	return _selected_instance_id


func get_inventory_view_instance_ids() -> Array[String]:
	return _inventory_view_instance_ids.duplicate()


func get_detail_text() -> String:
	return _detail_text.text if is_instance_valid(_detail_text) else ""


func get_comparison_text() -> String:
	return _comparison_text.text if is_instance_valid(_comparison_text) else ""


func get_operation_hint() -> String:
	return _operation_hint.text if is_instance_valid(_operation_hint) else ""


func get_last_error() -> String:
	return _last_error


func set_runtime_error(message: String) -> void:
	if message.is_empty():
		return
	_last_error = message
	_refresh_error_label()


func _normalize_selection(
	newest_first_items: Array, items_by_slot: Dictionary
) -> void:
	if _selected_kind == "inventory":
		if bool(_inventory.call("has_item", _selected_instance_id)):
			return
	elif _selected_kind == "loadout" and EquipmentSlotScript.is_valid(
		_selected_slot
	):
		var selected_item: Variant = items_by_slot.get(_selected_slot)
		if selected_item != null:
			_selected_instance_id = String(selected_item.instance_id)
			return
	if not newest_first_items.is_empty():
		_selected_kind = "inventory"
		_selected_instance_id = String(newest_first_items[0].instance_id)
		_selected_slot = EquipmentSlotScript.INVALID
		return
	for slot in EquipmentSlotScript.all_values():
		var equipped_item: Variant = items_by_slot.get(slot)
		if equipped_item == null:
			continue
		_selected_kind = "loadout"
		_selected_instance_id = String(equipped_item.instance_id)
		_selected_slot = slot
		return
	_selected_kind = ""
	_selected_instance_id = ""
	_selected_slot = EquipmentSlotScript.INVALID


func _refresh_inventory_list(newest_first_items: Array) -> void:
	_inventory_list.clear()
	_inventory_view_instance_ids.clear()
	_inventory_render_index_by_id.clear()
	for item in newest_first_items:
		var instance_id := String(item.instance_id)
		var item_index := _inventory_list.item_count
		_inventory_list.add_item(_list_entry_text(item))
		_inventory_list.set_item_metadata(item_index, instance_id)
		_inventory_view_instance_ids.append(instance_id)
		_inventory_render_index_by_id[instance_id] = item_index
	_inventory_empty_label.visible = newest_first_items.is_empty()
	_inventory_render_revision += 1


func _refresh_loadout_list(items_by_slot: Dictionary) -> void:
	_loadout_list.clear()
	_loadout_render_index_by_slot.clear()
	for slot in EquipmentSlotScript.all_values():
		var item: Variant = items_by_slot.get(slot)
		var slot_name := _slot_display_name(slot)
		var entry_text := "%s：空" % slot_name
		if item != null:
			entry_text = "%s：%s" % [slot_name, _compact_item_text(item)]
		var item_index := _loadout_list.item_count
		_loadout_list.add_item(entry_text)
		_loadout_list.set_item_metadata(item_index, slot)
		_loadout_render_index_by_slot[slot] = item_index
	_loadout_render_revision += 1


func _sync_list_selections() -> void:
	var inventory_selection := -1
	if _selected_kind == "inventory":
		inventory_selection = int(
			_inventory_render_index_by_id.get(_selected_instance_id, -1)
		)
	_sync_item_list_selection(_inventory_list, inventory_selection)

	var loadout_selection := -1
	if _selected_kind == "loadout":
		loadout_selection = int(
			_loadout_render_index_by_slot.get(_selected_slot, -1)
		)
	_sync_item_list_selection(_loadout_list, loadout_selection)


func _inventory_signature(inventory_items: Array) -> Array[String]:
	var signature: Array[String] = []
	for item in inventory_items:
		signature.append(String(item.instance_id))
	return signature


func _loadout_signature(items_by_slot: Dictionary) -> Array[String]:
	var signature: Array[String] = []
	for slot in EquipmentSlotScript.all_values():
		var item: Variant = items_by_slot.get(slot)
		signature.append("" if item == null else String(item.instance_id))
	return signature


func _invalidate_render_cache() -> void:
	_inventory_render_signature.clear()
	_loadout_render_signature.clear()
	_inventory_render_index_by_id.clear()
	_loadout_render_index_by_slot.clear()
	_inventory_render_initialized = false
	_loadout_render_initialized = false


static func _sync_item_list_selection(
	item_list: ItemList, desired_index: int
) -> void:
	var selected_indices: PackedInt32Array = item_list.get_selected_items()
	if desired_index < 0:
		if not selected_indices.is_empty():
			item_list.deselect_all()
		return
	if selected_indices.size() != 1 or int(selected_indices[0]) != desired_index:
		item_list.select(desired_index)


func _refresh_detail() -> void:
	var selected_item = _selected_item()
	_equip_button.visible = _selected_kind == "inventory" and selected_item != null
	_unequip_button.visible = _selected_kind == "loadout" and selected_item != null
	_equip_button.disabled = not _equip_button.visible
	_unequip_button.disabled = not _unequip_button.visible
	if selected_item == null:
		_detail_text.text = (
			"该槽位当前为空"
			if _selected_kind == "loadout"
			else "请选择一件装备"
		)
		_comparison_text.text = ""
		return
	_detail_text.text = _equipment_detail_text(selected_item)
	if _selected_kind != "inventory":
		_comparison_text.text = "当前已穿戴装备"
		return
	var comparison_value: Variant = _comparison_service.call(
		"preview", selected_item
	)
	if (
		typeof(comparison_value) != TYPE_DICTIONARY
		or (comparison_value as Dictionary).is_empty()
	):
		var message := String(_comparison_service.call("get_last_error"))
		if message.is_empty():
			message = "装备比较失败"
		_comparison_text.text = message
		_set_error(message)
		return
	_comparison_text.text = _comparison_result_text(comparison_value)


func _selected_item():
	if _selected_kind == "inventory":
		return _inventory.call("get_item", _selected_instance_id)
	if _selected_kind == "loadout" and EquipmentSlotScript.is_valid(
		_selected_slot
	):
		return _loadout.call("get_item", _selected_slot)
	return null


func _on_inventory_item_selected(item_index: int) -> void:
	if item_index < 0 or item_index >= _inventory_list.item_count:
		return
	select_inventory_item(String(_inventory_list.get_item_metadata(item_index)))


func _on_loadout_item_selected(item_index: int) -> void:
	if item_index < 0 or item_index >= _loadout_list.item_count:
		return
	select_loadout_slot(int(_loadout_list.get_item_metadata(item_index)))


func _on_equip_pressed() -> void:
	_perform_equip()


func _on_unequip_pressed() -> void:
	_perform_unequip()


func _perform_equip() -> bool:
	if _selected_kind != "inventory":
		return false
	var candidate = _inventory.call("get_item", _selected_instance_id)
	if candidate == null:
		_set_error("选中的装备已不在背包中")
		return false
	var template = _equipment_repository.call(
		"get_template", String(candidate.template_id)
	)
	if template == null:
		_set_error("选中的装备模板无效")
		return false
	var target_slot := int(template.slot)
	if not bool(_manager.call("equip", _selected_instance_id)):
		var message := String(_manager.call("get_last_error"))
		_set_error(message if not message.is_empty() else "装备失败")
		return false
	_selected_kind = "loadout"
	_selected_slot = target_slot
	_selected_instance_id = String(candidate.instance_id)
	_clear_error()
	_set_operation_hint_after_change()
	refresh_view()
	equipment_changed.emit()
	return true


func _perform_unequip() -> bool:
	if _selected_kind != "loadout" or not EquipmentSlotScript.is_valid(
		_selected_slot
	):
		return false
	var equipped_item = _loadout.call("get_item", _selected_slot)
	if equipped_item == null:
		_set_error("该槽位当前为空")
		return false
	var instance_id := String(equipped_item.instance_id)
	if not bool(_manager.call("unequip", _selected_slot)):
		var message := String(_manager.call("get_last_error"))
		_set_error(message if not message.is_empty() else "卸下失败")
		return false
	_selected_kind = "inventory"
	_selected_slot = EquipmentSlotScript.INVALID
	_selected_instance_id = instance_id
	_clear_error()
	_set_operation_hint_after_change()
	refresh_view()
	equipment_changed.emit()
	return true


func _equipment_detail_text(item) -> String:
	var template = _equipment_repository.call(
		"get_template", String(item.template_id)
	)
	var quality: Dictionary = _equipment_repository.call(
		"get_quality", int(item.rarity)
	)
	var quality_name := String(quality.get("display_name_zh", "未知品质"))
	var template_name := (
		String(template.name) if template != null else String(item.template_id)
	)
	var slot_name := (
		_slot_display_name(int(template.slot)) if template != null else "未知槽位"
	)
	var lines: Array[String] = [
		"[%s] %s" % [quality_name, template_name],
		"槽位：%s" % slot_name,
		"Item Lv.%d" % int(item.item_level),
		"",
		"主属性",
	]
	var main_stats_value: Variant = item.main_stats
	var main_stats: Dictionary = (
		main_stats_value if typeof(main_stats_value) == TYPE_DICTIONARY else {}
	)
	var has_main_stat := false
	for stat_id in ["hp", "atk", "def"]:
		if not main_stats.has(stat_id):
			continue
		has_main_stat = true
		lines.append(
			"%s +%s"
			% [MAIN_STAT_DISPLAY[stat_id], _format_number(float(main_stats[stat_id]))]
		)
	if not has_main_stat:
		lines.append("无")
	lines.append("")
	lines.append("普通词条")
	var affixes_value: Variant = item.affixes
	var affixes: Array = affixes_value if typeof(affixes_value) == TYPE_ARRAY else []
	if affixes.is_empty():
		lines.append("无")
	else:
		for affix_value in affixes:
			if typeof(affix_value) != TYPE_DICTIONARY:
				continue
			var affix: Dictionary = affix_value
			var affix_id := String(affix.get("affix_id", ""))
			var definition: Dictionary = _affix_repository.call(
				"get_affix", affix_id
			)
			var display_name := String(
				definition.get("display_name_zh", affix_id)
			)
			lines.append(
				"%s：%s"
				% [display_name, _format_affix_value(affix, definition)]
			)
	return "\n".join(lines)


func _comparison_result_text(comparison: Dictionary) -> String:
	var lines: Array[String] = []
	var current_power := int(comparison.get("current_battle_power", 0))
	var preview_power := int(comparison.get("preview_battle_power", 0))
	var power_delta := int(comparison.get("battle_power_delta", 0))
	lines.append(
		"当前配置战斗力 %d → %d（%s）"
		% [current_power, preview_power, _signed_integer(power_delta)]
	)
	lines.append("")
	lines.append("最终属性变化")
	var current_stats: Dictionary = comparison.get("current_final_stats", {})
	var preview_stats: Dictionary = comparison.get("preview_final_stats", {})
	var stat_deltas: Dictionary = comparison.get("stat_deltas", {})
	for field_id in CORE_STAT_DISPLAY:
		var current_value := float(current_stats.get(field_id, 0.0))
		var preview_value := float(preview_stats.get(field_id, 0.0))
		var delta := float(stat_deltas.get(field_id, 0.0))
		lines.append(
			"%s %s → %s（%s）"
			% [
				CORE_STAT_DISPLAY[field_id],
				_format_core_stat_value(field_id, current_value),
				_format_core_stat_value(field_id, preview_value),
				_format_stat_delta(field_id, delta),
			]
		)
	var build_deltas: Dictionary = comparison.get("build_modifier_deltas", {})
	var changed_build_lines: Array[String] = []
	for field_id in BUILD_DISPLAY:
		var delta := float(build_deltas.get(field_id, 0.0))
		if is_zero_approx(delta):
			continue
		changed_build_lines.append(
			"%s %s" % [BUILD_DISPLAY[field_id], _format_percentage_delta(delta)]
		)
	if not changed_build_lines.is_empty():
		lines.append("")
		lines.append("构筑属性变化")
		lines.append_array(changed_build_lines)
	return "\n".join(lines)


func _list_entry_text(item) -> String:
	return "%s\nItem Lv.%d" % [_compact_item_text(item), int(item.item_level)]


func _compact_item_text(item) -> String:
	var quality: Dictionary = _equipment_repository.call(
		"get_quality", int(item.rarity)
	)
	var quality_name := String(quality.get("display_name_zh", "未知品质"))
	var template = _equipment_repository.call(
		"get_template", String(item.template_id)
	)
	var template_name := (
		String(template.name) if template != null else String(item.template_id)
	)
	return "[%s] %s" % [quality_name, template_name]


func _slot_display_name(slot: int) -> String:
	var template = _equipment_repository.call("get_template_for_slot", slot)
	if template != null and not String(template.name).is_empty():
		return String(template.name)
	var slot_id := EquipmentSlotScript.to_id(slot)
	return slot_id if not slot_id.is_empty() else "未知槽位"


func _refresh_battle_hint() -> void:
	_active_battle_hint.visible = _is_active_battle()
	_active_battle_hint.text = (
		"战斗中换装仅影响下一场战斗"
		if _active_battle_hint.visible
		else ""
	)


func _set_operation_hint_after_change() -> void:
	var session_state := _session_state()
	if String(session_state.get("phase", "")) == "battle":
		_pending_next_encounter_battle_serial = int(
			session_state.get("battle_serial", 0)
		)
		_operation_hint.text = "已换装，将从下一场战斗开始生效。"
		return
	_pending_next_encounter_battle_serial = NO_PENDING_BATTLE_SERIAL
	_operation_hint.text = "装备配置已更新。"


func _refresh_operation_hint_lifecycle() -> void:
	if _pending_next_encounter_battle_serial == NO_PENDING_BATTLE_SERIAL:
		return
	var session_state := _session_state()
	if int(session_state.get("battle_serial", 0)) <= _pending_next_encounter_battle_serial:
		return
	_pending_next_encounter_battle_serial = NO_PENDING_BATTLE_SERIAL
	_operation_hint.text = ""


func _is_active_battle() -> bool:
	return String(_session_state().get("phase", "")) == "battle"


func _session_state() -> Dictionary:
	if not _object_has_methods(_session_controller, ["get_state"]):
		return {}
	var state_value: Variant = _session_controller.call("get_state")
	if typeof(state_value) != TYPE_DICTIONARY:
		return {}
	return (state_value as Dictionary).duplicate(true)


func _set_error(message: String) -> void:
	_last_error = message
	_refresh_error_label()
	operation_failed.emit(message)


func _clear_error() -> void:
	_last_error = ""
	_refresh_error_label()


func _refresh_error_label() -> void:
	if not is_instance_valid(_error_label):
		return
	_error_label.visible = not _last_error.is_empty()
	_error_label.text = (
		"装备系统错误：%s" % _last_error if _error_label.visible else ""
	)


func _validate_dependencies() -> bool:
	return (
		_object_has_methods(
			_inventory, ["get_items", "get_item", "has_item"]
		)
		and _object_has_methods(
			_loadout, ["get_items_by_slot", "get_item"]
		)
		and _object_has_methods(
			_manager, ["equip", "unequip", "get_last_error"]
		)
		and _object_has_methods(
			_equipment_repository,
			["is_valid", "get_template", "get_template_for_slot", "get_quality"]
		)
		and bool(_equipment_repository.call("is_valid"))
		and _object_has_methods(_affix_repository, ["is_valid", "get_affix"])
		and bool(_affix_repository.call("is_valid"))
		and _object_has_methods(
			_comparison_service, ["is_valid", "preview", "get_last_error"]
		)
		and bool(_comparison_service.call("is_valid"))
		and _object_has_methods(_session_controller, ["get_state"])
	)


static func _format_affix_value(
	affix: Dictionary, definition: Dictionary
) -> String:
	var value := float(affix.get("value", 0.0))
	var value_kind := String(
		affix.get("value_kind", definition.get("value_kind", ""))
	)
	if value_kind in ["ratio", "max_hp_ratio"]:
		return "+%.2f%%" % (value * 100.0)
	return "+%s" % _format_number(value)


static func _format_stat_delta(field_id: String, delta: float) -> String:
	if field_id in ["crit_rate", "crit_damage_multiplier", "haste"]:
		return _format_percentage_delta(delta)
	return _signed_number(delta)


static func _format_core_stat_value(field_id: String, value: float) -> String:
	if field_id in ["crit_rate", "crit_damage_multiplier", "haste"]:
		return "%.2f%%" % (value * 100.0)
	return _format_number(value)


static func _format_percentage_delta(delta: float) -> String:
	return "%s%.2f%%" % ["+" if delta >= 0.0 else "", delta * 100.0]


static func _signed_number(value: float) -> String:
	return "%s%s" % ["+" if value >= 0.0 else "", _format_number(value)]


static func _signed_integer(value: int) -> String:
	return "%s%d" % ["+" if value >= 0 else "", value]


static func _format_number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.2f" % value


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
