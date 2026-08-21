class_name DebugPanelController
extends PanelContainer

signal close_requested

const BatchSimulationServiceScript = preload(
	"res://scripts/debug/batch_simulation_service.gd"
)
const DebugCharacterBuilderScript = preload(
	"res://scripts/debug/debug_character_builder.gd"
)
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
@onready var _stage_spin: SpinBox = %DebugStageSpin
@onready var _set_stage_button: Button = %SetStageButton
@onready var _seed_edit: LineEdit = %SessionSeedEdit
@onready var _set_seed_button: Button = %SetSeedButton
@onready var _final_stats_text: RichTextLabel = %FinalStatsText
@onready var _run_single_button: Button = %RunSingleButton
@onready var _run_hundred_button: Button = %RunHundredButton
@onready var _run_thousand_button: Button = %RunThousandButton
@onready var _batch_result_text: RichTextLabel = %BatchResultText
@onready var _status_label: Label = %DebugStatusLabel

var _dependency_overrides: Dictionary = {}
var _debug_enabled: bool = false
var _runtime_ready: bool = false
var _live_character_state
var _live_session_controller
var _stage_repository
var _builder
var _batch_service
var _debug_character_state

var _core_stats_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _equipment_slots_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _stages_config: Dictionary = {}
var _combat_runtime_config: Dictionary = {}
var _skills_config: Dictionary = {}

var _debug_stage_number: int = 1
var _debug_session_seed: int = DEFAULT_DEBUG_SESSION_SEED
var _last_batch_result: Dictionary = {}
var _final_stats: Dictionary = {}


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
	_initialize_debug_state_from_live()


func is_debug_enabled() -> bool:
	return _debug_enabled


func is_runtime_ready() -> bool:
	return _runtime_ready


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


func _initialize_dependencies() -> bool:
	_live_character_state = _dependency_overrides.get("live_character_state")
	_live_session_controller = _dependency_overrides.get("live_session_controller")
	_stage_repository = _dependency_overrides.get("stage_repository")
	_core_stats_config = _dictionary_copy(_dependency_overrides.get("core_stats"))
	_progression_config = _dictionary_copy(_dependency_overrides.get("progression"))
	_equipment_slots_config = _dictionary_copy(
		_dependency_overrides.get("equipment_slots")
	)
	_professions_config = _dictionary_copy(
		_dependency_overrides.get("professions")
	)
	_stages_config = _dictionary_copy(_dependency_overrides.get("stages"))
	_combat_runtime_config = _dictionary_copy(
		_dependency_overrides.get("combat_runtime")
	)
	_skills_config = _dictionary_copy(_dependency_overrides.get("skills"))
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
		),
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
	_global_layer_spin.value_changed.connect(_on_global_layer_changed)


func _configure_controls() -> void:
	var level_rules: Dictionary = _progression_config.get("character_level", {})
	_level_spin.min_value = int(level_rules.get("minimum", 1))
	_level_spin.max_value = int(level_rules.get("maximum", 1))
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
	]:
		button.disabled = disabled


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)
