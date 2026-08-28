class_name CavePanel
extends PanelContainer

signal close_requested
signal gameplay_changed
signal operation_failed(message: String)

const MODAL_MINIMUM_SIZE := Vector2(960.0, 560.0)
const MODAL_MAXIMUM_SIZE := Vector2(1560.0, 900.0)
const MODAL_VIEWPORT_PADDING := Vector2(24.0, 24.0)
const PERMANENT_PILL_IDS := ["body_tempering_pill", "bone_forging_pill"]

@onready var _modal_body: PanelContainer = %CaveModalBody
@onready var _close_button: Button = %CloseButton
@onready var _feedback_label: Label = %CaveFeedbackLabel
@onready var _tabs: TabContainer = %CaveTabs
@onready var _cultivation_overview: Label = %CultivationOverviewLabel
@onready var _online_settlement_progress_bar: ProgressBar = (
	%OnlineSettlementProgressBar
)
@onready var _online_settlement_progress_label: Label = (
	%OnlineSettlementProgressLabel
)
@onready var _path_option: OptionButton = %PathOption
@onready var _apply_path_button: Button = %ApplyPathButton
@onready var _array_status: Label = %ArrayStatusLabel
@onready var _upgrade_array_button: Button = %UpgradeArrayButton
@onready var _realm_cap_label: Label = %RealmCapLabel
@onready var _study_option: OptionButton = %StudyOption
@onready var _apply_study_button: Button = %ApplyStudyButton
@onready var _technique_list: ItemList = %TechniqueList
@onready var _root_summary: Label = %RootSummaryLabel
@onready var _root_rows: VBoxContainer = %RootRows
@onready var _reset_roots_button: Button = %ResetRootsButton
@onready var _inheritance_rows: VBoxContainer = %InheritanceRows
@onready var _plot_rows: VBoxContainer = %PlotRows
@onready var _herb_inventory: Label = %HerbInventoryLabel
@onready var _recipe_rows: VBoxContainer = %RecipeRows
@onready var _pill_rows: VBoxContainer = %PillRows
@onready var _crop_confirmation: ConfirmationDialog = %CropDiscardConfirmationDialog

var _character_state
var _cultivation_state
var _wallet
var _rules
var _gameplay_service
var _alchemy_service
var _feature_unlock_resolver
var _cultivation_config: Dictionary = {}
var _alchemy_config: Dictionary = {}
var _resources_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _resource_names: Dictionary = {}
var _configured := false
var _pending_crop_change: Dictionary = {}
var _root_row_data: Array[Dictionary] = []
var _inheritance_row_data: Array[Dictionary] = []
var _plot_row_data: Array[Dictionary] = []
var _recipe_row_data: Array[Dictionary] = []
var _pill_row_data: Array[Dictionary] = []


func configure(dependencies: Dictionary) -> bool:
	_character_state = dependencies.get("character_state")
	_cultivation_state = dependencies.get("cultivation_state")
	_wallet = dependencies.get("resource_wallet")
	_rules = dependencies.get("cultivation_rules")
	_gameplay_service = dependencies.get("cultivation_gameplay_service")
	_alchemy_service = dependencies.get("alchemy_service")
	_feature_unlock_resolver = dependencies.get("feature_unlock_resolver")
	_cultivation_config = _dictionary_copy(dependencies.get("cultivation_config"))
	_alchemy_config = _dictionary_copy(dependencies.get("alchemy_config"))
	_resources_config = _dictionary_copy(dependencies.get("resources_config"))
	_progression_config = _dictionary_copy(dependencies.get("progression_config"))
	_configured = _validate_dependencies()
	if _configured:
		_index_resource_names()
	if is_node_ready():
		_rebuild_controls()
		refresh_view()
	return _configured


func _ready() -> void:
	_close_button.pressed.connect(close_panel)
	_apply_path_button.pressed.connect(_on_apply_path_pressed)
	_apply_study_button.pressed.connect(_on_apply_study_pressed)
	_upgrade_array_button.pressed.connect(request_upgrade_array)
	_reset_roots_button.pressed.connect(request_reset_roots)
	_crop_confirmation.confirmed.connect(_on_crop_discard_confirmed)
	_crop_confirmation.canceled.connect(_clear_pending_crop_change)
	get_viewport().size_changed.connect(_refresh_modal_size)
	resized.connect(_refresh_modal_size)
	_refresh_modal_size()
	_rebuild_controls()
	refresh_view()


