class_name EquipmentPanel
extends PanelContainer

signal close_requested
signal equipment_changed
signal gameplay_settings_changed
signal operation_failed(message: String)

const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")

const NO_PENDING_BATTLE_SERIAL := -1
const FEEDBACK_DURATION_SECONDS := 4.0
const FEATURE_AUTO_SALVAGE := "auto_salvage"
const EQUIPMENT_ESSENCE_ID := "equipment_essence"
const HIGH_QUALITY_RARITIES := [
	EquipmentRarityScript.EPIC,
	EquipmentRarityScript.LEGENDARY,
]
const RECOMMENDATION_BADGES := {
	"strong_recommendation": "【强推】",
	"build_candidate": "【Build】",
	"sidegrade": "【侧向】",
	"clear_downgrade": "【降级】",
}
const RECOMMENDATION_DISPLAY_NAMES := {
	"strong_recommendation": "强烈推荐",
	"build_candidate": "Build 候选",
	"sidegrade": "侧向选择",
	"clear_downgrade": "明显降级",
}
const RECOMMENDATION_REASON_DISPLAY := {
	"fills_empty_slot": "填补空槽",
	"battle_power_up": "战斗力提升",
	"output_up": "通用输出提升",
	"survivability_up": "生存能力提升",
	"output_tradeoff": "输出提升，但存在属性取舍",
	"survivability_tradeoff": "生存提升，但存在属性取舍",
	"basic_attack_build": "普攻构筑候选",
	"skill_build": "技能构筑候选",
	"burn_build": "灼烧构筑候选",
	"boss_build": "Boss 向候选",
	"full_hp_build": "满生命增伤候选",
	"low_hp_build": "低生命增伤候选",
	"crit_heal_build": "暴击回血候选",
	"profession_passive_synergy": "职业被动联动",
	"secondary_skill_synergy": "第二技能联动",
	"legendary_rule_synergy": "Legendary Rule 联动",
	"multi_core_down": "多项核心指标明显下降",
	"evaluation_unavailable": "当前无法完成装备评估",
}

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
const MODAL_MINIMUM_SIZE := Vector2(1240.0, 620.0)
const MODAL_MAXIMUM_SIZE := Vector2(1560.0, 860.0)
const MODAL_VIEWPORT_PADDING := Vector2(24.0, 24.0)

@onready var _modal_body: PanelContainer = %EquipmentModalBody
@onready var _inventory_list: ItemList = %InventoryList
@onready var _inventory_empty_label: Label = %InventoryEmptyLabel
@onready var _attention_filter_toggle: CheckButton = %AttentionFilterToggle
@onready var _loadout_list: ItemList = %LoadoutList
@onready var _detail_text: RichTextLabel = %EquipmentDetailText
@onready var _comparison_text: RichTextLabel = %EquipmentComparisonText
@onready var _equip_button: Button = %EquipButton
@onready var _unequip_button: Button = %UnequipButton
@onready var _salvage_one_button: Button = %SalvageOneButton
@onready var _lock_button: Button = %LockButton
@onready var _rule_codex_button: Button = %RuleCodexButton
@onready var _rule_codex_dialog: AcceptDialog = %RuleCodexDialog
@onready var _salvage_confirmation_dialog: ConfirmationDialog = %SalvageConfirmationDialog
@onready var _enhancement_detail: Label = %EnhancementDetail
@onready var _enhance_button: Button = %EnhanceButton
@onready var _auto_salvage_toggle: CheckButton = %SafeCommonAutoSalvageToggle
@onready var _rare_auto_salvage_toggle: CheckButton = %RareClearDowngradeToggle
@onready var _auto_salvage_unlock_label: Label = %AutoSalvageUnlockLabel
@onready var _one_click_salvage_section: VBoxContainer = %OneClickSalvageSection
@onready var _one_click_common_toggle: CheckButton = %OneClickCommonToggle
@onready var _one_click_rare_toggle: CheckButton = %OneClickRareToggle
@onready var _one_click_epic_toggle: CheckButton = %OneClickEpicToggle
@onready var _one_click_legendary_toggle: CheckButton = %OneClickLegendaryToggle
@onready var _one_click_salvage_button: Button = %OneClickSalvageButton
@onready var _feedback_label: Label = %EquipmentFeedbackLabel
@onready var _close_button: Button = %CloseButton

var _inventory
var _loadout
var _manager
var _equipment_repository
var _affix_repository
var _collection_state
var _comparison_service
var _evaluation_service
var _recommendation_classifier
var _session_controller
var _salvage_service
var _equipment_lock_service
var _slot_enhancement_service
var _slot_enhancement_state
var _resource_wallet
var _auto_salvage_settings
var _auto_salvage_service
var _feature_unlock_resolver
var _character_state
var _auto_salvage_feedback_source
var _salvage_preview_text: String = ""
var _auto_salvage_feedback_text: String = ""
var _last_auto_salvage_feedback_signature: String = ""
var _feedback_source: String = ""
var _feedback_revision: int = 0

var _configured: bool = false
var _m6_configured: bool = false
var _m9_configured: bool = false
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
var _pending_salvage_instance_id: String = ""
var _auto_toggle_refreshing: bool = false
var _lock_configured: bool = false
var _codex_configured: bool = false
var _one_click_locked_skip_count: int = 0
var _attention_filter_enabled: bool = false
var _inventory_has_items: bool = false
var _evaluation_by_instance_id: Dictionary = {}
var _recommendation_by_instance_id: Dictionary = {}
var _one_click_rarity_selected: Dictionary = {
	EquipmentRarityScript.COMMON: true,
	EquipmentRarityScript.RARE: false,
	EquipmentRarityScript.EPIC: false,
	EquipmentRarityScript.LEGENDARY: false,
}


