class_name DebugPanelController
extends PanelContainer

signal close_requested
signal live_progression_changed

const BatchSimulationServiceScript = preload(
	"res://scripts/debug/batch_simulation_service.gd"
)
const DebugCharacterBuilderScript = preload(
	"res://scripts/debug/debug_character_builder.gd"
)
const DebugEquipmentServiceScript = preload(
	"res://scripts/debug/debug_equipment_service.gd"
)
const DebugProgressionServiceScript = preload(
	"res://scripts/debug/debug_progression_service.gd"
)
const DebugCultivationServiceScript = preload(
	"res://scripts/debug/debug_cultivation_service.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const DEFAULT_DEBUG_SESSION_SEED := 12345

@onready var _close_button: Button = %CloseButton
@onready var _level_spin: SpinBox = %LevelSpin
@onready var _global_layer_spin: SpinBox = %GlobalLayerSpin
@onready var _derived_realm_value: Label = %DerivedRealmValue
@onready var _profession_option: OptionButton = %DebugProfessionOption
@onready var _profession_level_spin: SpinBox = %ProfessionLevelSpin
@onready var _current_exp_value: Label = %CurrentExpValue
@onready var _exp_amount_spin: SpinBox = %ExpAmountSpin
@onready var _add_exp_button: Button = %AddExpButton
@onready var _cultivation_value: Label = %CultivationValue
@onready var _cultivation_amount_spin: SpinBox = %CultivationAmountSpin
@onready var _add_cultivation_button: Button = %AddCultivationButton
@onready var _rebuild_button: Button = %RebuildCharacterButton
@onready var _live_current_exp_spin: SpinBox = %LiveCurrentExpSpin
@onready var _live_cultivation_spin: SpinBox = %LiveCultivationSpin
@onready var _set_level_maximum_button: Button = %SetLevelMaximumButton
@onready var _live_m5_state_value: Label = %LiveM5StateValue
@onready var _m5_materials_grid: GridContainer = %M5MaterialsGrid
@onready var _apply_live_m5_button: Button = %ApplyLiveM5Button
@onready var _stage_spin: SpinBox = %DebugStageSpin
@onready var _set_stage_button: Button = %SetStageButton
@onready var _seed_edit: LineEdit = %SessionSeedEdit
@onready var _set_seed_button: Button = %SetSeedButton
@onready var _final_stats_text: RichTextLabel = %FinalStatsText
@onready var _run_single_button: Button = %RunSingleButton
@onready var _run_hundred_button: Button = %RunHundredButton
@onready var _run_thousand_button: Button = %RunThousandButton
@onready var _batch_result_text: RichTextLabel = %BatchResultText
@onready var _equipment_template_option: OptionButton = %EquipmentTemplateOption
@onready var _equipment_item_level_spin: SpinBox = %EquipmentItemLevelSpin
@onready var _equipment_rarity_option: OptionButton = %EquipmentRarityOption
@onready var _equipment_seed_edit: LineEdit = %EquipmentSeedEdit
@onready var _generate_equipment_button: Button = %GenerateEquipmentButton
@onready var _equipment_result_text: RichTextLabel = %EquipmentGenerationResult
@onready var _m6_essence_spin: SpinBox = %M6EssenceSpin
@onready var _set_m6_essence_button: Button = %SetM6EssenceButton
@onready var _m6_slot_option: OptionButton = %M6SlotOption
@onready var _m6_level_spin: SpinBox = %M6LevelSpin
@onready var _set_m6_level_button: Button = %SetM6LevelButton
@onready var _m6_level_9_button: Button = %M6Level9Button
@onready var _m6_level_10_button: Button = %M6Level10Button
@onready var _m6_level_49_button: Button = %M6Level49Button
@onready var _m6_level_50_button: Button = %M6Level50Button
@onready var _m6_lock_feature_button: Button = %M6LockFeatureButton
@onready var _m6_unlock_feature_button: Button = %M6UnlockFeatureButton
@onready var _m6_safe_common_button: Button = %M6SafeCommonButton
@onready var _m6_keep_common_button: Button = %M6KeepCommonButton
@onready var _m6_auto_salvage_toggle: CheckButton = %M6AutoSalvageToggle
@onready var _m6_state_text: RichTextLabel = %M6StateText
@onready var _m11_command_edit: LineEdit = %M11CommandEdit
@onready var _m11_execute_button: Button = %M11ExecuteButton
@onready var _m11_state_text: RichTextLabel = %M11CultivationStateText
@onready var _m11_result_label: Label = %M11CultivationResult
@onready var _status_label: Label = %DebugStatusLabel

var _dependency_overrides: Dictionary = {}
var _debug_enabled: bool = false
var _runtime_ready: bool = false
var _live_character_state
var _live_session_controller
var _stage_repository
var _builder
var _batch_service
var _debug_equipment_service
var _debug_progression_service
var _debug_cultivation_service
var _debug_character_state
var _equipment_repository
var _affix_repository
var _equipment_generator
var _loot_inventory_collector
var _equipment_inventory
var _equipment_loadout
var _resource_wallet
var _equipment_manager
var _slot_enhancement_state
var _slot_enhancement_service
var _feature_unlock_resolver
var _auto_salvage_settings
var _auto_salvage_service

var _core_stats_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _equipment_slots_config: Dictionary = {}
var _affixes_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _stages_config: Dictionary = {}
var _combat_runtime_config: Dictionary = {}
var _skills_config: Dictionary = {}
var _boss_mechanics_config: Dictionary = {}
var _resources_config: Dictionary = {}

var _debug_stage_number: int = 1
var _debug_session_seed: int = DEFAULT_DEBUG_SESSION_SEED
var _last_batch_result: Dictionary = {}
var _final_stats: Dictionary = {}
var _last_generated_equipment_snapshot: Dictionary = {}
var _last_auto_salvage_fixture_result: Dictionary = {}
var _debug_equipment_ready: bool = false
var _debug_m6_ready: bool = false
var _debug_cultivation_ready: bool = false
var _m6_toggle_refreshing: bool = false
var _material_target_spins: Dictionary = {}
var _maximum_character_level: int = 1


func configure(dependencies: Dictionary) -> bool:
	if is_node_ready():
		return false
	_dependency_overrides = dependencies.duplicate(false)
	return true


func _ready() -> void:
	_debug_enabled = bool(_dependency_overrides.get("debug_enabled", false))
	visible = false
	if not _debug_enabled:
		return
	_runtime_ready = _initialize_dependencies()
	_connect_controls()
	if not _runtime_ready:
		_set_controls_disabled(true)
		_status_label.text = "Debug 初始化失败"
		return
	_configure_controls()
	_set_equipment_controls_disabled(not _debug_equipment_ready)
	_set_m6_controls_disabled(not _debug_m6_ready)
	_set_m11_controls_disabled(not _debug_cultivation_ready)
	_initialize_debug_state_from_live()


func is_debug_enabled() -> bool:
	return _debug_enabled


func is_runtime_ready() -> bool:
	return _runtime_ready


func is_debug_equipment_available() -> bool:
	return _debug_enabled and _runtime_ready and _debug_equipment_ready


func is_debug_m6_available() -> bool:
	return _debug_enabled and _runtime_ready and _debug_m6_ready


func is_debug_cultivation_available() -> bool:
	return _debug_enabled and _runtime_ready and _debug_cultivation_ready


func rebuild_debug_character(request: Dictionary) -> bool:
	if not _debug_enabled or not _runtime_ready:
		return false
	var rebuilt_state = _builder.build(request.duplicate(true))
	if rebuilt_state == null:
		_status_label.text = "角色构造失败：%s" % String(
			_builder.get_last_error()
		)
		return false
	_debug_character_state = rebuilt_state
	_sync_controls_from_debug_character()
	_refresh_final_stats()
	_status_label.text = "测试角色已重建（live 状态未修改）"
	return true


func request_debug_stage(stage_number: int) -> bool:
	if not _debug_enabled or not _runtime_ready:
		return false
	var stage: Dictionary = _stage_repository.get_stage(stage_number)
	if stage.is_empty():
		_status_label.text = "无效测试关卡"
		return false
	if not bool(_live_session_controller.call("debug_set_stage", stage_number)):
		_status_label.text = "Set Stage 已拒绝：active battle 或 progression 状态冲突"
		return false
	_debug_stage_number = stage_number
	if is_node_ready():
		_stage_spin.value = stage_number
	_status_label.text = "live Session 与模拟目标已设为第 %d 关" % stage_number
	return true


func set_debug_session_seed(seed_value: int) -> bool:
	if not _debug_enabled or not _runtime_ready:
		return false
	if not bool(
		_live_session_controller.call("debug_set_session_seed", seed_value)
	):
		_status_label.text = "Session Seed 设置失败"
		return false
	_debug_session_seed = seed_value
	if is_node_ready():
		_seed_edit.text = str(seed_value)
	_status_label.text = "live Session Seed 已设置；Batch 使用独立同源 Seed"
	return true


func run_simulations(battle_count: int) -> Dictionary:
	if (
		not _debug_enabled
		or not _runtime_ready
		or _debug_character_state == null
	):
		return {}
	_last_batch_result = _batch_service.run(
		_debug_character_state,
		_debug_stage_number,
		_debug_session_seed,
		battle_count,
	).duplicate(true)
	_refresh_batch_result()
	return _last_batch_result.duplicate(true)


func get_debug_character_snapshot() -> Dictionary:
	if _debug_character_state == null:
		return {}
	return _debug_character_state.to_dictionary().duplicate(true)


func get_debug_stage_number() -> int:
	return _debug_stage_number


func get_debug_session_seed() -> int:
	return _debug_session_seed


func get_final_stats() -> Dictionary:
	return _final_stats.duplicate(true)


func get_last_batch_result() -> Dictionary:
	return _last_batch_result.duplicate(true)


func generate_debug_equipment(request: Dictionary) -> bool:
	if not is_debug_equipment_available():
		_equipment_result_text.text = "装备生成不可用"
		return false
	var generated = _debug_equipment_service.call(
		"generate_to_inventory",
		String(request.get("template_id", "")),
		int(request.get("item_level", 0)),
		int(request.get("rarity", EquipmentRarityScript.INVALID)),
		int(request.get("seed", 0)),
	)
	if generated == null:
		_last_generated_equipment_snapshot.clear()
		var message := String(_debug_equipment_service.call("get_last_error"))
		if message.is_empty():
			message = "未知错误"
		_equipment_result_text.text = "生成失败：%s" % message
		_status_label.text = "Debug 装备生成失败"
		return false
	_last_generated_equipment_snapshot = generated.to_dictionary().duplicate(true)
	_refresh_equipment_generation_result(generated)
	_status_label.text = "装备已生成到 live 背包；请在正式装备面板中查看或穿戴"
	return true


func get_last_generated_equipment_snapshot() -> Dictionary:
	return _last_generated_equipment_snapshot.duplicate(true)


func get_last_auto_salvage_fixture_result() -> Dictionary:
	return _last_auto_salvage_fixture_result.duplicate(true)


func get_debug_m6_snapshot() -> Dictionary:
	if not is_debug_m6_available():
		return {}
	var value: Variant = _debug_equipment_service.call("m6_snapshot")
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


func set_debug_equipment_essence(target_amount: int) -> bool:
	if not is_debug_m6_available():
		return false
	if not bool(_debug_equipment_service.call("set_equipment_essence", target_amount)):
		_set_m6_error("装备精华设置失败")
		return false
	_refresh_m6_state()
	live_progression_changed.emit()
	_status_label.text = "live Equipment Essence 已通过正式 ResourceWallet 更新"
	return true


func set_debug_slot_level(slot: int, level: int) -> bool:
	if not is_debug_m6_available():
		return false
	if not bool(_debug_equipment_service.call("set_slot_level", slot, level)):
		_set_m6_error("槽位强化设置失败")
		return false
	_refresh_m6_state()
	live_progression_changed.emit()
	_status_label.text = "%s live 强化已设为 +%d" % [
		_slot_debug_name(slot), level
	]
	return true


func set_debug_feature_unlocked(unlocked: bool) -> bool:
	if not is_debug_m6_available():
		return false
	var requirement: Dictionary = _feature_unlock_resolver.call(
		"get_requirement", "slot_enhancement"
	)
	if requirement.is_empty():
		_set_m6_error("正式 Feature Unlock 条件不可用")
		return false
	var target_layer := int(requirement["minimum_global_layer"])
	if not unlocked:
		target_layer = maxi(1, target_layer - 1)
	var live_snapshot: Dictionary = _live_character_state.to_dictionary()
	var succeeded := apply_live_m5_state(
		{
			"level": int(live_snapshot.get("level", 1)),
			"global_layer": target_layer,
			"current_exp": int(live_snapshot.get("current_exp", 0)),
			"cultivation": int(live_snapshot.get("cultivation", 0)),
		},
		get_live_material_targets(),
	)
	if succeeded:
		_refresh_m6_state()
	return succeeded


func create_debug_common_fixture(should_be_safe: bool) -> bool:
	if not is_debug_m6_available():
		return false
	var item = _debug_equipment_service.call(
		"create_safe_common_fixture" if should_be_safe else "create_keep_common_fixture"
	)
	if item == null:
		_set_m6_error("Common policy fixture 构造失败")
		return false
	_last_generated_equipment_snapshot = item.to_dictionary().duplicate(true)
	_refresh_equipment_generation_result(item)
	_refresh_m6_state()
	live_progression_changed.emit()
	_status_label.text = (
		"已构造可安全自动分解的 Common fixture"
		if should_be_safe
		else "已构造必须保留的 Common fixture"
	)
	return true


func execute_debug_auto_salvage_fixture(should_be_safe: bool) -> bool:
	if not is_debug_m6_available():
		return false
	var result_value: Variant = _debug_equipment_service.call(
		"run_common_auto_salvage_fixture", should_be_safe
	)
	if typeof(result_value) != TYPE_DICTIONARY:
		_last_auto_salvage_fixture_result = {
			"ok": false,
			"outcome": "technical_failure",
			"auto_salvage_result": {
				"diagnostic": "Debug fixture returned an invalid result"
			},
		}
	else:
		_last_auto_salvage_fixture_result = (result_value as Dictionary).duplicate(true)
	var item_snapshot_value: Variant = _last_auto_salvage_fixture_result.get(
		"item_snapshot", {}
	)
	if typeof(item_snapshot_value) == TYPE_DICTIONARY:
		_last_generated_equipment_snapshot = (
			item_snapshot_value as Dictionary
		).duplicate(true)
	_refresh_auto_salvage_fixture_result()
	_refresh_m6_state()
	live_progression_changed.emit()
	var outcome := String(
		_last_auto_salvage_fixture_result.get("outcome", "technical_failure")
	)
	match outcome:
		"salvaged":
			_status_label.text = "Debug Auto Salvage: salvaged（safe item 已自动分解）"
		"kept":
			_status_label.text = "Debug Auto Salvage: kept（keep item 已保留）"
		"gate_not_met":
			var auto_result: Dictionary = _last_auto_salvage_fixture_result.get(
				"auto_salvage_result", {}
			)
			_status_label.text = "Debug Auto Salvage: gate_not_met（%s）" % String(
				auto_result.get("skip_reason", "unknown_gate")
			)
		_:
			var diagnostic := String(_debug_equipment_service.call("get_last_error"))
			_status_label.text = "Debug Auto Salvage: technical_failure（%s）" % (
				diagnostic if not diagnostic.is_empty() else "unknown"
			)
	return bool(_last_auto_salvage_fixture_result.get("ok", false))


func request_debug_auto_salvage(enabled: bool) -> bool:
	if not is_debug_m6_available():
		return false
	if not bool(
		_debug_equipment_service.call("request_safe_common_enabled", enabled)
	):
		_set_m6_error("Safe Common Auto Salvage 设置失败")
		_refresh_m6_state()
		return false
	_refresh_m6_state()
	_status_label.text = "正式 Safe Common Auto Salvage 设置已更新"
	return true


func apply_live_m5_state(
	request: Dictionary,
	material_targets: Dictionary
) -> bool:
	if not _debug_enabled or not _runtime_ready:
		return false
	if not bool(
		_debug_progression_service.call(
			"apply_live_state", request.duplicate(true), material_targets.duplicate(true)
		)
	):
		_status_label.text = "live M5 状态设置失败：%s" % String(
			_debug_progression_service.call("get_last_error")
		)
		return false
	_sync_live_m5_controls()
	_status_label.text = "live M5 状态已更新；正式突破仍需使用主界面突破按钮"
	live_progression_changed.emit()
	return true


func get_live_material_targets() -> Dictionary:
	var result: Dictionary = {}
	for resource_id in _material_target_spins:
		var spin_box: SpinBox = _material_target_spins[resource_id]
		result[String(resource_id)] = int(spin_box.value)
	return result


func _initialize_dependencies() -> bool:
	_live_character_state = _dependency_overrides.get("live_character_state")
	_live_session_controller = _dependency_overrides.get("live_session_controller")
	_stage_repository = _dependency_overrides.get("stage_repository")
	_core_stats_config = _dictionary_copy(_dependency_overrides.get("core_stats"))
	_progression_config = _dictionary_copy(_dependency_overrides.get("progression"))
	_equipment_slots_config = _dictionary_copy(
		_dependency_overrides.get("equipment_slots")
	)
	_affixes_config = _dictionary_copy(_dependency_overrides.get("affixes"))
	_professions_config = _dictionary_copy(
		_dependency_overrides.get("professions")
	)
	_stages_config = _dictionary_copy(_dependency_overrides.get("stages"))
	_combat_runtime_config = _dictionary_copy(
		_dependency_overrides.get("combat_runtime")
	)
	_skills_config = _dictionary_copy(_dependency_overrides.get("skills"))
	_boss_mechanics_config = _dictionary_copy(
		_dependency_overrides.get("boss_mechanics")
	)
	_resources_config = _dictionary_copy(_dependency_overrides.get("resources"))
	_builder = _dependency_overrides.get(
		"builder",
		DebugCharacterBuilderScript.new(
			_core_stats_config,
			_progression_config,
			_equipment_slots_config,
			_professions_config,
		),
	)
	_batch_service = _dependency_overrides.get(
		"batch_service",
		BatchSimulationServiceScript.new(
			_core_stats_config,
			_professions_config,
			_stages_config,
			_combat_runtime_config,
			_skills_config,
			_boss_mechanics_config,
			_progression_config,
		),
	)
	_equipment_repository = _dependency_overrides.get("equipment_repository")
	_affix_repository = _dependency_overrides.get("affix_repository")
	_equipment_generator = _dependency_overrides.get("equipment_generator")
	_loot_inventory_collector = _dependency_overrides.get("loot_inventory_collector")
	_equipment_inventory = _dependency_overrides.get("equipment_inventory")
	_equipment_loadout = _dependency_overrides.get("equipment_loadout")
	_equipment_manager = _dependency_overrides.get("equipment_manager")
	_resource_wallet = _dependency_overrides.get("resource_wallet")
	_slot_enhancement_state = _dependency_overrides.get("slot_enhancement_state")
	_slot_enhancement_service = _dependency_overrides.get("slot_enhancement_service")
	_feature_unlock_resolver = _dependency_overrides.get("feature_unlock_resolver")
	_auto_salvage_settings = _dependency_overrides.get("auto_salvage_settings")
	_auto_salvage_service = _dependency_overrides.get("auto_salvage_service")
	_debug_progression_service = _dependency_overrides.get(
		"debug_progression_service"
	)
	if _debug_progression_service == null:
		_debug_progression_service = DebugProgressionServiceScript.new(
			{
				"character_state": _live_character_state,
				"session_controller": _live_session_controller,
				"resource_wallet": _resource_wallet,
				"builder": _builder,
				"resources": _resources_config,
			}
		)
	_debug_equipment_service = _dependency_overrides.get("debug_equipment_service")
	if _debug_equipment_service == null:
		_debug_equipment_service = DebugEquipmentServiceScript.new(
			{
				"equipment_repository": _equipment_repository,
				"affix_repository": _affix_repository,
				"equipment_generator": _equipment_generator,
				"loot_inventory_collector": _loot_inventory_collector,
				"equipment_inventory": _equipment_inventory,
				"equipment_loadout": _equipment_loadout,
				"equipment_manager": _equipment_manager,
				"resource_wallet": _resource_wallet,
				"slot_enhancement_state": _slot_enhancement_state,
				"slot_enhancement_service": _slot_enhancement_service,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"character_state": _live_character_state,
				"auto_salvage_settings": _auto_salvage_settings,
				"auto_salvage_service": _auto_salvage_service,
			}
		)
	_debug_equipment_ready = (
		_object_has_method(_debug_equipment_service, "is_valid")
		and _object_has_method(_debug_equipment_service, "generate_to_inventory")
		and _object_has_method(_debug_equipment_service, "get_last_error")
		and bool(_debug_equipment_service.call("is_valid"))
		and _object_has_method(_equipment_repository, "get_template_ids")
		and _object_has_method(_equipment_repository, "get_template")
		and _object_has_method(_equipment_repository, "get_quality")
		and not _item_level_bounds().is_empty()
	)
	_debug_m6_ready = (
		_debug_equipment_ready
		and _object_has_method(_debug_equipment_service, "is_m6_valid")
		and _object_has_method(_debug_equipment_service, "m6_snapshot")
		and _object_has_method(_debug_equipment_service, "set_equipment_essence")
		and _object_has_method(_debug_equipment_service, "set_slot_level")
		and _object_has_method(_debug_equipment_service, "create_safe_common_fixture")
		and _object_has_method(_debug_equipment_service, "create_keep_common_fixture")
		and _object_has_method(
			_debug_equipment_service, "run_common_auto_salvage_fixture"
		)
		and _object_has_method(_debug_equipment_service, "request_safe_common_enabled")
		and bool(_debug_equipment_service.call("is_m6_valid"))
	)
	_debug_cultivation_service = _dependency_overrides.get(
		"debug_cultivation_service"
	)
	if _debug_cultivation_service == null:
		_debug_cultivation_service = DebugCultivationServiceScript.new(
			{
				"character_state": _live_character_state,
				"cultivation_state": _dependency_overrides.get("cultivation_state"),
				"wallet": _resource_wallet,
				"rules": _dependency_overrides.get("cultivation_rules"),
				"gameplay_service": _dependency_overrides.get(
					"cultivation_gameplay_service"
				),
				"alchemy_service": _dependency_overrides.get("alchemy_service"),
				"time_settlement_service": _dependency_overrides.get(
					"cultivation_time_settlement_service"
				),
				"contribution_calculator": _dependency_overrides.get(
					"cultivation_contribution_calculator"
				),
				"final_stats_provider": _dependency_overrides.get(
					"final_stats_provider"
				),
			}
		)
	_debug_cultivation_ready = (
		_object_has_method(_debug_cultivation_service, "is_valid")
		and _object_has_method(_debug_cultivation_service, "snapshot")
		and _object_has_method(_debug_cultivation_service, "execute")
		and bool(_debug_cultivation_service.call("is_valid"))
	)
	return (
		_object_has_method(_live_character_state, "to_dictionary")
		and _object_has_method(_live_session_controller, "get_state")
		and _object_has_method(
			_live_session_controller, "get_current_combat_state"
		)
		and _object_has_method(_live_session_controller, "debug_set_stage")
		and _object_has_method(
			_live_session_controller, "debug_set_session_seed"
		)
		and _object_has_method(_stage_repository, "get_stage")
		and _object_has_method(_stage_repository, "get_stage_numbers")
		and _object_has_method(_builder, "build")
		and _object_has_method(_builder, "derive_layer")
		and _object_has_method(_batch_service, "run")
		and _object_has_method(_debug_progression_service, "is_valid")
		and _object_has_method(_debug_progression_service, "apply_live_state")
		and _object_has_method(
			_debug_progression_service, "progression_resources"
		)
		and _object_has_method(_debug_progression_service, "material_snapshot")
		and _object_has_method(_debug_progression_service, "get_last_error")
		and bool(_debug_progression_service.call("is_valid"))
		and not _core_stats_config.is_empty()
		and not _progression_config.is_empty()
		and not _professions_config.is_empty()
	)


func _connect_controls() -> void:
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	_rebuild_button.pressed.connect(_on_rebuild_pressed)
	_add_exp_button.pressed.connect(_on_add_exp_pressed)
	_add_cultivation_button.pressed.connect(_on_add_cultivation_pressed)
	_set_stage_button.pressed.connect(_on_set_stage_pressed)
	_set_seed_button.pressed.connect(_on_set_seed_pressed)
	_run_single_button.pressed.connect(func() -> void: run_simulations(1))
	_run_hundred_button.pressed.connect(func() -> void: run_simulations(100))
	_run_thousand_button.pressed.connect(func() -> void: run_simulations(1000))
	_generate_equipment_button.pressed.connect(_on_generate_equipment_pressed)
	_set_level_maximum_button.pressed.connect(_on_set_level_maximum_pressed)
	_apply_live_m5_button.pressed.connect(_on_apply_live_m5_pressed)
	_global_layer_spin.value_changed.connect(_on_global_layer_changed)
	_set_m6_essence_button.pressed.connect(_on_set_m6_essence_pressed)
	_set_m6_level_button.pressed.connect(_on_set_m6_level_pressed)
	_m6_level_9_button.pressed.connect(func() -> void: _set_selected_m6_level(9))
	_m6_level_10_button.pressed.connect(func() -> void: _set_selected_m6_level(10))
	_m6_level_49_button.pressed.connect(func() -> void: _set_selected_m6_level(49))
	_m6_level_50_button.pressed.connect(func() -> void: _set_selected_m6_level(50))
	_m6_lock_feature_button.pressed.connect(func() -> void: set_debug_feature_unlocked(false))
	_m6_unlock_feature_button.pressed.connect(func() -> void: set_debug_feature_unlocked(true))
	_m6_safe_common_button.pressed.connect(
		func() -> void: execute_debug_auto_salvage_fixture(true)
	)
	_m6_keep_common_button.pressed.connect(
		func() -> void: execute_debug_auto_salvage_fixture(false)
	)
	_m6_auto_salvage_toggle.toggled.connect(_on_m6_auto_salvage_toggled)
	_m11_execute_button.pressed.connect(_on_m11_execute_pressed)
	_m11_command_edit.text_submitted.connect(
		func(_text: String) -> void: _on_m11_execute_pressed()
	)


func _configure_controls() -> void:
	var level_rules: Dictionary = _progression_config.get("character_level", {})
	_level_spin.min_value = int(level_rules.get("minimum", 1))
	_level_spin.max_value = int(level_rules.get("maximum", 1))
	_maximum_character_level = int(level_rules.get("maximum", 1))
	_level_spin.step = 1.0
	var layer_bounds: Dictionary = _builder.get_global_layer_bounds()
	_global_layer_spin.min_value = int(layer_bounds.get("minimum", 1))
	_global_layer_spin.max_value = int(layer_bounds.get("maximum", 1))
	_global_layer_spin.step = 1.0
	var profession_rules: Dictionary = _progression_config.get(
		"profession_level", {}
	)
	_profession_level_spin.min_value = int(profession_rules.get("minimum", 1))
	_profession_level_spin.max_value = int(
		profession_rules.get("alpha_maximum", 1)
	)
	_profession_level_spin.step = 1.0
	_exp_amount_spin.min_value = 0.0
	_exp_amount_spin.max_value = 1000000000.0
	_exp_amount_spin.step = 1.0
	_cultivation_amount_spin.min_value = 0.0
	_cultivation_amount_spin.max_value = 1000000000.0
	_cultivation_amount_spin.step = 1.0
	_live_current_exp_spin.min_value = 0.0
	_live_current_exp_spin.max_value = 1000000000.0
	_live_current_exp_spin.step = 1.0
	_live_cultivation_spin.min_value = 0.0
	_live_cultivation_spin.max_value = 1000000000.0
	_live_cultivation_spin.step = 1.0
	_profession_option.clear()
	for profession_value in _professions_config.get("professions", []):
		if typeof(profession_value) != TYPE_DICTIONARY:
			continue
		var profession: Dictionary = profession_value
		var profession_id := String(profession.get("id", ""))
		if profession_id.is_empty():
			continue
		var item_index := _profession_option.item_count
		_profession_option.add_item(
			String(profession.get("display_name_zh", profession_id))
		)
		_profession_option.set_item_metadata(item_index, profession_id)
	var stage_numbers: Array[int] = _stage_repository.get_stage_numbers()
	if not stage_numbers.is_empty():
		_stage_spin.min_value = stage_numbers[0]
		_stage_spin.max_value = stage_numbers[-1]
	_stage_spin.step = 1.0
	_seed_edit.text = str(_debug_session_seed)
	_configure_m5_material_controls()
	_configure_equipment_controls()
	_configure_m6_controls()


func _configure_m6_controls() -> void:
	_m6_essence_spin.min_value = 0.0
	_m6_essence_spin.max_value = 1000000000.0
	_m6_essence_spin.step = 1.0
	_m6_level_spin.min_value = 0.0
	_m6_level_spin.max_value = 50.0
	_m6_level_spin.step = 1.0
	_m6_slot_option.clear()
	for slot in EquipmentSlotScript.all_values():
		var item_index := _m6_slot_option.item_count
		_m6_slot_option.add_item(_slot_debug_name(slot))
		_m6_slot_option.set_item_metadata(item_index, slot)
	_m6_state_text.text = "M6 live fixtures 不可用" if not _debug_m6_ready else ""


func _configure_equipment_controls() -> void:
	_equipment_template_option.clear()
	_equipment_rarity_option.clear()
	_equipment_result_text.text = "尚未生成"
	if not _debug_equipment_ready:
		_equipment_result_text.text = "装备生成不可用"
		return
	var template_ids_value: Variant = _equipment_repository.call("get_template_ids")
	if typeof(template_ids_value) != TYPE_ARRAY:
		_debug_equipment_ready = false
		_equipment_result_text.text = "装备 Template 列表不可用"
		return
	for template_id_value in template_ids_value:
		var template_id := String(template_id_value)
		var template = _equipment_repository.call("get_template", template_id)
		if template == null:
			continue
		var item_index := _equipment_template_option.item_count
		_equipment_template_option.add_item(String(template.name))
		_equipment_template_option.set_item_metadata(item_index, template_id)
	for rarity in EquipmentRarityScript.all_values():
		var quality_value: Variant = _equipment_repository.call("get_quality", rarity)
		if typeof(quality_value) != TYPE_DICTIONARY:
			continue
		var quality: Dictionary = quality_value
		if quality.is_empty():
			continue
		var item_index := _equipment_rarity_option.item_count
		_equipment_rarity_option.add_item(
			String(quality.get("display_name_zh", EquipmentRarityScript.to_id(rarity)))
		)
		_equipment_rarity_option.set_item_metadata(item_index, rarity)
	var item_level_bounds := _item_level_bounds()
	_equipment_item_level_spin.min_value = int(item_level_bounds["minimum"])
	_equipment_item_level_spin.max_value = int(item_level_bounds["maximum"])
	_equipment_item_level_spin.step = 1.0
	_equipment_item_level_spin.value = int(item_level_bounds["minimum"])
	_equipment_seed_edit.text = "24680"
	if (
		_equipment_template_option.item_count == 0
		or _equipment_rarity_option.item_count == 0
	):
		_debug_equipment_ready = false
		_equipment_result_text.text = "正式装备选项不可用"


func _configure_m5_material_controls() -> void:
	_material_target_spins.clear()
	for child in _m5_materials_grid.get_children():
		child.queue_free()
	var resources_value: Variant = _debug_progression_service.call(
		"progression_resources"
	)
	if typeof(resources_value) != TYPE_ARRAY:
		return
	for resource_value in resources_value as Array:
		if typeof(resource_value) != TYPE_DICTIONARY:
			continue
		var resource: Dictionary = resource_value
		var resource_id := String(resource.get("id", ""))
		if resource_id.is_empty():
			continue
		var label := Label.new()
		label.text = String(resource.get("display_name_zh", "突破材料"))
		_m5_materials_grid.add_child(label)
		var spin_box := SpinBox.new()
		spin_box.min_value = 0.0
		spin_box.max_value = 1000000000.0
		spin_box.step = 1.0
		spin_box.set_meta("resource_id", resource_id)
		_m5_materials_grid.add_child(spin_box)
		_material_target_spins[resource_id] = spin_box


func _sync_live_m5_controls() -> void:
	var live_snapshot: Dictionary = _live_character_state.to_dictionary()
	_live_current_exp_spin.value = int(live_snapshot.get("current_exp", 0))
	_live_cultivation_spin.value = int(live_snapshot.get("cultivation", 0))
	var materials: Dictionary = _debug_progression_service.call(
		"material_snapshot"
	)
	for resource_id in _material_target_spins:
		var spin_box: SpinBox = _material_target_spins[resource_id]
		spin_box.value = int(materials.get(resource_id, 0))
	var mapping: Dictionary = _builder.derive_layer(
		int(live_snapshot.get("global_layer", 0))
	)
	_live_m5_state_value.text = "live：%s · 第 %d 层 / Lv.%d" % [
		String(mapping.get("major_realm_display_name_zh", "未知境界")),
		int(mapping.get("minor_layer", 0)),
		int(live_snapshot.get("level", 0)),
	]


func _initialize_debug_state_from_live() -> void:
	var live_snapshot: Dictionary = _live_character_state.to_dictionary()
	var session_state: Dictionary = _live_session_controller.get_state()
	var live_stage_number := int(session_state.get("current_stage_number", 1))
	if not _stage_repository.get_stage(live_stage_number).is_empty():
		_debug_stage_number = live_stage_number
		_stage_spin.value = live_stage_number
	rebuild_debug_character(
		{
			"level": int(live_snapshot.get("level", 1)),
			"global_layer": int(live_snapshot.get("global_layer", 1)),
			"profession_id": String(
				live_snapshot.get("profession_id", "warrior")
			),
			"profession_level": int(
				live_snapshot.get("profession_level", 1)
			),
			"current_exp": int(live_snapshot.get("current_exp", 0)),
			"cultivation": int(live_snapshot.get("cultivation", 0)),
		}
	)
	_sync_live_m5_controls()
	_refresh_m6_state()
	_refresh_m11_state()


func _request_from_controls(
	current_exp: int = -1, cultivation: int = -1
) -> Dictionary:
	var existing_snapshot := get_debug_character_snapshot()
	var resolved_exp := current_exp
	if resolved_exp < 0:
		resolved_exp = int(existing_snapshot.get("current_exp", 0))
	var resolved_cultivation := cultivation
	if resolved_cultivation < 0:
		resolved_cultivation = int(existing_snapshot.get("cultivation", 0))
	return {
		"level": int(_level_spin.value),
		"global_layer": int(_global_layer_spin.value),
		"profession_id": String(
			_profession_option.get_item_metadata(_profession_option.selected)
		),
		"profession_level": int(_profession_level_spin.value),
		"current_exp": resolved_exp,
		"cultivation": resolved_cultivation,
	}


func _sync_controls_from_debug_character() -> void:
	var snapshot := get_debug_character_snapshot()
	_level_spin.value = int(snapshot.get("level", 1))
	_global_layer_spin.value = int(snapshot.get("global_layer", 1))
	_profession_level_spin.value = int(snapshot.get("profession_level", 1))
	_current_exp_value.text = str(int(snapshot.get("current_exp", 0)))
	_cultivation_value.text = str(int(snapshot.get("cultivation", 0)))
	_select_profession(String(snapshot.get("profession_id", "")))
	_refresh_derived_realm(int(snapshot.get("global_layer", 1)))


func _select_profession(profession_id: String) -> void:
	for item_index in range(_profession_option.item_count):
		if String(_profession_option.get_item_metadata(item_index)) == profession_id:
			_profession_option.select(item_index)
			return


func _refresh_derived_realm(global_layer: int) -> void:
	var mapping: Dictionary = _builder.derive_layer(global_layer)
	if mapping.is_empty():
		_derived_realm_value.text = "无效层级"
		return
	_derived_realm_value.text = "%s · 第 %d 层" % [
		String(mapping.get("major_realm_display_name_zh", "")),
		int(mapping.get("minor_layer", 0)),
	]


func _refresh_final_stats() -> void:
	_final_stats = StatCalculatorScript.calculate(
		_debug_character_state, _core_stats_config, _professions_config
	).duplicate(true)
	_final_stats_text.text = JSON.stringify(_final_stats, "  ")


func _refresh_batch_result() -> void:
	if _last_batch_result.is_empty():
		_batch_result_text.text = "尚未运行"
		return
	if not bool(_last_batch_result.get("ok", false)):
		_batch_result_text.text = "模拟失败：%s" % String(
			_last_batch_result.get("error", "unknown")
		)
		return
	_batch_result_text.text = (
		"完成：%d\n胜 / 负 / 超时：%d / %d / %d\n平均时长：%.3f 秒\n平均 DPS：%.3f"
		% [
			int(_last_batch_result.get("completed_battles", 0)),
			int(_last_batch_result.get("wins", 0)),
			int(_last_batch_result.get("losses", 0)),
			int(_last_batch_result.get("timeouts", 0)),
			float(_last_batch_result.get("average_duration_seconds", 0.0)),
			float(_last_batch_result.get("average_dps", 0.0)),
		]
	)


func _refresh_equipment_generation_result(item) -> void:
	var template = _equipment_repository.call(
		"get_template", String(item.template_id)
	)
	var quality: Dictionary = _equipment_repository.call(
		"get_quality", int(item.rarity)
	)
	var template_name := (
		String(template.name) if template != null else String(item.template_id)
	)
	_equipment_result_text.text = (
		"生成成功\ninstance_id：%s\nTemplate：%s\nItemLevel：%d\n"
		+ "Rarity：%s\nmain_stats：%s\nAffix 数量：%d"
	) % [
		String(item.instance_id),
		template_name,
		int(item.item_level),
		String(quality.get("display_name_zh", EquipmentRarityScript.to_id(int(item.rarity)))),
		JSON.stringify(item.main_stats),
		(item.affixes as Array).size(),
	]


func _refresh_auto_salvage_fixture_result() -> void:
	if not is_node_ready() or _last_auto_salvage_fixture_result.is_empty():
		return
	var auto_result: Dictionary = _last_auto_salvage_fixture_result.get(
		"auto_salvage_result", {}
	)
	_equipment_result_text.text = (
		"Debug Auto Salvage fixture\n"
		+ "outcome：%s\ninstance_id：%s\nitem_retained：%s\n"
		+ "essence_delta：%d\nskip_reason：%s\ndiagnostic：%s"
	) % [
		String(_last_auto_salvage_fixture_result.get("outcome", "technical_failure")),
		String(_last_auto_salvage_fixture_result.get("instance_id", "")),
		str(bool(_last_auto_salvage_fixture_result.get("item_retained", true))),
		int(_last_auto_salvage_fixture_result.get("essence_delta", 0)),
		String(auto_result.get("skip_reason", "")),
		String(auto_result.get("diagnostic", "")),
	]


func _on_rebuild_pressed() -> void:
	rebuild_debug_character(_request_from_controls())


func _on_add_exp_pressed() -> void:
	var snapshot := get_debug_character_snapshot()
	var new_exp := int(snapshot.get("current_exp", 0)) + int(
		_exp_amount_spin.value
	)
	rebuild_debug_character(_request_from_controls(new_exp))


func _on_add_cultivation_pressed() -> void:
	var snapshot := get_debug_character_snapshot()
	var new_cultivation := int(snapshot.get("cultivation", 0)) + int(
		_cultivation_amount_spin.value
	)
	rebuild_debug_character(_request_from_controls(-1, new_cultivation))


func _on_set_stage_pressed() -> void:
	request_debug_stage(int(_stage_spin.value))


func _on_set_seed_pressed() -> void:
	set_debug_session_seed(_seed_edit.text.to_int())


func _on_generate_equipment_pressed() -> void:
	if (
		not is_debug_equipment_available()
		or _equipment_template_option.selected < 0
		or _equipment_rarity_option.selected < 0
	):
		return
	generate_debug_equipment(
		{
			"template_id": String(
				_equipment_template_option.get_item_metadata(
					_equipment_template_option.selected
				)
			),
			"item_level": int(_equipment_item_level_spin.value),
			"rarity": int(
				_equipment_rarity_option.get_item_metadata(
					_equipment_rarity_option.selected
				)
			),
			"seed": _equipment_seed_edit.text.to_int(),
		}
	)


func _on_set_level_maximum_pressed() -> void:
	_level_spin.value = _maximum_character_level


func _on_apply_live_m5_pressed() -> void:
	apply_live_m5_state(
		{
			"level": int(_level_spin.value),
			"global_layer": int(_global_layer_spin.value),
			"current_exp": int(_live_current_exp_spin.value),
			"cultivation": int(_live_cultivation_spin.value),
		},
		get_live_material_targets(),
	)


func _on_set_m6_essence_pressed() -> void:
	set_debug_equipment_essence(int(_m6_essence_spin.value))


func _on_set_m6_level_pressed() -> void:
	_set_selected_m6_level(int(_m6_level_spin.value))


func _set_selected_m6_level(level: int) -> void:
	if _m6_slot_option.selected < 0:
		return
	set_debug_slot_level(
		int(_m6_slot_option.get_item_metadata(_m6_slot_option.selected)), level
	)


func _on_m6_auto_salvage_toggled(enabled: bool) -> void:
	if _m6_toggle_refreshing:
		return
	request_debug_auto_salvage(enabled)


func _refresh_m6_state() -> void:
	if not is_node_ready() or not _debug_m6_ready:
		return
	var snapshot := get_debug_m6_snapshot()
	if snapshot.is_empty():
		_m6_state_text.text = "M6 live state unavailable"
		return
	_m6_essence_spin.value = int(snapshot.get("equipment_essence", 0))
	var slot_levels: Dictionary = snapshot.get("slot_levels", {})
	var lines: Array[String] = [
		"Equipment Essence：%d" % int(snapshot.get("equipment_essence", 0)),
		"global_layer：%d" % int(snapshot.get("global_layer", 0)),
	]
	for slot in EquipmentSlotScript.all_values():
		var slot_id := EquipmentSlotScript.to_id(slot)
		lines.append("%s：+%d" % [
			_slot_debug_name(slot), int(slot_levels.get(slot_id, -1))
		])
	if not _last_auto_salvage_fixture_result.is_empty():
		lines.append(
			"Auto Salvage fixture：%s" % String(
				_last_auto_salvage_fixture_result.get(
					"outcome", "technical_failure"
				)
			)
		)
	_m6_state_text.text = "\n".join(lines)
	_m6_toggle_refreshing = true
	_m6_auto_salvage_toggle.set_pressed_no_signal(
		bool(snapshot.get("safe_common_enabled", false))
	)
	_m6_toggle_refreshing = false
	if _m6_slot_option.selected >= 0:
		var selected_slot := int(
			_m6_slot_option.get_item_metadata(_m6_slot_option.selected)
		)
		_m6_level_spin.value = int(
			slot_levels.get(EquipmentSlotScript.to_id(selected_slot), 0)
		)


func _on_m11_execute_pressed() -> void:
	if not _debug_cultivation_ready:
		return
	var result_value: Variant = _debug_cultivation_service.call(
		"execute", _m11_command_edit.text
	)
	var result: Dictionary = (
		(result_value as Dictionary).duplicate(true)
		if typeof(result_value) == TYPE_DICTIONARY
		else {"success": false, "changed": false, "error": "invalid_result"}
	)
	_m11_result_label.text = JSON.stringify(result)
	if bool(result.get("changed", false)):
		live_progression_changed.emit()
	_refresh_m11_state()


func _refresh_m11_state() -> void:
	if not is_node_ready():
		return
	if not _debug_cultivation_ready:
		_m11_state_text.text = "M11 cultivation bridge unavailable"
		return
	var snapshot_value: Variant = _debug_cultivation_service.call("snapshot")
	if typeof(snapshot_value) != TYPE_DICTIONARY:
		_m11_state_text.text = "M11 cultivation snapshot unavailable"
		return
	_m11_state_text.text = JSON.stringify(snapshot_value, "  ")


func _set_m6_error(prefix: String) -> void:
	var diagnostic := String(_debug_equipment_service.call("get_last_error"))
	_status_label.text = "%s：%s" % [
		prefix, diagnostic if not diagnostic.is_empty() else "unknown"
	]


func _slot_debug_name(slot: int) -> String:
	if not _object_has_method(_equipment_repository, "get_template_for_slot"):
		return EquipmentSlotScript.to_id(slot)
	var template = _equipment_repository.call("get_template_for_slot", slot)
	if template != null and not String(template.name).is_empty():
		return String(template.name)
	return EquipmentSlotScript.to_id(slot)


func _on_global_layer_changed(value: float) -> void:
	if _runtime_ready:
		_refresh_derived_realm(int(value))


func _set_controls_disabled(disabled: bool) -> void:
	for spin_box in [
		_level_spin,
		_global_layer_spin,
		_profession_level_spin,
		_exp_amount_spin,
		_cultivation_amount_spin,
		_stage_spin,
		_live_current_exp_spin,
		_live_cultivation_spin,
	]:
		spin_box.editable = not disabled
	_profession_option.disabled = disabled
	_seed_edit.editable = not disabled
	for button in [
		_add_exp_button,
		_add_cultivation_button,
		_rebuild_button,
		_set_stage_button,
		_set_seed_button,
		_run_single_button,
		_run_hundred_button,
		_run_thousand_button,
		_set_level_maximum_button,
		_apply_live_m5_button,
	]:
		button.disabled = disabled
	for resource_id in _material_target_spins:
		var material_spin: SpinBox = _material_target_spins[resource_id]
		material_spin.editable = not disabled
	_set_equipment_controls_disabled(disabled or not _debug_equipment_ready)
	_set_m6_controls_disabled(disabled or not _debug_m6_ready)
	_set_m11_controls_disabled(disabled or not _debug_cultivation_ready)


func _set_equipment_controls_disabled(disabled: bool) -> void:
	_equipment_template_option.disabled = disabled
	_equipment_item_level_spin.editable = not disabled
	_equipment_rarity_option.disabled = disabled
	_equipment_seed_edit.editable = not disabled
	_generate_equipment_button.disabled = disabled


func _set_m6_controls_disabled(disabled: bool) -> void:
	_m6_essence_spin.editable = not disabled
	_m6_slot_option.disabled = disabled
	_m6_level_spin.editable = not disabled
	for button in [
		_set_m6_essence_button,
		_set_m6_level_button,
		_m6_level_9_button,
		_m6_level_10_button,
		_m6_level_49_button,
		_m6_level_50_button,
		_m6_lock_feature_button,
		_m6_unlock_feature_button,
		_m6_safe_common_button,
		_m6_keep_common_button,
	]:
		button.disabled = disabled
	_m6_auto_salvage_toggle.disabled = disabled


func _set_m11_controls_disabled(disabled: bool) -> void:
	_m11_command_edit.editable = not disabled
	_m11_execute_button.disabled = disabled


func _item_level_bounds() -> Dictionary:
	var tiers_value: Variant = _affixes_config.get("tiers")
	if typeof(tiers_value) != TYPE_ARRAY:
		return {}
	var minimum := 0
	var maximum := 0
	for tier_value in tiers_value:
		if typeof(tier_value) != TYPE_DICTIONARY:
			return {}
		var tier: Dictionary = tier_value
		var tier_minimum := int(tier.get("item_level_min", 0))
		var tier_maximum := int(tier.get("item_level_max", 0))
		if tier_minimum < 1 or tier_maximum < tier_minimum:
			return {}
		minimum = tier_minimum if minimum == 0 else mini(minimum, tier_minimum)
		maximum = maxi(maximum, tier_maximum)
	if minimum == 0 or maximum < minimum:
		return {}
	return {"minimum": minimum, "maximum": maximum}


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)