func is_configured() -> bool:
	return _configured


func open_panel() -> bool:
	if not _configured:
		_set_feedback("洞府依赖尚未就绪。", true)
		return false
	visible = true
	refresh_view()
	return true


func close_panel() -> void:
	visible = false
	_clear_pending_crop_change()
	close_requested.emit()


func select_tab(tab_index: int) -> bool:
	if tab_index < 0 or tab_index >= _tabs.get_tab_count():
		return false
	_tabs.current_tab = tab_index
	return true


func get_tab_count() -> int:
	return _tabs.get_tab_count()


func get_control_counts() -> Dictionary:
	return {
		"techniques": _technique_list.item_count,
		"roots": _root_row_data.size(),
		"inheritance_slots": _inheritance_row_data.size(),
		"plots": _plot_row_data.size(),
		"recipes": _recipe_row_data.size(),
		"pills": _pill_row_data.size(),
	}


func get_overview_text() -> String:
	return _cultivation_overview.text


func get_feedback_text() -> String:
	return _feedback_label.text


func set_online_settlement_progress(
	elapsed_seconds: float, interval_seconds: float
) -> void:
	if (
		not is_finite(elapsed_seconds)
		or not is_finite(interval_seconds)
		or interval_seconds <= 0.0
	):
		return
	var displayed_elapsed := clampf(elapsed_seconds, 0.0, interval_seconds)
	_online_settlement_progress_bar.max_value = interval_seconds
	_online_settlement_progress_bar.value = displayed_elapsed
	_online_settlement_progress_label.text = "下次结算：%.1f / %.1f 秒" % [
		displayed_elapsed,
		interval_seconds,
	]


func set_runtime_error(message: String) -> void:
	if not message.is_empty():
		_set_feedback("运行错误：%s" % message, true)


func refresh_view() -> void:
	if not is_node_ready():
		return
	if not _configured:
		_disable_actions(true)
		_cultivation_overview.text = "洞府暂不可用。"
		return
	var cultivation: Dictionary = _cultivation_state.call("to_dictionary")
	_disable_actions(false)
	var global_layer := int(_character_state.get("global_layer"))
	var major_realm_id := String(_character_state.get("major_realm"))
	var path_id := String(cultivation.get("selected_path_id", ""))
	var study_id := String(cultivation.get("selected_study_technique_id", ""))
	var path: Dictionary = _rules.call("get_path", path_id)
	var study: Dictionary = _rules.call("get_technique", study_id)
	var cultivation_rate := float(_rules.call("cultivation_per_minute", cultivation))
	var insight_rate := float(_rules.call("insight_per_minute", cultivation))
	_cultivation_overview.text = (
		"方向：%s　每10秒收益：修为 +%.2f／参悟 +%.2f　参悟功法：%s"
		% [
			String(path.get("display_name_zh", path_id)),
			cultivation_rate / 6.0,
			insight_rate / 6.0,
			String(study.get("display_name_zh", study_id)),
		]
	)
	_select_option_by_metadata(_path_option, path_id)
	_select_option_by_metadata(_study_option, study_id)
	_refresh_array(cultivation, major_realm_id, global_layer)
	_refresh_techniques(cultivation, global_layer)
	_refresh_roots(cultivation, global_layer)
	_refresh_inheritance(cultivation)
	_refresh_garden(cultivation)
	_refresh_recipes(cultivation)
	_refresh_pills(cultivation, major_realm_id)


func request_select_path(path_id: String) -> Dictionary:
	return _handle_action(
		_gameplay_service.call("request_select_path", path_id),
		"修炼方向已切换。"
	)


func request_select_study_technique(technique_id: String) -> Dictionary:
	return _handle_action(
		_gameplay_service.call("request_select_study_technique", technique_id),
		"参悟目标已切换。"
	)


func request_upgrade_array() -> Dictionary:
	return _handle_action(
		_gameplay_service.call("request_upgrade_array"),
		"聚灵阵升级成功。"
	)


func request_allocate_root(root_id: String) -> Dictionary:
	return _handle_action(
		_gameplay_service.call("request_allocate_root", root_id, 1),
		"灵根分配成功。"
	)