func configure(dependencies: Dictionary) -> bool:
	_inventory = dependencies.get("inventory")
	_loadout = dependencies.get("loadout")
	_manager = dependencies.get("equipment_manager")
	_equipment_repository = dependencies.get("equipment_repository")
	_affix_repository = dependencies.get("affix_repository")
	_collection_state = dependencies.get("collection_state")
	_comparison_service = dependencies.get("comparison_service")
	_evaluation_service = dependencies.get("evaluation_service")
	_recommendation_classifier = dependencies.get("recommendation_classifier")
	_session_controller = dependencies.get("session_controller")
	_salvage_service = dependencies.get("salvage_service")
	_equipment_lock_service = dependencies.get("equipment_lock_service")
	_slot_enhancement_service = dependencies.get("slot_enhancement_service")
	_slot_enhancement_state = dependencies.get("slot_enhancement_state")
	_resource_wallet = dependencies.get("resource_wallet")
	_auto_salvage_settings = dependencies.get("auto_salvage_settings")
	_auto_salvage_service = dependencies.get("auto_salvage_service")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_character_state = dependencies.get("character_state")
	_auto_salvage_feedback_source = dependencies.get("auto_salvage_feedback_source")
	_invalidate_render_cache()
	var m6_dependencies := [
		_salvage_service,
		_slot_enhancement_service,
		_slot_enhancement_state,
		_resource_wallet,
		_auto_salvage_settings,
		_auto_salvage_service,
		_feature_unlock_resolver,
		_character_state,
	]
	var provided_m6_count := 0
	for dependency in m6_dependencies:
		if dependency != null:
			provided_m6_count += 1
	_m6_configured = (
		provided_m6_count == m6_dependencies.size()
		and _validate_m6_dependencies()
	)
	var m9_dependencies := [_evaluation_service, _recommendation_classifier]
	var provided_m9_count := 0
	for dependency in m9_dependencies:
		if dependency != null:
			provided_m9_count += 1
	_m9_configured = (
		provided_m9_count == m9_dependencies.size()
		and _validate_m9_dependencies()
	)
	_lock_configured = (
		_equipment_lock_service != null
		and _object_has_methods(
			_equipment_lock_service,
			["set_locked", "uses_runtime_dependencies"],
		)
		and bool(
			_equipment_lock_service.call(
				"uses_runtime_dependencies", _inventory, _loadout
			)
		)
	)
	_codex_configured = (
		_collection_state != null
		and _object_has_methods(_collection_state, ["is_valid", "to_dictionary"])
		and bool(_collection_state.call("is_valid"))
		and _object_has_methods(
			_affix_repository, ["get_legendary_rule_ids", "get_legendary_rule"]
		)
	)
	_configured = (
		_validate_dependencies()
		and (provided_m6_count == 0 or _m6_configured)
		and (provided_m9_count == 0 or _m9_configured)
		and (_equipment_lock_service == null or _lock_configured)
	)
	if not _configured:
		_last_error = "装备面板依赖不完整"
	if is_node_ready():
		refresh_view()
	return _configured


func _ready() -> void:
	_inventory_list.item_selected.connect(_on_inventory_item_selected)
	_attention_filter_toggle.toggled.connect(_on_attention_filter_toggled)
	_loadout_list.item_selected.connect(_on_loadout_item_selected)
	_equip_button.pressed.connect(_on_equip_pressed)
	_unequip_button.pressed.connect(_on_unequip_pressed)
	_salvage_one_button.pressed.connect(_on_salvage_one_pressed)
	_lock_button.pressed.connect(_on_lock_pressed)
	_rule_codex_button.pressed.connect(open_rule_codex)
	_salvage_confirmation_dialog.confirmed.connect(_on_salvage_confirmed)
	_salvage_confirmation_dialog.canceled.connect(cancel_pending_salvage)
	_enhance_button.pressed.connect(_on_enhance_pressed)
	_auto_salvage_toggle.toggled.connect(_on_auto_salvage_toggled)
	_rare_auto_salvage_toggle.toggled.connect(_on_rare_auto_salvage_toggled)
	_one_click_common_toggle.toggled.connect(
		_on_one_click_rarity_toggled.bind(EquipmentRarityScript.COMMON)
	)
	_one_click_rare_toggle.toggled.connect(
		_on_one_click_rarity_toggled.bind(EquipmentRarityScript.RARE)
	)
	_one_click_epic_toggle.toggled.connect(
		_on_one_click_rarity_toggled.bind(EquipmentRarityScript.EPIC)
	)
	_one_click_legendary_toggle.toggled.connect(
		_on_one_click_rarity_toggled.bind(EquipmentRarityScript.LEGENDARY)
	)
	_one_click_salvage_button.pressed.connect(_on_one_click_salvage_pressed)
	_close_button.pressed.connect(close_panel)
	get_viewport().size_changed.connect(_refresh_modal_size)
	_refresh_modal_size()
	_apply_m6_visibility()
	_rule_codex_button.disabled = not _codex_configured
	_sync_one_click_rarity_controls()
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


func open_rule_codex() -> bool:
	if not _codex_configured:
		_show_feedback("Rule 图鉴暂不可用。", "operation")
		return false
	_rule_codex_dialog.dialog_text = get_rule_codex_text()
	_rule_codex_dialog.popup_centered(Vector2i(760, 540))
	return true


func get_rule_codex_text() -> String:
	if not _codex_configured:
		return "Rule 图鉴暂不可用。"
	var collection: Dictionary = _collection_state.call("to_dictionary")
	var discovered_value: Variant = collection.get("discovered_legendary_rule_ids", [])
	var discovered: Array = discovered_value if typeof(discovered_value) == TYPE_ARRAY else []
	var global_layer := 0
	if _character_state != null:
		global_layer = int(_character_state.get("global_layer"))
	var active := (
		_feature_unlock_resolver != null
		and _object_has_methods(_feature_unlock_resolver, ["is_unlocked"])
		and bool(
			_feature_unlock_resolver.call(
				"is_unlocked", "legendary_rule", global_layer
			)
		)
	)
	var rule_ids: Array = _affix_repository.call("get_legendary_rule_ids")
	var lines: Array[String] = [
		"全局状态：%s" % ("已激活" if active else "封印中"),
		"同名 Legendary Rule 在同一套装中只激活一次，不叠加。",
		"已发现 %d / %d" % [discovered.size(), rule_ids.size()],
		"",
	]
	for rule_id_value in rule_ids:
		var rule_id := String(rule_id_value)
		if rule_id in discovered:
			var rule: Dictionary = _affix_repository.call(
				"get_legendary_rule", rule_id
			)
			lines.append("● %s　[%s]" % [
				String(rule.get("display_name_zh", rule_id)),
				"激活" if active else "封印",
			])
		else:
			lines.append("○ ???　[未发现]")
	return "\n".join(lines)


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
		_salvage_one_button.disabled = true
		_lock_button.disabled = true
		_rule_codex_button.disabled = true
		_one_click_salvage_button.disabled = true
		_enhance_button.disabled = true
		_auto_salvage_toggle.disabled = true
		_rare_auto_salvage_toggle.disabled = true
		_refresh_error_label()
		return
	_rule_codex_button.disabled = not _codex_configured
	var items_value: Variant = _inventory.call("get_items")
	var loadout_value: Variant = _loadout.call("get_items_by_slot")
	if typeof(items_value) != TYPE_ARRAY or typeof(loadout_value) != TYPE_DICTIONARY:
		_set_error("装备所有权数据不可用")
		return
	var inventory_items: Array = items_value
	var items_by_slot: Dictionary = loadout_value
	_inventory_has_items = not inventory_items.is_empty()
	_refresh_recommendation_snapshot(inventory_items)
	var newest_first_items: Array = inventory_items.duplicate()
	newest_first_items.reverse()
	var visible_items := _filtered_inventory_items(newest_first_items)
	_normalize_selection(visible_items, items_by_slot)
	var inventory_signature := _inventory_signature(visible_items)
	var loadout_signature := _loadout_signature(items_by_slot)
	if (
		not _inventory_render_initialized
		or inventory_signature != _inventory_render_signature
	):
		_inventory_render_signature = inventory_signature
		_inventory_render_initialized = true
		_refresh_inventory_list(visible_items)
	if (
		not _loadout_render_initialized
		or loadout_signature != _loadout_render_signature
	):
		_loadout_render_signature = loadout_signature
		_loadout_render_initialized = true
		_refresh_loadout_list(items_by_slot)
	_sync_list_selections()
	_refresh_detail()
	if _m6_configured:
		_refresh_enhancement()
		_refresh_auto_salvage()
		_refresh_one_click_salvage_state(inventory_items)
	_refresh_operation_hint_lifecycle()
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