func request_reset_roots() -> Dictionary:
	return _handle_action(
		_gameplay_service.call("request_reset_roots"),
		"灵根已重置，失去资格的传承功法已自动卸下。"
	)


func request_equip_inheritance(slot_index: int, technique_id: String) -> Dictionary:
	return _handle_action(
		_gameplay_service.call(
			"request_equip_inheritance", slot_index, technique_id
		),
		"传承功法已装配。"
	)


func request_unequip_inheritance(slot_index: int) -> Dictionary:
	return _handle_action(
		_gameplay_service.call("request_unequip_inheritance", slot_index),
		"传承功法已卸下。"
	)


func request_select_crop(
	plot_index: int, crop_id: String, confirm_discard_progress: bool = false
) -> Dictionary:
	var result: Dictionary = _dictionary_copy(
		_alchemy_service.call(
			"request_select_crop", plot_index, crop_id, confirm_discard_progress
		)
	)
	if (
		not bool(result.get("success", false))
		and String(result.get("error", ""))
		== "crop_progress_discard_confirmation_required"
		and not confirm_discard_progress
	):
		_pending_crop_change = {"plot_index": plot_index, "crop_id": crop_id}
		_crop_confirmation.popup_centered()
		_set_feedback("需要确认后才能丢弃当前生长进度。", false)
		return result
	return _handle_action(result, "地块作物已更新。")


func request_craft(recipe_id: String) -> Dictionary:
	return _handle_action(
		_alchemy_service.call("request_craft", recipe_id), "炼制成功。"
	)


func request_consume_pill(pill_id: String) -> Dictionary:
	return _handle_action(
		_alchemy_service.call("request_consume_pill", pill_id), "丹药使用成功。"
	)


func _rebuild_controls() -> void:
	if not is_node_ready():
		return
	_clear_container(_root_rows)
	_clear_container(_inheritance_rows)
	_clear_container(_plot_rows)
	_clear_container(_recipe_rows)
	_clear_container(_pill_rows)
	_root_row_data.clear()
	_inheritance_row_data.clear()
	_plot_row_data.clear()
	_recipe_row_data.clear()
	_pill_row_data.clear()
	_path_option.clear()
	_study_option.clear()
	_technique_list.clear()
	if not _configured:
		return
	for path_id_value in _rules.call("path_ids") as Array:
		var path_id := String(path_id_value)
		var path: Dictionary = _rules.call("get_path", path_id)
		_add_option(_path_option, String(path.get("display_name_zh", path_id)), path_id)
	for technique_id_value in _rules.call("technique_ids") as Array:
		var technique_id := String(technique_id_value)
		var technique: Dictionary = _rules.call("get_technique", technique_id)
		_add_option(
			_study_option,
			String(technique.get("display_name_zh", technique_id)),
			technique_id
		)
	_build_root_rows()
	_build_inheritance_rows()
	_build_plot_rows()
	_build_recipe_rows()
	_build_pill_rows()


func _build_root_rows() -> void:
	for root_id_value in _rules.call("root_ids") as Array:
		var root_id := String(root_id_value)
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var button := Button.new()
		button.text = "+1"
		button.custom_minimum_size = Vector2(100.0, 36.0)
		button.pressed.connect(request_allocate_root.bind(root_id))
		row.add_child(label)
		row.add_child(button)
		_root_rows.add_child(row)
		_root_row_data.append({"root_id": root_id, "label": label, "button": button})


func _build_inheritance_rows() -> void:
	for slot_index in range(2):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.text = "槽位 %d" % (slot_index + 1)
		label.custom_minimum_size = Vector2(80.0, 0.0)
		var option := OptionButton.new()
		option.custom_minimum_size = Vector2(300.0, 38.0)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for technique_id_value in _rules.call("inheritance_technique_ids") as Array:
			var technique_id := String(technique_id_value)
			var technique: Dictionary = _rules.call("get_technique", technique_id)
			_add_option(
				option,
				String(technique.get("display_name_zh", technique_id)),
				technique_id
			)
		var equip_button := Button.new()
		equip_button.text = "装配"
		equip_button.custom_minimum_size = Vector2(100.0, 38.0)
		equip_button.pressed.connect(_on_equip_inheritance_pressed.bind(slot_index))
		var unequip_button := Button.new()
		unequip_button.text = "卸下"
		unequip_button.custom_minimum_size = Vector2(100.0, 38.0)
		unequip_button.pressed.connect(request_unequip_inheritance.bind(slot_index))
		row.add_child(label)
		row.add_child(option)
		row.add_child(equip_button)
		row.add_child(unequip_button)
		_inheritance_rows.add_child(row)
		_inheritance_row_data.append({
			"slot_index": slot_index,
			"label": label,
			"option": option,
			"equip_button": equip_button,
			"unequip_button": unequip_button,
		})


func _build_plot_rows() -> void:
	for plot_index in range(3):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var option := OptionButton.new()
		option.custom_minimum_size = Vector2(220.0, 38.0)
		for crop_id_value in _rules.call("crop_ids") as Array:
			var crop_id := String(crop_id_value)
			var crop: Dictionary = _rules.call("get_crop", crop_id)
			_add_option(option, String(crop.get("display_name_zh", crop_id)), crop_id)
		var button := Button.new()
		button.text = "种植／更换"
		button.custom_minimum_size = Vector2(140.0, 38.0)
		button.pressed.connect(_on_select_crop_pressed.bind(plot_index))
		row.add_child(label)
		row.add_child(option)
		row.add_child(button)
		_plot_rows.add_child(row)
		_plot_row_data.append({
			"plot_index": plot_index,
			"label": label,
			"option": option,
			"button": button,
		})


func _build_recipe_rows() -> void:
	for recipe_id_value in _rules.call("recipe_ids") as Array:
		var recipe_id := String(recipe_id_value)
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var button := Button.new()
		button.text = "炼制"
		button.custom_minimum_size = Vector2(110.0, 38.0)
		button.pressed.connect(request_craft.bind(recipe_id))
		row.add_child(label)
		row.add_child(button)
		_recipe_rows.add_child(row)
		_recipe_row_data.append({"recipe_id": recipe_id, "label": label, "button": button})


func _build_pill_rows() -> void:
	for pill_id_value in _rules.call("pill_ids") as Array:
		var pill_id := String(pill_id_value)
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var button := Button.new()
		button.text = "使用"
		button.custom_minimum_size = Vector2(110.0, 38.0)
		button.pressed.connect(request_consume_pill.bind(pill_id))
		row.add_child(label)
		row.add_child(button)
		_pill_rows.add_child(row)
		_pill_row_data.append({"pill_id": pill_id, "label": label, "button": button})


func _refresh_array(cultivation: Dictionary, major_realm_id: String, global_layer: int) -> void:
	var level := int(cultivation.get("spirit_gathering_array_level", 0))
	var cap := int(_rules.call("array_level_cap", major_realm_id))
	var cost := int(_rules.call("array_upgrade_gold_cost", level))
	var multiplier := float(_rules.call("array_speed_multiplier", level))
	_array_status.text = (
		"聚灵阵：%d / %d　速度 ×%.2f　下级消耗 %d Gold（持有 %d）"
		% [level, cap, multiplier, cost, int(_wallet.call("get_gold"))]
	)
	_upgrade_array_button.disabled = level >= cap
	_realm_cap_label.text = (
		"当前境界：%s　全局层数：%d　功法等级上限：%d　聚灵阵上限：%d"
		% [_realm_name(major_realm_id), global_layer, global_layer, cap]
	)


func _refresh_techniques(cultivation: Dictionary, global_layer: int) -> void:
	_technique_list.clear()
	var techniques: Dictionary = cultivation.get("techniques", {})
	var selected_id := String(cultivation.get("selected_study_technique_id", ""))
	var equipped: Array = cultivation.get("equipped_inheritance_technique_ids", [])
	for item_index in range(_study_option.item_count):
		var option_id := String(_study_option.get_item_metadata(item_index))
		_study_option.set_item_disabled(
			item_index,
			not bool(_rules.call("is_technique_qualified", cultivation, option_id))
		)
	for technique_id_value in _rules.call("technique_ids") as Array:
		var technique_id := String(technique_id_value)
		var definition: Dictionary = _rules.call("get_technique", technique_id)
		var state: Dictionary = techniques.get(technique_id, {})
		var level := int(state.get("level", 0))
		var insight := int(state.get("insight", 0))
		var requirement := int(_rules.call("insight_requirement", level + 1))
		var flags: Array[String] = []
		if technique_id == selected_id:
			flags.append("参悟中")
		if technique_id in equipped:
			flags.append("已装配")
		if not bool(_rules.call("is_technique_qualified", cultivation, technique_id)):
			flags.append("灵根未达标")
		if level >= global_layer:
			flags.append("境界上限")
		var suffix := "" if flags.is_empty() else "　[%s]" % "／".join(flags)
		_technique_list.add_item(
			"%s　Lv.%d　参悟 %d / %d%s"
			% [
				String(definition.get("display_name_zh", technique_id)),
				level,
				insight,
				requirement,
				suffix,
			]
		)