func salvage_selected() -> bool:
	if _selected_kind != "inventory" or _selected_instance_id.is_empty():
		return false
	return _request_manual_salvage(_selected_instance_id)


func set_selected_locked(locked: bool) -> bool:
	return _perform_lock_request(locked)


func has_pending_salvage_confirmation() -> bool:
	return not _pending_salvage_instance_id.is_empty()


func confirm_pending_salvage() -> bool:
	if _pending_salvage_instance_id.is_empty():
		return false
	return _commit_pending_salvage()


func cancel_pending_salvage() -> void:
	_pending_salvage_instance_id = ""
	if is_instance_valid(_salvage_confirmation_dialog):
		_salvage_confirmation_dialog.hide()


func enhance_selected_slot() -> bool:
	return _perform_enhancement()


func request_safe_common_enabled(enabled: bool) -> bool:
	return _perform_auto_salvage_setting_request(enabled)


func request_rare_clear_downgrade_enabled(enabled: bool) -> bool:
	return _perform_rare_auto_salvage_setting_request(enabled)


func set_attention_filter_enabled(enabled: bool) -> void:
	_attention_filter_enabled = enabled
	if is_node_ready():
		_attention_filter_toggle.set_pressed_no_signal(enabled)
		_invalidate_render_cache()
		refresh_view()


func is_attention_filter_enabled() -> bool:
	return _attention_filter_enabled


func set_one_click_rarity_selected(rarity: int, selected: bool) -> bool:
	if not EquipmentRarityScript.is_valid(rarity):
		return false
	_one_click_rarity_selected[rarity] = selected
	if is_node_ready():
		_sync_one_click_rarity_controls()
		_refresh_one_click_salvage_state_from_inventory()
	return true


func is_one_click_rarity_selected(rarity: int) -> bool:
	return bool(_one_click_rarity_selected.get(rarity, false))


func get_one_click_salvage_target_ids() -> Array[String]:
	return _one_click_target_ids()


func one_click_salvage() -> bool:
	return _perform_one_click_salvage()


func get_selected_instance_id() -> String:
	return _selected_instance_id


func get_inventory_view_instance_ids() -> Array[String]:
	return _inventory_view_instance_ids.duplicate()


func get_detail_text() -> String:
	return _detail_text.text if is_instance_valid(_detail_text) else ""


func get_comparison_text() -> String:
	return _comparison_text.text if is_instance_valid(_comparison_text) else ""


func get_operation_hint() -> String:
	return _feedback_label.text if is_instance_valid(_feedback_label) else ""


func get_enhancement_text() -> String:
	return _enhancement_detail.text if is_instance_valid(_enhancement_detail) else ""


func get_salvage_preview_text() -> String:
	return _salvage_preview_text


func get_salvage_confirmation_identity_text() -> String:
	return (
		_salvage_confirmation_dialog.dialog_text
		if is_instance_valid(_salvage_confirmation_dialog)
		else ""
	)


func get_auto_salvage_feedback_text() -> String:
	return _auto_salvage_feedback_text


func get_last_error() -> String:
	return _last_error


func set_runtime_error(message: String) -> void:
	if message.is_empty():
		return
	_last_error = message
	_refresh_error_label()


func _refresh_recommendation_snapshot(inventory_items: Array) -> void:
	_evaluation_by_instance_id.clear()
	_recommendation_by_instance_id.clear()
	if not _m9_configured:
		return
	for item in inventory_items:
		var instance_id := String(item.instance_id)
		var evaluation = _evaluation_service.call("evaluate", item)
		var recommendation = _recommendation_classifier.call(
			"classify", evaluation
		)
		_evaluation_by_instance_id[instance_id] = evaluation
		_recommendation_by_instance_id[instance_id] = recommendation


func _filtered_inventory_items(newest_first_items: Array) -> Array:
	if not _attention_filter_enabled:
		return newest_first_items
	var filtered: Array = []
	for item in newest_first_items:
		var instance_id := String(item.instance_id)
		var recommendation := _result_dictionary(
			_recommendation_by_instance_id.get(instance_id)
		)
		if not bool(recommendation.get("recommendation_valid", false)):
			continue
		var classification := String(recommendation.get("classification", ""))
		if classification in ["strong_recommendation", "build_candidate"]:
			filtered.append(item)
	return filtered


static func _array_has_instance_id(items: Array, instance_id: String) -> bool:
	for item in items:
		if String(item.instance_id) == instance_id:
			return true
	return false


func _normalize_selection(
	newest_first_items: Array, items_by_slot: Dictionary
) -> void:
	if _selected_kind == "inventory":
		if (
			bool(_inventory.call("has_item", _selected_instance_id))
			and _array_has_instance_id(newest_first_items, _selected_instance_id)
		):
			return
		if not newest_first_items.is_empty():
			_selected_instance_id = String(newest_first_items[0].instance_id)
			_selected_slot = EquipmentSlotScript.INVALID
			return
		if _attention_filter_enabled:
			_selected_kind = ""
			_selected_instance_id = ""
			_selected_slot = EquipmentSlotScript.INVALID
			return
	elif _selected_kind == "loadout" and EquipmentSlotScript.is_valid(
		_selected_slot
	):
		var selected_item: Variant = items_by_slot.get(_selected_slot)
		_selected_instance_id = (
			"" if selected_item == null else String(selected_item.instance_id)
		)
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
		_inventory_list.add_item(_list_entry_text(item, instance_id))
		_inventory_list.set_item_metadata(item_index, instance_id)
		_inventory_list.set_item_tooltip(
			item_index, "%s · Item Lv.%d" % [_compact_item_text(item), int(item.item_level)]
		)
		_apply_item_name_color(_inventory_list, item_index, item)
		_inventory_view_instance_ids.append(instance_id)
		_inventory_render_index_by_id[instance_id] = item_index
	_inventory_empty_label.visible = newest_first_items.is_empty()
	_inventory_empty_label.text = (
		"当前筛选下暂无值得关注装备"
		if _attention_filter_enabled and _inventory_has_items
		else "暂无装备"
	)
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
		if _m6_configured:
			var evaluation = _slot_enhancement_service.call("evaluate", slot)
			if _object_has_methods(evaluation, ["to_dictionary"]):
				var evaluation_data: Dictionary = evaluation.call("to_dictionary")
				entry_text += "  +%d" % int(evaluation_data.get("current_level", 0))
		var item_index := _loadout_list.item_count
		_loadout_list.add_item(entry_text)
		_loadout_list.set_item_metadata(item_index, slot)
		if item != null:
			_apply_item_name_color(_loadout_list, item_index, item)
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
	var signature: Array[String] = [
		"attention:%s" % str(_attention_filter_enabled),
	]
	for item in inventory_items:
		var instance_id := String(item.instance_id)
		var recommendation := _result_dictionary(
			_recommendation_by_instance_id.get(instance_id)
		)
		signature.append(
			"%s:%s:%s:%s" % [
				instance_id,
				str(bool(recommendation.get("recommendation_valid", false))),
				String(recommendation.get("classification", "")),
				str(bool(item.locked)),
			]
		)
	return signature


func _loadout_signature(items_by_slot: Dictionary) -> Array[String]:
	var signature: Array[String] = []
	for slot in EquipmentSlotScript.all_values():
		var item: Variant = items_by_slot.get(slot)
		var item_id := "" if item == null else String(item.instance_id)
		var item_locked := false if item == null else bool(item.locked)
		var level := -1
		if _m6_configured:
			var evaluation = _slot_enhancement_service.call("evaluate", slot)
			if _object_has_methods(evaluation, ["to_dictionary"]):
				level = int((evaluation.call("to_dictionary") as Dictionary).get("current_level", -1))
		signature.append("%s:%d:%s" % [item_id, level, str(item_locked)])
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
	_lock_button.visible = _lock_configured and selected_item != null
	_lock_button.disabled = not _lock_button.visible
	if selected_item != null:
		_lock_button.text = "解锁" if bool(selected_item.locked) else "锁定"
	_salvage_one_button.text = "分解"
	_equip_button.visible = _selected_kind == "inventory" and selected_item != null
	_unequip_button.visible = _selected_kind == "loadout" and selected_item != null
	_salvage_one_button.visible = (
		_m6_configured and _selected_kind == "inventory" and selected_item != null
	)
	_equip_button.disabled = not _equip_button.visible
	_unequip_button.disabled = not _unequip_button.visible
	_salvage_one_button.disabled = (
		not _salvage_one_button.visible
		or (selected_item != null and bool(selected_item.locked))
	)
	if selected_item == null:
		_detail_text.text = (
			"该槽位当前为空"
			if _selected_kind == "loadout"
			else (
				"当前筛选下暂无值得关注装备"
				if _attention_filter_enabled and _inventory_has_items
				else "请选择一件装备"
			)
		)
		_comparison_text.text = ""
		_salvage_preview_text = ""
		return
	_detail_text.text = _equipment_detail_text(selected_item)
	if _m6_configured:
		var quality: Dictionary = _equipment_repository.call(
			"get_quality", int(selected_item.rarity)
		)
		var salvage_yield := int(quality.get("salvage_essence", 0))
		_salvage_preview_text = (
			"分解该装备可获得：装备精华 × %d" % salvage_yield
			if _selected_kind == "inventory"
			else ""
		)
		if _selected_kind == "inventory":
			_salvage_one_button.text = "分解（+%d 精华）" % salvage_yield
	if _selected_kind != "inventory":
		_comparison_text.text = "当前已穿戴装备"
		return
	var evaluation = _evaluation_by_instance_id.get(
		String(selected_item.instance_id)
	)
	var recommendation = _recommendation_by_instance_id.get(
		String(selected_item.instance_id)
	)
	var recommendation_text := _recommendation_result_text(
		evaluation, recommendation
	)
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
		_comparison_text.text = recommendation_text
		if not message.is_empty():
			_comparison_text.text += "\n" + message
		_set_error(message)
		return
	_comparison_text.text = "%s\n%s" % [
		recommendation_text,
		_comparison_result_text(comparison_value),
	]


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


func _on_attention_filter_toggled(enabled: bool) -> void:
	set_attention_filter_enabled(enabled)


func _on_loadout_item_selected(item_index: int) -> void:
	if item_index < 0 or item_index >= _loadout_list.item_count:
		return
	select_loadout_slot(int(_loadout_list.get_item_metadata(item_index)))


func _on_equip_pressed() -> void:
	_perform_equip()


func _on_unequip_pressed() -> void:
	_perform_unequip()


func _on_salvage_one_pressed() -> void:
	salvage_selected()


func _on_lock_pressed() -> void:
	var item = _selected_item()
	if item != null:
		_perform_lock_request(not bool(item.locked))


func _on_salvage_confirmed() -> void:
	_commit_pending_salvage()


func _on_enhance_pressed() -> void:
	_perform_enhancement()


func _on_auto_salvage_toggled(enabled: bool) -> void:
	if _auto_toggle_refreshing:
		return
	_perform_auto_salvage_setting_request(enabled)


func _on_rare_auto_salvage_toggled(enabled: bool) -> void:
	if _auto_toggle_refreshing:
		return
	_perform_rare_auto_salvage_setting_request(enabled)


func _on_one_click_rarity_toggled(enabled: bool, rarity: int) -> void:
	_one_click_rarity_selected[rarity] = enabled
	_refresh_one_click_salvage_state_from_inventory()


func _on_one_click_salvage_pressed() -> void:
	_perform_one_click_salvage()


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
	_invalidate_render_cache()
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
	_invalidate_render_cache()
	refresh_view()
	equipment_changed.emit()
	return true


func _perform_lock_request(locked: bool) -> bool:
	if not _lock_configured:
		return false
	var item = _selected_item()
	if item == null:
		return false
	var result_value: Variant = _equipment_lock_service.call(
		"set_locked", String(item.instance_id), locked
	)
	if typeof(result_value) != TYPE_DICTIONARY:
		_set_error("装备锁定服务返回了无效结果。")
		return false
	var result: Dictionary = result_value
	if bool(result.get("success", false)):
		_clear_error()
		_show_feedback("装备已锁定。" if locked else "装备已解锁。", "operation")
		_invalidate_render_cache()
		refresh_view()
		if bool(result.get("changed", false)):
			equipment_changed.emit()
		return true
	if bool(result.get("gameplay_rejection", false)):
		_show_feedback("装备锁定请求未执行。", "operation")
		return false
	_set_error("装备锁定状态提交失败；请保留当前存档并重试。")
	return false