func _refresh_roots(cultivation: Dictionary, global_layer: int) -> void:
	var available := int(_rules.call("available_root_points", cultivation, global_layer))
	var reset_cost := int(_rules.call("root_reset_gold_cost", global_layer))
	_root_summary.text = "五行灵根　可分配点数：%d" % available
	_reset_roots_button.text = "重置灵根（%d Gold）" % reset_cost
	for data in _root_row_data:
		var root_id := String(data["root_id"])
		var root_config := _root_config(root_id)
		var allocation := int(
			(cultivation.get("spiritual_root_allocations", {}) as Dictionary).get(root_id, 0)
		)
		var effective := int(_rules.call("effective_root_level", cultivation, root_id))
		(data["label"] as Label).text = "%s：有效等级 %d（额外 +%d）" % [
			String(root_config.get("display_name_zh", root_id)), effective, allocation
		]
		(data["button"] as Button).disabled = available <= 0


func _refresh_inheritance(cultivation: Dictionary) -> void:
	var equipped: Array = cultivation.get("equipped_inheritance_technique_ids", [])
	var techniques: Dictionary = cultivation.get("techniques", {})
	for data in _inheritance_row_data:
		var slot_index := int(data["slot_index"])
		var option := data["option"] as OptionButton
		var current_id := ""
		if slot_index < equipped.size() and equipped[slot_index] != null:
			current_id = String(equipped[slot_index])
		for item_index in range(option.item_count):
			var technique_id := String(option.get_item_metadata(item_index))
			var learned := int(
				(techniques.get(technique_id, {}) as Dictionary).get("level", 0)
			) > 0
			var qualified := bool(
				_rules.call("is_technique_qualified", cultivation, technique_id)
			)
			option.set_item_disabled(item_index, not learned or not qualified)
		if not current_id.is_empty():
			_select_option_by_metadata(option, current_id)
		var current_definition: Dictionary = _rules.call("get_technique", current_id)
		(data["label"] as Label).text = (
			"槽位 %d：%s"
			% [
				slot_index + 1,
				"空" if current_id.is_empty() else String(
					current_definition.get("display_name_zh", current_id)
				),
			]
		)
		(data["unequip_button"] as Button).disabled = current_id.is_empty()


func _refresh_garden(cultivation: Dictionary) -> void:
	var plots: Array = cultivation.get("garden_plots", [])
	for data in _plot_row_data:
		var plot_index := int(data["plot_index"])
		var unlocked := bool(_alchemy_service.call("is_plot_unlocked", plot_index))
		var plot: Dictionary = plots[plot_index] if plot_index < plots.size() else {}
		var crop_value: Variant = plot.get("crop_id")
		var crop_id := "" if crop_value == null else String(crop_value)
		var crop: Dictionary = _rules.call("get_crop", crop_id)
		var progress := float(plot.get("progress_seconds", 0.0))
		var cycle := float(crop.get("base_cycle_seconds", 0.0))
		var percent := 0.0 if cycle <= 0.0 else progress / cycle * 100.0
		var unlock_text := _plot_unlock_text(plot_index)
		(data["label"] as Label).text = (
			"地块 %d：未解锁（%s）" % [plot_index + 1, unlock_text]
			if not unlocked
			else "地块 %d：%s　%.1f%%（%.0f / %.0f 秒）" % [
				plot_index + 1,
				"空闲" if crop_id.is_empty() else String(crop.get("display_name_zh", crop_id)),
				percent,
				progress,
				cycle,
			]
		)
		(data["option"] as OptionButton).disabled = not unlocked
		(data["button"] as Button).disabled = not unlocked
		if not crop_id.is_empty():
			_select_option_by_metadata(data["option"] as OptionButton, crop_id)
	var herb_lines: Array[String] = []
	for crop_id_value in _rules.call("crop_ids") as Array:
		var crop_id := String(crop_id_value)
		var crop: Dictionary = _rules.call("get_crop", crop_id)
		var resource_id := String(crop.get("yield_resource_id", crop_id))
		herb_lines.append("%s ×%d" % [
			_resource_name(resource_id), int(_wallet.call("get_material", resource_id))
		])
	_herb_inventory.text = "药材：%s" % "　".join(herb_lines)


func _refresh_recipes(cultivation: Dictionary) -> void:
	for data in _recipe_row_data:
		var recipe_id := String(data["recipe_id"])
		var recipe: Dictionary = _rules.call("get_recipe", recipe_id)
		var ingredient_lines: Array[String] = []
		for ingredient_value in recipe.get("ingredients", []) as Array:
			var ingredient: Dictionary = ingredient_value
			var resource_id := String(ingredient.get("resource_id", ""))
			ingredient_lines.append("%s %d/%d" % [
				_resource_name(resource_id),
				int(_wallet.call("get_material", resource_id)),
				int(ingredient.get("amount", 0)),
			])
		var gate := "无灵根要求"
		var root_value: Variant = recipe.get("required_root_id")
		if root_value != null:
			var root_id := String(root_value)
			gate = "%s有效等级 ≥ %d（当前 %d）" % [
				String(_root_config(root_id).get("display_name_zh", root_id)),
				int(recipe.get("required_effective_root_level", 0)),
				int(_rules.call("effective_root_level", cultivation, root_id)),
			]
		(data["label"] as Label).text = "%s：%s → %s ×%d；%s" % [
			String(recipe.get("display_name_zh", recipe_id)),
			" + ".join(ingredient_lines),
			_resource_name(String(recipe.get("output_resource_id", ""))),
			int(recipe.get("output_amount", 0)),
			gate,
		]


func _refresh_pills(cultivation: Dictionary, major_realm_id: String) -> void:
	var consumed_counts: Dictionary = cultivation.get("pill_consumed_counts", {})
	for data in _pill_row_data:
		var pill_id := String(data["pill_id"])
		var pill: Dictionary = _rules.call("get_pill", pill_id)
		var count := int(_wallet.call("get_material", pill_id))
		var detail := _pill_effect_text(pill)
		if pill_id in PERMANENT_PILL_IDS:
			detail += "；永久服用 %d / %d" % [
				int(consumed_counts.get(pill_id, 0)),
				int(_rules.call("permanent_pill_cap", pill_id, major_realm_id)),
			]
		(data["label"] as Label).text = "%s ×%d：%s" % [
			String(pill.get("display_name_zh", pill_id)), count, detail
		]
		(data["button"] as Button).disabled = count <= 0


func _on_apply_path_pressed() -> void:
	var path_id := _selected_option_metadata(_path_option)
	if not path_id.is_empty():
		request_select_path(path_id)


func _on_apply_study_pressed() -> void:
	var technique_id := _selected_option_metadata(_study_option)
	if not technique_id.is_empty():
		request_select_study_technique(technique_id)