func _request_manual_salvage(instance_id: String) -> bool:
	if instance_id.is_empty():
		return false
	var item = _inventory.call("get_item", instance_id)
	if item == null:
		_show_feedback("分解请求已拒绝：选中装备已不在背包中。", "operation")
		return false
	if bool(item.locked):
		_show_feedback("已锁定装备不能分解。", "operation")
		return false
	_pending_salvage_instance_id = instance_id
	if int(item.rarity) in HIGH_QUALITY_RARITIES:
		var quality: Dictionary = _equipment_repository.call(
			"get_quality", int(item.rarity)
		)
		var template = _equipment_repository.call(
			"get_template", String(item.template_id)
		)
		var confirmation_identity := "[%s] %s" % [
			String(quality.get("display_name_zh", "未知品质")),
			String(template.name) if template != null else String(item.template_id),
		]
		_salvage_confirmation_dialog.dialog_text = (
			"%s\n\n分解后无法恢复，是否继续？" % confirmation_identity
		)
		_salvage_confirmation_dialog.popup_centered(Vector2i(520, 270))
		return true
	return _commit_pending_salvage()


func _commit_pending_salvage() -> bool:
	if _pending_salvage_instance_id.is_empty():
		return false
	var requested_id := _pending_salvage_instance_id
	_pending_salvage_instance_id = ""
	var result = _salvage_service.call("salvage_one", requested_id)
	return _handle_salvage_result(result, false)


func _perform_one_click_salvage() -> bool:
	if not _m6_configured:
		return false
	var plan := _one_click_salvage_plan()
	var target_ids: Array[String] = plan["target_ids"]
	_one_click_locked_skip_count = int(plan["locked_skip_count"])
	if target_ids.is_empty():
		if _one_click_locked_skip_count > 0:
			_show_feedback(
				"没有可分解装备；已跳过 %d 件锁定装备。"
				% _one_click_locked_skip_count,
				"operation",
			)
		_refresh_one_click_salvage_state_from_inventory()
		return false
	# The persistent rarity selectors are the complete destructive scope. This
	# path intentionally bypasses the manual Epic/Legendary confirmation state.
	var result = _salvage_service.call("salvage_batch", target_ids)
	var succeeded := _handle_salvage_result(result, true)
	if succeeded and _one_click_locked_skip_count > 0:
		var data := _result_dictionary(result)
		_show_feedback(
			"实际分解 %d 件，因锁定跳过 %d 件，获得装备精华 × %d。"
			% [
				(data.get("salvaged_items", []) as Array).size(),
				_one_click_locked_skip_count,
				int(data.get("total_essence", 0)),
			],
			"operation",
		)
	return succeeded


func _one_click_target_ids() -> Array[String]:
	return _one_click_salvage_plan()["target_ids"]


func _one_click_salvage_plan() -> Dictionary:
	var target_ids: Array[String] = []
	var locked_skip_count := 0
	if not _m6_configured or not _object_has_methods(_inventory, ["get_items"]):
		return {"target_ids": target_ids, "locked_skip_count": locked_skip_count}
	var items_value: Variant = _inventory.call("get_items")
	if typeof(items_value) != TYPE_ARRAY:
		return {"target_ids": target_ids, "locked_skip_count": locked_skip_count}
	for item in items_value as Array:
		if bool(_one_click_rarity_selected.get(int(item.rarity), false)):
			if bool(item.locked):
				locked_skip_count += 1
			else:
				target_ids.append(String(item.instance_id))
	return {"target_ids": target_ids, "locked_skip_count": locked_skip_count}


func _handle_salvage_result(result, one_click: bool) -> bool:
	if not _object_has_methods(
		result,
		["is_success", "is_gameplay_rejection", "is_technical_failure", "to_dictionary"],
	):
		_set_error("分解服务返回了无法识别的技术结果，请保留装备并联系开发者。")
		return false
	var data: Dictionary = result.call("to_dictionary")
	if bool(result.call("is_success")):
		_clear_error()
		_show_feedback((
			"已分解 %d 件装备，获得装备精华 × %d。"
			if one_click
			else "分解成功：%d 件装备，获得装备精华 × %d。"
		) % [
			(data.get("salvaged_items", []) as Array).size(),
			int(data.get("total_essence", 0)),
		], "operation")
		_selected_kind = ""
		_selected_instance_id = ""
		_selected_slot = EquipmentSlotScript.INVALID
		_invalidate_render_cache()
		refresh_view()
		equipment_changed.emit()
		return true
	if bool(result.call("is_gameplay_rejection")):
		_show_feedback(
			"分解未执行：%s" % _salvage_rejection_message(
				String(data.get("error", ""))
			),
			"operation",
		)
		return false
	var diagnostic := String(data.get("diagnostic", ""))
	_set_error(
		"分解事务发生技术故障，未按成功处理；请确认装备与资源状态。%s"
		% (" 诊断：%s" % diagnostic if not diagnostic.is_empty() else "")
	)
	return false


func _refresh_enhancement() -> void:
	if not EquipmentSlotScript.is_valid(_selected_slot):
		_enhancement_detail.text = "选择任意槽位查看强化；空槽也可强化。"
		_enhance_button.disabled = true
		return
	var evaluation = _slot_enhancement_service.call("evaluate", _selected_slot)
	if not _object_has_methods(evaluation, ["to_dictionary"]):
		_enhancement_detail.text = "强化评估不可用"
		_enhance_button.disabled = true
		return
	var data: Dictionary = evaluation.call("to_dictionary")
	if not String(data.get("technical_error", "")).is_empty():
		_enhancement_detail.text = "强化评估发生技术故障，请检查正式配置。"
		_enhance_button.disabled = true
		return
	var current_multiplier := float(data.get("current_multiplier", 1.0))
	var lines: Array[String] = [
		"%s · 当前 +%d" % [
			_slot_display_name(_selected_slot),
			int(data.get("current_level", 0)),
		],
		"主属性倍率：×%.3f（增幅 %.1f%%）" % [
			current_multiplier,
			(current_multiplier - 1.0) * 100.0,
		],
	]
	if bool(data.get("is_at_cap", false)):
		lines.append("已达到 +%d 上限" % int(data.get("current_level", 0)))
	else:
		lines.append("下一等级：+%d · ×%.3f" % [
			int(data.get("next_level", -1)),
			float(data.get("next_multiplier", 0.0)),
		])
		lines.append("消耗：金币 %d（现有 %d，%s）" % [
			int(data.get("gold_cost", 0)),
			int(data.get("current_gold", 0)),
			"充足" if bool(data.get("has_enough_gold", false)) else "不足",
		])
		lines.append("装备精华 %d（现有 %d，%s）" % [
			int(data.get("equipment_essence_cost", 0)),
			int(data.get("current_equipment_essence", 0)),
			"充足" if bool(data.get("has_enough_equipment_essence", false)) else "不足",
		])
	if not bool(data.get("feature_unlocked", false)):
		lines.append("未解锁：%s" % _feature_requirement_text("slot_enhancement"))
	_enhancement_detail.text = "\n".join(lines)
	_enhance_button.disabled = not bool(data.get("is_eligible", false))


func _perform_enhancement() -> bool:
	if not EquipmentSlotScript.is_valid(_selected_slot):
		return false
	var result = _slot_enhancement_service.call("enhance", _selected_slot)
	if not _object_has_methods(
		result,
		["is_success", "is_gameplay_rejection", "is_technical_failure", "to_dictionary"],
	):
		_set_error("强化服务返回了无法识别的技术结果。")
		return false
	var data: Dictionary = result.call("to_dictionary")
	if bool(result.call("is_success")):
		_clear_error()
		_show_feedback(
			"强化已完成，将从下一场战斗开始生效。"
			if _is_active_battle()
			else "强化成功：%s 已提升至 +%d。" % [
				_slot_display_name(_selected_slot),
				int(data.get("level_after", -1)),
			],
			"operation",
		)
		_invalidate_render_cache()
		refresh_view()
		equipment_changed.emit()
		return true
	if bool(result.call("is_gameplay_rejection")):
		_show_feedback(
			"强化未执行：%s" % _enhancement_rejection_message(
				String(data.get("error", ""))
			),
			"operation",
		)
		refresh_view()
		return false
	var diagnostic := String(data.get("diagnostic", ""))
	_set_error(
		"强化事务发生技术故障，未按成功处理。%s"
		% (" 诊断：%s" % diagnostic if not diagnostic.is_empty() else "")
	)
	refresh_view()
	return false


func _refresh_auto_salvage() -> void:
	var unlock: Dictionary = _feature_unlock_resolver.call(
		"resolve", FEATURE_AUTO_SALVAGE, int(_character_state.get("global_layer"))
	)
	var unlocked := bool(unlock.get("is_unlocked", false))
	var enabled := bool(_auto_salvage_settings.call("is_safe_common_enabled"))
	var rare_enabled := bool(
		_auto_salvage_settings.call("is_rare_clear_downgrade_enabled")
	)
	_auto_toggle_refreshing = true
	_auto_salvage_toggle.set_pressed_no_signal(enabled)
	_rare_auto_salvage_toggle.set_pressed_no_signal(rare_enabled)
	_auto_toggle_refreshing = false
	_auto_salvage_toggle.disabled = not unlocked
	_rare_auto_salvage_toggle.disabled = not unlocked
	_auto_salvage_unlock_label.visible = not unlocked
	_auto_salvage_unlock_label.text = (
		"" if unlocked else "未解锁：%s" % _feature_requirement_text(FEATURE_AUTO_SALVAGE)
	)
	_refresh_auto_salvage_feedback()


func _sync_one_click_rarity_controls() -> void:
	if not is_node_ready():
		return
	_one_click_common_toggle.set_pressed_no_signal(
		is_one_click_rarity_selected(EquipmentRarityScript.COMMON)
	)
	_one_click_rare_toggle.set_pressed_no_signal(
		is_one_click_rarity_selected(EquipmentRarityScript.RARE)
	)
	_one_click_epic_toggle.set_pressed_no_signal(
		is_one_click_rarity_selected(EquipmentRarityScript.EPIC)
	)
	_one_click_legendary_toggle.set_pressed_no_signal(
		is_one_click_rarity_selected(EquipmentRarityScript.LEGENDARY)
	)


func _refresh_one_click_salvage_state(inventory_items: Array) -> void:
	_sync_one_click_rarity_controls()
	var has_selected_rarity := false
	var has_matching_item := false
	for rarity in EquipmentRarityScript.all_values():
		if is_one_click_rarity_selected(rarity):
			has_selected_rarity = true
			break
	if has_selected_rarity:
		for item in inventory_items:
			if is_one_click_rarity_selected(int(item.rarity)):
				has_matching_item = true
				break
	_one_click_salvage_button.disabled = not (
		has_selected_rarity and has_matching_item
	)


func _refresh_one_click_salvage_state_from_inventory() -> void:
	if not is_node_ready() or not _m6_configured:
		return
	var items_value: Variant = _inventory.call("get_items")
	_refresh_one_click_salvage_state(
		items_value if typeof(items_value) == TYPE_ARRAY else []
	)


func _perform_auto_salvage_setting_request(enabled: bool) -> bool:
	var result = _auto_salvage_service.call(
		"request_safe_common_enabled", enabled
	)
	if not _object_has_methods(
		result,
		["is_success", "is_gameplay_rejection", "is_technical_failure", "to_dictionary"],
	):
		_set_error("自动分解设置服务返回了无法识别的技术结果。")
		_refresh_auto_salvage()
		return false
	var data: Dictionary = result.call("to_dictionary")
	if bool(result.call("is_success")):
		_clear_error()
		var setting_feedback := (
			"安全自动分解普通装备已开启。"
			if bool(data.get("enabled_after", false))
			else "安全自动分解普通装备已关闭。"
		)
		_show_feedback(setting_feedback, "operation")
		_refresh_auto_salvage()
		if bool(data.get("enabled_before", false)) != bool(
			data.get("enabled_after", false)
		):
			gameplay_settings_changed.emit()
		return true
	if bool(result.call("is_gameplay_rejection")):
		_show_feedback(
			"自动分解设置未执行：%s" % (
				_feature_requirement_text(FEATURE_AUTO_SALVAGE)
				if String(data.get("error", "")) == "feature_locked"
				else "请求无效"
			),
			"operation",
		)
		_refresh_auto_salvage()
		return false
	var diagnostic := String(data.get("diagnostic", ""))
	_set_error(
		"自动分解设置发生技术故障，原设置未按成功处理。%s"
		% (" 诊断：%s" % diagnostic if not diagnostic.is_empty() else "")
	)
	_refresh_auto_salvage()
	return false


func _perform_rare_auto_salvage_setting_request(enabled: bool) -> bool:
	var result = _auto_salvage_service.call(
		"request_rare_clear_downgrade_enabled", enabled
	)
	if not _object_has_methods(
		result,
		["is_success", "is_gameplay_rejection", "is_technical_failure", "to_dictionary"],
	):
		_set_error("稀有降级自动分解设置返回了无效结果。")
		_refresh_auto_salvage()
		return false
	var data: Dictionary = result.call("to_dictionary")
	if bool(result.call("is_success")):
		_clear_error()
		_show_feedback(
			"稀有明显降级自动分解已开启。"
			if bool(data.get("enabled_after", false))
			else "稀有明显降级自动分解已关闭。",
			"operation",
		)
		_refresh_auto_salvage()
		if bool(data.get("enabled_before", false)) != bool(
			data.get("enabled_after", false)
		):
			gameplay_settings_changed.emit()
		return true
	if bool(result.call("is_gameplay_rejection")):
		_show_feedback("稀有自动分解设置未执行。", "operation")
		_refresh_auto_salvage()
		return false
	_set_error("稀有自动分解设置发生技术故障。")
	_refresh_auto_salvage()
	return false