func _on_equip_inheritance_pressed(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _inheritance_row_data.size():
		return
	var technique_id := _selected_option_metadata(
		_inheritance_row_data[slot_index]["option"] as OptionButton
	)
	if not technique_id.is_empty():
		request_equip_inheritance(slot_index, technique_id)


func _on_select_crop_pressed(plot_index: int) -> void:
	if plot_index < 0 or plot_index >= _plot_row_data.size():
		return
	var crop_id := _selected_option_metadata(
		_plot_row_data[plot_index]["option"] as OptionButton
	)
	if not crop_id.is_empty():
		request_select_crop(plot_index, crop_id)


func _on_crop_discard_confirmed() -> void:
	if _pending_crop_change.is_empty():
		return
	var pending := _pending_crop_change.duplicate(true)
	_clear_pending_crop_change()
	request_select_crop(
		int(pending.get("plot_index", -1)),
		String(pending.get("crop_id", "")),
		true
	)


func _clear_pending_crop_change() -> void:
	_pending_crop_change.clear()


func _handle_action(result_value: Variant, success_message: String) -> Dictionary:
	var result := _dictionary_copy(result_value)
	if result.is_empty():
		result = {
			"success": false,
			"changed": false,
			"status": "technical_failure",
			"error": "invalid_service_result",
		}
	if bool(result.get("success", false)):
		_set_feedback(
			success_message if bool(result.get("changed", false)) else "状态未发生变化。",
			false
		)
		if bool(result.get("changed", false)):
			gameplay_changed.emit()
	else:
		var error := String(result.get("error", "unknown_error"))
		_set_feedback(_gameplay_error_text(error), true)
		if String(result.get("status", "")) == "technical_failure":
			operation_failed.emit("Cave action failed: %s" % error)
	refresh_view()
	return result


func _set_feedback(message: String, is_error: bool) -> void:
	_feedback_label.text = message
	_feedback_label.modulate = Color(1.0, 0.45, 0.42) if is_error else Color.WHITE


func _disable_actions(disabled: bool) -> void:
	_apply_path_button.disabled = disabled
	_apply_study_button.disabled = disabled
	_upgrade_array_button.disabled = disabled
	_reset_roots_button.disabled = disabled


func _refresh_modal_size() -> void:
	if not is_node_ready():
		return
	var container_size := size
	if container_size.x <= 0.0 or container_size.y <= 0.0:
		container_size = Vector2(get_viewport_rect().size)
	var available := container_size - MODAL_VIEWPORT_PADDING
	_modal_body.custom_minimum_size = Vector2(
		clampf(available.x, MODAL_MINIMUM_SIZE.x, MODAL_MAXIMUM_SIZE.x),
		clampf(available.y, MODAL_MINIMUM_SIZE.y, MODAL_MAXIMUM_SIZE.y)
	)


func _plot_unlock_text(plot_index: int) -> String:
	var plot: Dictionary = _rules.call("get_plot", plot_index)
	var feature_value: Variant = plot.get("unlock_feature_id")
	if feature_value == null:
		return "已解锁"
	var requirement: Dictionary = _feature_unlock_resolver.call(
		"get_requirement", String(feature_value)
	)
	if requirement.is_empty():
		return String(feature_value)
	return "%s %d 层" % [
		String(requirement.get("minimum_major_realm_display_name_zh", "")),
		int(requirement.get("minimum_minor_layer", 0)),
	]


func _pill_effect_text(pill: Dictionary) -> String:
	match String(pill.get("effect_type", "")):
		"cultivation_instant":
			return "立即增加修为（随全局层数成长）"
		"insight_instant":
			return "当前参悟功法 +%d 参悟" % int(pill.get("amount", 0))
		"hp_percent_per_consumption":
			return "永久生命 +%.2f%%" % (float(pill.get("value_per_consumption", 0.0)) * 100.0)
		"defense_percent_per_consumption":
			return "永久防御 +%.2f%%" % (float(pill.get("value_per_consumption", 0.0)) * 100.0)
		_:
			return "未知效果"


func _gameplay_error_text(error: String) -> String:
	var messages := {
		"unknown_path": "修炼方向无效。",
		"unknown_technique": "功法无效。",
		"root_requirement_not_met": "灵根有效等级未达到要求。",
		"array_realm_cap_reached": "聚灵阵已达到当前大境界上限。",
		"wallet_preflight_failed": "Gold 或材料不足，操作未发生。",
		"invalid_root_allocation": "灵根分配请求无效。",
		"insufficient_root_points": "没有可分配的灵根点数。",
		"active_battle": "灵根重置只能在非战斗安全边界执行。",
		"invalid_inheritance_slot": "传承功法槽位无效。",
		"invalid_inheritance_technique": "传承功法无效。",
		"technique_not_learned": "该传承功法尚未学会。",
		"duplicate_inheritance_technique": "两个槽位不能装配同一本传承功法。",
		"garden_plot_locked": "该药园地块尚未解锁。",
		"unknown_crop": "作物无效。",
		"unknown_recipe": "丹方无效。",
		"unknown_pill": "丹药无效。",
		"insufficient_pill": "没有可用的该种丹药。",
		"selected_study_not_qualified": "当前参悟目标已失去灵根资格。",
		"insight_bank_capacity_exceeded": "当前功法无法完整接收丹药参悟，丹药未消耗。",
		"permanent_pill_cap_reached": "该永久丹已达到当前累计上限。",
		"numeric_overflow": "数值将超出合法范围，操作未发生。",
	}
	return String(messages.get(error, "操作失败：%s" % error))


func _index_resource_names() -> void:
	_resource_names.clear()
	for resource_value in _resources_config.get("resources", []) as Array:
		if typeof(resource_value) != TYPE_DICTIONARY:
			continue
		var resource: Dictionary = resource_value
		var resource_id := String(resource.get("id", ""))
		_resource_names[resource_id] = String(
			resource.get("display_name_zh", resource_id)
		)


func _resource_name(resource_id: String) -> String:
	return String(_resource_names.get(resource_id, resource_id))


func _root_config(root_id: String) -> Dictionary:
	var spiritual_roots: Dictionary = _cultivation_config.get("spiritual_roots", {})
	for root_value in spiritual_roots.get("roots", []) as Array:
		if typeof(root_value) == TYPE_DICTIONARY and String(
			(root_value as Dictionary).get("id", "")
		) == root_id:
			return (root_value as Dictionary).duplicate(true)
	return {}


func _realm_name(realm_id: String) -> String:
	for realm_value in _progression_config.get("major_realms", []) as Array:
		if typeof(realm_value) == TYPE_DICTIONARY and String(
			(realm_value as Dictionary).get("id", "")
		) == realm_id:
			return String(
				(realm_value as Dictionary).get("display_name_zh", realm_id)
			)
	return realm_id


func _add_option(option: OptionButton, display_name: String, metadata: String) -> void:
	var index := option.item_count
	option.add_item(display_name)
	option.set_item_metadata(index, metadata)


func _selected_option_metadata(option: OptionButton) -> String:
	if option.selected < 0 or option.selected >= option.item_count:
		return ""
	return String(option.get_item_metadata(option.selected))


func _select_option_by_metadata(option: OptionButton, expected: String) -> void:
	for index in range(option.item_count):
		if String(option.get_item_metadata(index)) == expected:
			option.select(index)
			return


func _clear_container(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _validate_dependencies() -> bool:
	return (
		_object_has_methods(_character_state, ["to_dictionary"])
		and _object_has_methods(_cultivation_state, ["is_valid", "to_dictionary"])
		and bool(_cultivation_state.call("is_valid"))
		and _object_has_methods(_wallet, ["get_gold", "get_material"])
		and _object_has_methods(
			_rules,
			[
				"is_valid", "get_path", "get_technique", "get_crop", "get_plot",
				"get_recipe", "get_pill", "path_ids", "technique_ids",
				"inheritance_technique_ids", "root_ids", "crop_ids", "recipe_ids",
				"pill_ids", "effective_root_level", "available_root_points",
				"is_technique_qualified", "insight_requirement", "array_speed_multiplier",
				"array_level_cap", "array_upgrade_gold_cost", "root_reset_gold_cost",
				"cultivation_per_minute", "insight_per_minute", "permanent_pill_cap",
			]
		)
		and bool(_rules.call("is_valid"))
		and _object_has_methods(
			_gameplay_service,
			[
				"is_valid", "request_select_path", "request_select_study_technique",
				"request_upgrade_array", "request_allocate_root", "request_reset_roots",
				"request_equip_inheritance", "request_unequip_inheritance",
			]
		)
		and bool(_gameplay_service.call("is_valid"))
		and _object_has_methods(
			_alchemy_service,
			["is_valid", "is_plot_unlocked", "request_select_crop", "request_craft", "request_consume_pill"]
		)
		and bool(_alchemy_service.call("is_valid"))
		and _object_has_methods(_feature_unlock_resolver, ["get_requirement"])
		and not _cultivation_config.is_empty()
		and not _alchemy_config.is_empty()
		and not _resources_config.is_empty()
		and not _progression_config.is_empty()
	)


static func _dictionary_copy(value: Variant) -> Dictionary:
	return (value as Dictionary).duplicate(true) if typeof(value) == TYPE_DICTIONARY else {}


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(StringName(method_name)):
			return false
	return true