func _refresh_auto_salvage_feedback() -> void:
	if not _object_has_methods(_auto_salvage_feedback_source, ["get_last_auto_salvage_feedback"]):
		_auto_salvage_feedback_text = ""
		_last_auto_salvage_feedback_signature = ""
		_clear_feedback_if_source("auto_salvage")
		return
	var feedback_value: Variant = _auto_salvage_feedback_source.call(
		"get_last_auto_salvage_feedback"
	)
	if typeof(feedback_value) != TYPE_DICTIONARY or (feedback_value as Dictionary).is_empty():
		_auto_salvage_feedback_text = ""
		_last_auto_salvage_feedback_signature = ""
		_clear_feedback_if_source("auto_salvage")
		return
	var feedback: Dictionary = feedback_value
	var feedback_signature := JSON.stringify(feedback)
	if feedback_signature == _last_auto_salvage_feedback_signature:
		return
	_last_auto_salvage_feedback_signature = feedback_signature
	var entries_value: Variant = feedback.get("entries", [])
	var salvaged_count := 0
	if typeof(entries_value) == TYPE_ARRAY:
		for entry_value in entries_value as Array:
			if typeof(entry_value) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = entry_value
			if String(entry.get("decision", "")) == "salvaged":
				salvaged_count += 1
	if salvaged_count <= 0:
		_auto_salvage_feedback_text = ""
		_clear_feedback_if_source("auto_salvage")
		return
	_auto_salvage_feedback_text = (
		"自动分解 %d 件，获得装备精华 × %d。" % [
			salvaged_count,
			int(feedback.get("total_essence", 0)),
		]
	)
	_show_feedback(_auto_salvage_feedback_text, "auto_salvage")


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
		_colored_equipment_identity(quality_name, template_name, quality),
		"槽位：%s　·　Item Lv.%d" % [slot_name, int(item.item_level)],
		"【主属性】",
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
	lines.append("【普通词条 / Build 属性】")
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
	lines.append("【保护状态】")
	lines.append("已锁定" if bool(item.locked) else "未锁定")
	var rule_id := String(item.legendary_rule_id)
	if not rule_id.is_empty():
		var rule: Dictionary = _affix_repository.call("get_legendary_rule", rule_id)
		var state := "已激活" if bool(
			_feature_unlock_resolver.call(
				"is_unlocked", "legendary_rule", int(_character_state.get("global_layer"))
			)
		) else "封印中"
		lines.append("【传奇规则】")
		lines.append("%s（%s）" % [String(rule.get("display_name_zh", rule_id)), state])
	return "\n".join(lines)


func _comparison_result_text(comparison: Dictionary) -> String:
	var lines: Array[String] = ["【当前装备 vs 候选】"]
	var current_power := int(comparison.get("current_battle_power", 0))
	var preview_power := int(comparison.get("preview_battle_power", 0))
	var power_delta := int(comparison.get("battle_power_delta", 0))
	lines.append(
		"当前配置战斗力 %d → %d（%s）"
		% [current_power, preview_power, _signed_integer(power_delta)]
	)
	lines.append("【最终属性变化】")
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
		lines.append("【构筑属性变化】")
		lines.append_array(changed_build_lines)
	return "\n".join(lines)


func _recommendation_result_text(evaluation, recommendation) -> String:
	var evaluation_data := _result_dictionary(evaluation)
	var recommendation_data := _result_dictionary(recommendation)
	var recommendation_valid := bool(
		recommendation_data.get("recommendation_valid", false)
	)
	var classification := String(recommendation_data.get("classification", ""))
	var classification_text := String(
		RECOMMENDATION_DISPLAY_NAMES.get(classification, "无法评估")
	)
	var lines: Array[String] = [
		"【推荐判断】",
		"分类：%s" % classification_text,
		"【核心变化】",
	]
	for metric in [
		{"label": "战斗力", "field": "battle_power_delta_percent"},
		{"label": "通用输出", "field": "output_delta_percent"},
		{"label": "生存", "field": "ehp_delta_percent"},
	]:
		lines.append(
			"%s：%s" % [
				metric["label"],
				_format_metric_delta(
					evaluation_data.get(metric["field"])
					if recommendation_valid
					else null
				),
			]
		)
	var reason_codes: Array = recommendation_data.get("reason_codes", [])
	var reason_lines: Array[String] = []
	for index in range(mini(4, reason_codes.size())):
		var reason_code := String(reason_codes[index])
		reason_lines.append(
			String(RECOMMENDATION_REASON_DISPLAY.get(reason_code, reason_code))
		)
	if not reason_lines.is_empty():
		lines.append("【主要理由】")
		for reason_text in reason_lines:
			lines.append("• %s" % reason_text)
	var rule_id := String(evaluation_data.get("legendary_rule_id", ""))
	if not rule_id.is_empty():
		lines.append("【传奇规则状态】")
		lines.append(
			"%s；%s"
			% [
				"已激活"
				if String(evaluation_data.get("legendary_rule_state", "")) == "active"
				else "封印中",
				"同名规则不叠加"
				if bool(evaluation_data.get("legendary_rule_duplicate", false))
				else "当前装配中无同名规则",
			]
		)
	return "\n".join(lines)


func _list_entry_text(item, instance_id: String) -> String:
	var recommendation := _result_dictionary(
		_recommendation_by_instance_id.get(instance_id)
	)
	var badge := "【无法评估】"
	if bool(recommendation.get("recommendation_valid", false)):
		badge = String(
			RECOMMENDATION_BADGES.get(
				String(recommendation.get("classification", "")),
				"【无法评估】",
			)
		)
	return "%s %s\nItem Lv.%d" % [
		badge,
		_compact_item_text(item),
		int(item.item_level),
	]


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


func _colored_equipment_identity(
	quality_name: String, template_name: String, quality: Dictionary
) -> String:
	var color_text := String(quality.get("display_color", "#FFFFFF"))
	return "[color=%s][%s] %s[/color]" % [color_text, quality_name, template_name]


func _apply_item_name_color(item_list: ItemList, item_index: int, item) -> void:
	var quality: Dictionary = _equipment_repository.call(
		"get_quality", int(item.rarity)
	)
	var color_text := String(quality.get("display_color", ""))
	if color_text.is_empty():
		return
	item_list.set_item_custom_fg_color(
		item_index, Color.from_string(color_text, Color.WHITE)
	)


func _feature_requirement_text(feature_id: String) -> String:
	var requirement: Dictionary = _feature_unlock_resolver.call(
		"get_requirement", feature_id
	)
	if requirement.is_empty():
		return "正式解锁条件不可用"
	return "%s第 %d 层（global_layer %d）" % [
		String(requirement.get("minimum_major_realm_display_name_zh", "未知境界")),
		int(requirement.get("minimum_minor_layer", 0)),
		int(requirement.get("minimum_global_layer", 0)),
	]


static func _salvage_rejection_message(error: String) -> String:
	match error:
		"item_locked":
			return "已锁定装备不能分解"
		"not_owned", "item_not_in_inventory":
			return "装备不属于当前背包"
		"equipped_item", "item_equipped":
			return "已装备物品不能直接分解"
		"duplicate_instance_id":
			return "批量选择中包含重复装备"
		"invalid_request", "empty_request":
			return "分解请求无效"
	return "装备当前不能分解"


static func _enhancement_rejection_message(error: String) -> String:
	match error:
		"feature_locked":
			return "槽位强化功能尚未解锁"
		"invalid_slot":
			return "槽位无效"
		"at_maximum":
			return "该槽位已达到强化上限"
		"insufficient_gold":
			return "金币不足"
		"insufficient_equipment_essence":
			return "装备精华不足"
	return "当前条件不满足"


func _slot_display_name(slot: int) -> String:
	var template = _equipment_repository.call("get_template_for_slot", slot)
	if template != null and not String(template.name).is_empty():
		return String(template.name)
	var slot_id := EquipmentSlotScript.to_id(slot)
	return slot_id if not slot_id.is_empty() else "未知槽位"


func _set_operation_hint_after_change() -> void:
	var session_state := _session_state()
	if String(session_state.get("phase", "")) == "battle":
		_pending_next_encounter_battle_serial = int(
			session_state.get("battle_serial", 0)
		)
		_show_feedback("已换装，将从下一场战斗开始生效。", "next_encounter")
		return
	_pending_next_encounter_battle_serial = NO_PENDING_BATTLE_SERIAL
	_clear_feedback()


func _refresh_operation_hint_lifecycle() -> void:
	if _pending_next_encounter_battle_serial == NO_PENDING_BATTLE_SERIAL:
		return
	var session_state := _session_state()
	if int(session_state.get("battle_serial", 0)) <= _pending_next_encounter_battle_serial:
		return
	_pending_next_encounter_battle_serial = NO_PENDING_BATTLE_SERIAL
	_clear_feedback_if_source("next_encounter")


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
	if not is_instance_valid(_feedback_label):
		return
	if not _last_error.is_empty():
		_show_feedback("装备系统错误：%s" % _last_error, "error", true)
	elif _feedback_source == "error":
		_clear_feedback()


func _show_feedback(message: String, source: String, is_error: bool = false) -> void:
	_feedback_revision += 1
	_feedback_source = source
	_feedback_label.text = message
	_feedback_label.tooltip_text = message
	_feedback_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.38, 0.38) if is_error else Color(0.35, 0.78, 1.0),
	)
	if source != "next_encounter" and is_inside_tree():
		var revision := _feedback_revision
		get_tree().create_timer(FEEDBACK_DURATION_SECONDS).timeout.connect(
			_expire_feedback.bind(revision)
		)


func _expire_feedback(revision: int) -> void:
	if revision == _feedback_revision:
		_clear_feedback()


func _clear_feedback_if_source(source: String) -> void:
	if _feedback_source == source:
		_clear_feedback()


func _clear_feedback() -> void:
	_feedback_revision += 1
	_feedback_source = ""
	_feedback_label.text = ""
	_feedback_label.tooltip_text = ""
	_feedback_label.add_theme_color_override("font_color", Color(0.35, 0.78, 1.0))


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
		and _object_has_methods(
			_affix_repository, ["is_valid", "get_affix", "get_legendary_rule"]
		)
		and bool(_affix_repository.call("is_valid"))
		and _object_has_methods(
			_comparison_service, ["is_valid", "preview", "get_last_error"]
		)
		and bool(_comparison_service.call("is_valid"))
		and _object_has_methods(_session_controller, ["get_state"])
	)


func _validate_m6_dependencies() -> bool:
	return (
		_object_has_methods(
			_salvage_service,
			["salvage_one", "salvage_batch"],
		)
		and _object_has_methods(
			_slot_enhancement_service,
			["evaluate", "enhance", "uses_runtime_dependencies"],
		)
		and bool(
			_slot_enhancement_service.call(
				"uses_runtime_dependencies",
				_equipment_repository,
				_feature_unlock_resolver,
				_character_state,
				_slot_enhancement_state,
				_resource_wallet,
			)
		)
		and _object_has_methods(
			_slot_enhancement_state,
			["is_valid", "levels_snapshot"],
		)
		and bool(_slot_enhancement_state.call("is_valid"))
		and _object_has_methods(
			_resource_wallet,
			["get_gold", "get_material", "to_dictionary"],
		)
		and _object_has_methods(
			_auto_salvage_settings,
			[
				"is_valid",
				"is_safe_common_enabled",
				"is_rare_clear_downgrade_enabled",
			],
		)
		and bool(_auto_salvage_settings.call("is_valid"))
		and _object_has_methods(
			_auto_salvage_service,
			[
				"request_safe_common_enabled",
				"request_rare_clear_downgrade_enabled",
			],
		)
		and _object_has_methods(
			_feature_unlock_resolver,
			["is_valid", "resolve", "get_requirement"],
		)
		and bool(_feature_unlock_resolver.call("is_valid"))
		and _object_has_property(_character_state, "global_layer")
	)


func _validate_m9_dependencies() -> bool:
	return (
		_object_has_methods(_evaluation_service, ["is_valid", "evaluate"])
		and bool(_evaluation_service.call("is_valid"))
		and _object_has_methods(
			_recommendation_classifier, ["is_valid", "classify"]
		)
		and bool(_recommendation_classifier.call("is_valid"))
	)


func _apply_m6_visibility() -> void:
	_salvage_one_button.visible = false
	_enhancement_detail.visible = _m6_configured
	_enhance_button.visible = _m6_configured
	_auto_salvage_toggle.get_parent().visible = _m6_configured
	_one_click_salvage_section.visible = _m6_configured


func _refresh_modal_size() -> void:
	if not is_instance_valid(_modal_body):
		return
	var available_size := get_viewport_rect().size - MODAL_VIEWPORT_PADDING
	_modal_body.custom_minimum_size = Vector2(
		clampf(
			available_size.x,
			MODAL_MINIMUM_SIZE.x,
			MODAL_MAXIMUM_SIZE.x,
		),
		clampf(
			available_size.y,
			MODAL_MINIMUM_SIZE.y,
			MODAL_MAXIMUM_SIZE.y,
		),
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


static func _format_metric_delta(value: Variant) -> String:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return "—"
	var ratio := float(value)
	if not is_finite(ratio):
		return "—"
	if absf(ratio) < 0.0000000005:
		ratio = 0.0
	return "%s%.1f%%" % ["+" if ratio > 0.0 else "", ratio * 100.0]


static func _result_dictionary(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return (value as Dictionary).duplicate(true)
	if _object_has_methods(value, ["to_dictionary"]):
		var data_value: Variant = value.call("to_dictionary")
		if typeof(data_value) == TYPE_DICTIONARY:
			return (data_value as Dictionary).duplicate(true)
	return {}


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


static func _object_has_property(value: Variant, property_name: String) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for property_data in value.get_property_list():
		if String(property_data.get("name", "")) == property_name:
			return true
	return false
