class_name MainController
extends Control

const DEFAULT_COMBAT_LOG_MINIMUM_HEIGHT := 120.0
const BOSS_COMBAT_LOG_MINIMUM_HEIGHT := 72.0

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CollectionStateScript = preload("res://scripts/collection/collection_state.gd")
const CombatLogFormatterScript = preload(
	"res://scripts/ui/combat_log_formatter.gd"
)
const BossMechanicPresenterScript = preload(
	"res://scripts/ui/boss_mechanic_presenter.gd"
)
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const DebugPanelScene = preload("res://scenes/ui/debug_panel.tscn")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentEvaluationServiceScript = preload(
	"res://scripts/equipment/equipment_evaluation_service.gd"
)
const EquipmentRecommendationClassifierScript = preload(
	"res://scripts/equipment/equipment_recommendation_classifier.gd"
)
const AutoSalvageServiceScript = preload(
	"res://scripts/equipment/auto_salvage_service.gd"
)
const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentInstanceSerialScript = preload(
	"res://scripts/equipment/equipment_instance_serial.gd"
)
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const LegendaryRuleActiveSetResolverScript = preload(
	"res://scripts/equipment/legendary_rule_active_set_resolver.gd"
)
const EquipmentManagerScript = preload(
	"res://scripts/equipment/equipment_manager.gd"
)
const EquipmentLockServiceScript = preload(
	"res://scripts/equipment/equipment_lock_service.gd"
)
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)
const SlotEnhancementServiceScript = preload(
	"res://scripts/equipment/slot_enhancement_service.gd"
)
const SafeCommonAutoSalvagePolicyScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_policy.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const BattleRewardResolverScript = preload(
	"res://scripts/reward/battle_reward_resolver.gd"
)
const BattleRewardSettlementServiceScript = preload(
	"res://scripts/reward/battle_reward_settlement_service.gd"
)
const CharacterProgressionServiceScript = preload(
	"res://scripts/reward/character_progression_service.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SaveServiceScript = preload("res://scripts/save/save_service.gd")
const OfflineServiceScript = preload("res://scripts/offline/offline_service.gd")
const BreakthroughServiceScript = preload(
	"res://scripts/cultivation/breakthrough_service.gd"
)
const CultivationDomainStateScript = preload(
	"res://scripts/cultivation/cultivation_domain_state.gd"
)
const CultivationRulesScript = preload(
	"res://scripts/cultivation/cultivation_rules.gd"
)
const CultivationContributionCalculatorScript = preload(
	"res://scripts/cultivation/cultivation_contribution_calculator.gd"
)
const CultivationGameplayServiceScript = preload(
	"res://scripts/cultivation/cultivation_gameplay_service.gd"
)
const CultivationTimeSettlementServiceScript = preload(
	"res://scripts/cultivation/cultivation_time_settlement_service.gd"
)
const ONLINE_CULTIVATION_SETTLEMENT_INTERVAL_SECONDS := 10.0
const ONLINE_CULTIVATION_SETTLEMENT_EPSILON := 0.000001
const AlchemyServiceScript = preload(
	"res://scripts/cultivation/alchemy_service.gd"
)
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const ProgressionMathScript = preload("res://scripts/core/progression_math.gd")
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload(
	"res://scripts/loot/loot_inventory_collector.gd"
)
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const SessionLootBridgeScript = preload(
	"res://scripts/loot/session_loot_bridge.gd"
)
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const ActiveSkillResolverScript = preload(
	"res://scripts/combat/active_skill_resolver.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const FarmingStageResolverScript = preload(
	"res://scripts/session/farming_stage_resolver.gd"
)
const ClientSettingsServiceScript = preload(
	"res://scripts/presentation/client_settings_service.gd"
)
const PresentationRuntimeAdapterScript = preload(
	"res://scripts/presentation/presentation_runtime_adapter.gd"
)
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")
const UITextCatalogScript = preload("res://scripts/ui/ui_text_catalog.gd")
const BreakthroughUIFormatterScript = preload(
	"res://scripts/ui/breakthrough_ui_formatter.gd"
)
const EquipmentPanelScene = preload("res://scenes/ui/equipment_panel.tscn")
const CavePanelScene = preload("res://scenes/ui/cave_panel.tscn")
const OfflineSummaryDialogScene = preload(
	"res://scenes/ui/offline_summary_dialog.tscn"
)

const MAX_VISIBLE_LOG_LINES := 100
const DEFAULT_PERIODIC_SAVE_INTERVAL_SECONDS := 60.0
const OFFICE_PRESENTATION_REFRESH_INTERVAL_SECONDS := 0.5
const STATIC_PRESENTATION_REFRESH_INTERVAL_SECONDS := 2.0

@export_range(10.0, 3600.0, 1.0) var periodic_save_interval_seconds: float = (
	DEFAULT_PERIODIC_SAVE_INTERVAL_SECONDS
)

@onready var _level_value: Label = %LevelValue
@onready var _realm_value: Label = %RealmValue
@onready var _profession_value: Label = %ProfessionValue
@onready var _battle_power_value: Label = %BattlePowerValue
@onready var _player_hp_label: Label = %PlayerHPLabel
@onready var _player_hp_bar: ProgressBar = %PlayerHPBar
@onready var _exp_value: Label = %ExpValue
@onready var _cultivation_value: Label = %CultivationValue
@onready var _profession_exp_value: Label = %ProfessionExpValue
@onready var _gold_value: Label = %GoldValue
@onready var _equipment_essence_label: Label = %EquipmentEssenceLabel
@onready var _equipment_essence_value: Label = %EquipmentEssenceValue
@onready var _last_reward_value: Label = %LastRewardValue
@onready var _growth_feedback_value: Label = %GrowthFeedbackValue

@onready var _region_value: Label = %RegionValue
@onready var _stage_value: Label = %StageValue
@onready var _enemy_type_value: Label = %EnemyTypeValue
@onready var _boss_mechanic_section: VBoxContainer = %BossMechanicSection
@onready var _boss_mechanic_header: Label = %BossMechanicHeader
@onready var _boss_mechanic_description: Label = %BossMechanicDescription
@onready var _boss_mechanic_state: Label = %BossMechanicState
@onready var _enemy_hp_label: Label = %EnemyHPLabel
@onready var _enemy_hp_bar: ProgressBar = %EnemyHPBar
@onready var _phase_value: Label = %PhaseValue
@onready var _progression_value: Label = %ProgressionValue
@onready var _combat_log: RichTextLabel = %CombatLog
@onready var _combat_build_value: Label = %CombatBuildValue

@onready var _dps_value: Label = %DpsValue
@onready var _battle_time_value: Label = %BattleTimeValue
@onready var _outcome_value: Label = %OutcomeValue
@onready var _basic_attack_value: Label = %BasicAttackValue
@onready var _skill_cast_value: Label = %SkillCastValue
@onready var _critical_value: Label = %CriticalValue
@onready var _highest_cleared_value: Label = %HighestClearedValue
@onready var _boss_failure_value: Label = %BossFailureValue
@onready var _breakthrough_readiness_value: Label = %BreakthroughReadinessValue
@onready var _breakthrough_materials_label: Label = %BreakthroughMaterialsLabel
@onready var _breakthrough_materials_value: Label = %BreakthroughMaterialsValue
@onready var _breakthrough_blockers_value: Label = %BreakthroughBlockersValue
@onready var _breakthrough_feedback_value: Label = %BreakthroughFeedbackValue
@onready var _breakthrough_button: Button = %BreakthroughButton

@onready var _progression_target_value: Label = %ProgressionTargetValue
@onready var _current_farming_value: Label = %CurrentFarmingValue
@onready var _farming_stage_option: OptionButton = %FarmingStageOption
@onready var _go_farming_button: Button = %GoFarmingButton
@onready var _farming_hint: Label = %FarmingHint

@onready var _presentation_panel: PanelContainer = %PresentationPanel
@onready var _office_mode_toggle: CheckButton = %OfficeModeToggle
@onready var _presentation_fps_option: OptionButton = %PresentationFpsOption
@onready var _static_presentation_toggle: CheckButton = %StaticPresentationToggle
@onready var _presentation_settings_feedback: Label = %PresentationSettingsFeedback
@onready var _static_major_event_value: Label = %StaticMajorEventValue
@onready var _office_panel: PanelContainer = %OfficePanel
@onready var _office_activity_value: Label = %OfficeActivityValue
@onready var _office_location_value: Label = %OfficeLocationValue
@onready var _office_progression_target_value: Label = %OfficeProgressionTargetValue
@onready var _office_farming_value: Label = %OfficeFarmingValue
@onready var _office_character_value: Label = %OfficeCharacterValue
@onready var _office_resources_value: Label = %OfficeResourcesValue
@onready var _office_efficiency_value: Label = %OfficeEfficiencyValue
@onready var _office_reward_value: Label = %OfficeRewardValue
@onready var _office_growth_value: Label = %OfficeGrowthValue
@onready var _office_cultivation_value: Label = %OfficeCultivationValue
@onready var _office_major_event_value: Label = %OfficeMajorEventValue
@onready var _content: HBoxContainer = $MainMargin/RootVBox/Content
@onready var _farming_panel: PanelContainer = $MainMargin/RootVBox/FarmingPanel
@onready var _cultivation_summary_panel: PanelContainer = %CultivationSummaryPanel
@onready var _cultivation_summary_line_1: Label = %CultivationSummaryLine1
@onready var _cultivation_summary_line_2: Label = %CultivationSummaryLine2
@onready var _cultivation_settlement_progress_bar: ProgressBar = (
	%CultivationSettlementProgressBar
)
@onready var _cultivation_settlement_progress_label: Label = (
	%CultivationSettlementProgressLabel
)
@onready var _controls_panel: PanelContainer = $MainMargin/RootVBox/ControlsPanel

@onready var _bottleneck_hint: Label = %BottleneckHint
@onready var _technical_reason: Label = %TechnicalReason
@onready var _runtime_error: Label = %RuntimeError
@onready var _startup_persistence_status: Label = %StartupPersistenceStatus
@onready var _profession_change_hint: Label = %ProfessionChangeHint
@onready var _start_button: Button = %StartButton
@onready var _pause_button: Button = %PauseButton
@onready var _continue_progression_button: Button = %ContinueChallengeButton
@onready var _equipment_button: Button = %EquipmentButton
@onready var _cave_button: Button = %CaveButton
@onready var _profession_option: OptionButton = %ProfessionOption
@onready var _controls_container: HBoxContainer = (
	$MainMargin/RootVBox/ControlsPanel/ControlsMargin/Controls
)

var _dependency_overrides: Dictionary = {}
var _runtime_ready: bool = false
var _initialization_error: String = ""

var _character_state
var _cultivation_state
var _collection_state
var _session_controller
var _stage_repository
var _boss_mechanic_repository
var _combat_math
var _log_formatter
var _equipment_repository
var _affix_repository
var _equipment_loadout
var _equipment_stat_aggregator
var _slot_enhancement_state
var _slot_enhancement_service
var _equipment_generator
var _equipment_inventory
var _equipment_instance_serial
var _equipment_manager
var _equipment_lock_service
var _equipment_comparison_service
var _equipment_evaluation_service
var _equipment_recommendation_classifier
var _skill_repository
var _active_skill_resolver
var _legendary_rule_active_set_resolver
var _auto_salvage_settings
var _feature_unlock_resolver
var _equipment_salvage_service
var _safe_common_auto_salvage_policy
var _auto_salvage_service
var _session_rng
var _resource_wallet
var _progression_math
var _character_progression_service
var _battle_reward_resolver
var _battle_reward_settlement_service
var _breakthrough_service
var _breakthrough_ui_formatter
var _root_loot_seed_stream
var _loot_repository
var _loot_generator
var _session_loot_bridge
var _loot_inventory_collector
var _equipment_panel
var _cave_panel
var _save_service
var _offline_service
var _cultivation_rules
var _cultivation_contribution_calculator
var _cultivation_gameplay_service
var _cultivation_time_settlement_service
var _alchemy_service
var _client_settings_service
var _presentation_runtime

var _core_stats_config: Dictionary = {}
var _progression_config: Dictionary = {}
var _equipment_config: Dictionary = {}
var _equipment_slots_config: Dictionary = {}
var _affixes_config: Dictionary = {}
var _loot_config: Dictionary = {}
var _reward_policy_config: Dictionary = {}
var _resources_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _stages_config: Dictionary = {}
var _boss_mechanics_config: Dictionary = {}
var _combat_runtime_config: Dictionary = {}
var _session_runtime_config: Dictionary = {}
var _skills_config: Dictionary = {}
var _offline_config: Dictionary = {}
var _equipment_evaluation_config: Dictionary = {}
var _cultivation_config: Dictionary = {}
var _alchemy_config: Dictionary = {}

var _visible_log_lines: Array[String] = []
var _combat_log_visual_dirty: bool = false
var _pending_profession_hint_id: String = ""
var _debug_panel
var _debug_toggle_button: Button
var _runtime_operation_error: String = ""
var _breakthrough_event_cursor: int = 0
var _breakthrough_feedback_text: String = ""
var _farming_feedback_text: String = ""
var _farming_feedback_event_sequence: int = -1
var _farming_feedback_pending_route: Dictionary = {}
var _farming_feedback_last_result: Dictionary = {}
var _farming_option_stage_numbers: Array[int] = []
var _refreshing_farming_option: bool = false
var _last_auto_salvage_feedback: Dictionary = {}
var _save_runtime: Dictionary = {}
var _persistence_enabled: bool = false
var _save_dirty: bool = false
var _save_flush_scheduled: bool = false
var _save_in_progress: bool = false
var _periodic_save_elapsed: float = 0.0
var _save_event_cursor: int = 0
var _startup_save_status: String = ""
var _startup_recovered_from_backup: bool = false
var _startup_saved_at_unix: int = 0
var _last_successful_save_anchor: int = 0
var _startup_offline_result: Dictionary = {}
var _startup_offline_summary_presented: bool = false
var _offline_summary_dialog
var _last_save_result: Dictionary = {}
var _persistence_error: String = ""
var _exit_save_attempted: bool = false
var _unix_time_provider: Callable
var _client_settings_last_result: Dictionary = {}
var _client_settings_error: String = ""
var _refreshing_presentation_controls: bool = false
var _presentation_settings_feedback_text: String = ""
var _office_event_cursor: int = 0
var _office_major_event_text: String = ""
var _pending_retained_equipment_count: int = 0
var _presentation_refresh_elapsed: float = 0.0
var _presentation_force_refresh_pending: bool = false
var _online_cultivation_elapsed: float = 0.0


func configure_for_testing(dependencies: Dictionary) -> bool:
	if is_node_ready():
		return false
	_dependency_overrides = dependencies.duplicate(false)
	return true


func _ready() -> void:
	_initialize_client_settings()
	_initialize_presentation_controls()
	set_process_unhandled_key_input(true)
	_start_button.pressed.connect(_on_start_pressed)
	_pause_button.pressed.connect(_on_pause_pressed)
	_continue_progression_button.pressed.connect(_on_continue_progression_pressed)
	_go_farming_button.pressed.connect(_on_go_farming_pressed)
	_farming_stage_option.item_selected.connect(_on_farming_stage_selected)
	_equipment_button.pressed.connect(_on_equipment_button_pressed)
	_cave_button.pressed.connect(_on_cave_button_pressed)
	_breakthrough_button.pressed.connect(_on_breakthrough_pressed)
	_profession_option.item_selected.connect(_on_profession_selected)
	_runtime_ready = _initialize_runtime()
	if _runtime_ready:
		_runtime_ready = _initialize_equipment_panel()
	if _runtime_ready:
		_runtime_ready = _initialize_cave_panel()
	set_process(_runtime_ready)
	if _runtime_ready:
		_populate_profession_options()
		_initialize_debug_tools()
		_drain_and_display_combat_events()
		refresh_from_session()
		_initialize_startup_feedback()
	else:
		_show_initialization_error()


func _process(delta: float) -> void:
	if not _runtime_ready:
		return
	_process_cultivation_time(delta)
	_session_controller.call("advance", delta)
	_process_loot_runtime()
	_observe_session_save_events()
	_process_periodic_save(delta)
	_drain_and_display_combat_events()
	_observe_presentation_events()
	_process_automatic_presentation_refresh(delta)


func _process_cultivation_time(delta: float) -> void:
	if _cultivation_time_settlement_service == null:
		return
	var elapsed := maxf(0.0, delta)
	if not is_finite(elapsed):
		_record_runtime_error("Cultivation online elapsed is invalid")
		return
	_online_cultivation_elapsed += elapsed
	if not is_finite(_online_cultivation_elapsed):
		_record_runtime_error("Cultivation online elapsed overflowed")
		return
	_refresh_online_cultivation_progress()
	var completed_intervals := floori(
		(
			_online_cultivation_elapsed
			+ ONLINE_CULTIVATION_SETTLEMENT_EPSILON
		) / ONLINE_CULTIVATION_SETTLEMENT_INTERVAL_SECONDS
	)
	if completed_intervals <= 0:
		return
	var settlement_elapsed := (
		float(completed_intervals)
		* ONLINE_CULTIVATION_SETTLEMENT_INTERVAL_SECONDS
	)
	var result_value: Variant = _cultivation_time_settlement_service.call(
		"settle_elapsed", settlement_elapsed
	)
	if typeof(result_value) != TYPE_DICTIONARY:
		_record_runtime_error("Cultivation time settlement returned an invalid result")
		return
	var result: Dictionary = result_value
	if not bool(result.get("success", false)):
		_record_runtime_error(
			"Cultivation time settlement failed: %s"
			% String(result.get("error", "unknown_error"))
		)
		return
	_online_cultivation_elapsed = maxf(
		0.0, _online_cultivation_elapsed - settlement_elapsed
	)
	if _online_cultivation_elapsed <= ONLINE_CULTIVATION_SETTLEMENT_EPSILON:
		_online_cultivation_elapsed = 0.0
	_refresh_online_cultivation_progress()
	if bool(result.get("changed", false)):
		_mark_continuous_save_dirty()


func _refresh_online_cultivation_progress() -> void:
	var displayed_elapsed := clampf(
		_online_cultivation_elapsed,
		0.0,
		ONLINE_CULTIVATION_SETTLEMENT_INTERVAL_SECONDS,
	)
	if is_instance_valid(_cultivation_settlement_progress_bar):
		_cultivation_settlement_progress_bar.max_value = (
			ONLINE_CULTIVATION_SETTLEMENT_INTERVAL_SECONDS
		)
		_cultivation_settlement_progress_bar.value = displayed_elapsed
	if is_instance_valid(_cultivation_settlement_progress_label):
		_cultivation_settlement_progress_label.text = "结算 %.1f / %.1f 秒" % [
			displayed_elapsed,
			ONLINE_CULTIVATION_SETTLEMENT_INTERVAL_SECONDS,
		]
	if _cave_panel != null:
		_cave_panel.call(
			"set_online_settlement_progress",
			displayed_elapsed,
			ONLINE_CULTIVATION_SETTLEMENT_INTERVAL_SECONDS,
		)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode != KEY_F10 and key_event.physical_keycode != KEY_F10:
		return
	toggle_office_mode()
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _exit_save_attempted:
		return
	_exit_save_attempted = true
	if _runtime_ready and _persistence_enabled:
		_save_flush_scheduled = false
		_save_runtime_now("normal_exit")


func is_runtime_ready() -> bool:
	return _runtime_ready


func get_initialization_error() -> String:
	return _initialization_error


func get_runtime_error() -> String:
	return _combined_runtime_error()


func get_persistence_error() -> String:
	return _persistence_error


func get_client_settings_snapshot() -> Dictionary:
	if not _object_has_methods(_client_settings_service, ["snapshot"]):
		return ClientSettingsServiceScript.default_snapshot()
	return _dictionary_copy(_client_settings_service.call("snapshot"))


func get_client_settings_status() -> Dictionary:
	return _client_settings_last_result.duplicate(true)


func get_client_settings_error() -> String:
	return _client_settings_error


func set_target_presentation_fps(target_fps: int) -> Dictionary:
	var result := _request_client_settings_change(
		"set_target_presentation_fps", [target_fps], true
	)
	_handle_presentation_settings_result(result, false)
	return result


func set_static_presentation_enabled(enabled: bool) -> Dictionary:
	var result := _request_client_settings_change(
		"set_static_presentation_enabled", [enabled]
	)
	_handle_presentation_settings_result(result, true)
	return result


func set_office_mode_enabled(enabled: bool) -> Dictionary:
	var result := _request_client_settings_change(
		"set_office_mode_enabled", [enabled]
	)
	_handle_presentation_settings_result(result, true)
	return result


func toggle_office_mode() -> Dictionary:
	var result := _request_client_settings_change("toggle_office_mode")
	_handle_presentation_settings_result(result, true)
	return result


func get_startup_save_status() -> String:
	return _startup_save_status


func was_startup_recovered_from_backup() -> bool:
	return _startup_recovered_from_backup


func get_startup_saved_at_unix() -> int:
	return _startup_saved_at_unix


func get_last_successful_save_anchor() -> int:
	return _last_successful_save_anchor


func get_startup_offline_result() -> Dictionary:
	return _startup_offline_result.duplicate(true)


func get_startup_persistence_feedback() -> String:
	if not is_instance_valid(_startup_persistence_status):
		return ""
	return _startup_persistence_status.text


func get_last_save_result() -> Dictionary:
	return _last_save_result.duplicate(true)


func is_save_dirty() -> bool:
	return _save_dirty


func get_visible_log_lines() -> Array[String]:
	return _visible_log_lines.duplicate()


func get_last_auto_salvage_feedback() -> Dictionary:
	return _last_auto_salvage_feedback.duplicate(true)


func clear_visible_combat_log() -> void:
	_visible_log_lines.clear()
	_update_combat_log_text()


func consume_combat_event_envelopes(envelopes: Array) -> void:
	if _log_formatter == null or not _log_formatter.has_method("format_envelope"):
		return
	var appended_line := false
	for envelope_value in envelopes:
		if typeof(envelope_value) != TYPE_DICTIONARY:
			continue
		var envelope: Dictionary = (envelope_value as Dictionary).duplicate(true)
		_handle_profession_hint_event(envelope)
		var line := String(
			_log_formatter.call("format_envelope", envelope)
		)
		if line.is_empty():
			continue
		_visible_log_lines.append(line)
		appended_line = true
	while _visible_log_lines.size() > MAX_VISIBLE_LOG_LINES:
		_visible_log_lines.pop_front()
	if not appended_line:
		return
	_combat_log_visual_dirty = true
	_flush_combat_log_visual_if_allowed()


func refresh_from_session() -> void:
	if not _runtime_ready:
		return
	var session_state := _dictionary_copy(_session_controller.call("get_state"))
	var combat_state := _dictionary_copy(
		_session_controller.call("get_current_combat_state")
	)
	var character_snapshot := _dictionary_copy(_character_state.call("to_dictionary"))
	var final_stats: Dictionary = _calculate_final_stats()
	var stage_number := int(session_state.get("current_stage_number", 0))
	var stage := _dictionary_copy(_stage_repository.call("get_stage", stage_number))
	var last_result := _dictionary_copy(session_state.get("last_combat_result"))
	var breakthrough_evaluation := _dictionary_copy(
		_session_controller.call("evaluate_breakthrough")
	)
	_consume_breakthrough_events()
	_observe_presentation_events()

	_refresh_player_panel(
		character_snapshot,
		final_stats,
		combat_state,
		last_result,
		session_state,
		breakthrough_evaluation,
	)
	_refresh_encounter_panel(session_state, combat_state, stage, last_result)
	_refresh_statistics_panel(session_state, combat_state, last_result)
	_refresh_breakthrough_panel(breakthrough_evaluation, session_state)
	var resolved_farming := _refresh_farming_panel(session_state, last_result)
	_refresh_office_panel(
		session_state,
		stage,
		character_snapshot,
		last_result,
		breakthrough_evaluation,
		resolved_farming,
	)
	_refresh_static_major_event_surface(session_state)
	_refresh_controls(session_state)
	_refresh_cultivation_summary(character_snapshot)
	_refresh_combat_build(character_snapshot, combat_state)
	_refresh_equipment_panel()
	_refresh_cave_panel()
	_refresh_runtime_error()
	_refresh_presentation_controls_and_layout()
	_flush_combat_log_visual_if_allowed()
	_complete_full_presentation_refresh()


func _initialize_client_settings() -> void:
	var settings_path := String(
		_dependency_overrides.get(
			"client_settings_path",
			ClientSettingsServiceScript.DEFAULT_SETTINGS_PATH,
		)
	)
	_client_settings_service = _dependency_overrides.get(
		"client_settings_service"
	)
	if not _object_has_methods(
		_client_settings_service,
		[
			"load",
			"snapshot",
			"set_office_mode_enabled",
			"toggle_office_mode",
			"set_target_presentation_fps",
			"set_static_presentation_enabled",
		],
	):
		if _client_settings_service != null:
			_client_settings_error = "Client Settings 依赖无效，已使用安全默认"
		_client_settings_service = ClientSettingsServiceScript.new(settings_path)
	_presentation_runtime = _dependency_overrides.get(
		"presentation_runtime"
	)
	if not _object_has_methods(
		_presentation_runtime, ["set_target_presentation_fps"]
	):
		if _presentation_runtime != null:
			_append_client_settings_error("Presentation runtime 依赖无效")
		_presentation_runtime = PresentationRuntimeAdapterScript.new()

	var load_value: Variant = _client_settings_service.call("load")
	if typeof(load_value) != TYPE_DICTIONARY:
		_append_client_settings_error("Client Settings 读取结果无效，已使用安全默认")
		_client_settings_service = ClientSettingsServiceScript.new(settings_path)
		load_value = _client_settings_service.call("load")
	_client_settings_last_result = _dictionary_copy(load_value)
	var load_error := String(_client_settings_last_result.get("error", ""))
	if not load_error.is_empty():
		_append_client_settings_error(load_error)
	var settings_snapshot := get_client_settings_snapshot()
	if not _valid_client_settings_snapshot(settings_snapshot):
		_append_client_settings_error("Client Settings snapshot 无效，已使用安全默认")
		_client_settings_service = ClientSettingsServiceScript.new(settings_path)
		_client_settings_service.call("load")
		settings_snapshot = get_client_settings_snapshot()
	_apply_target_presentation_fps(
		int(
			settings_snapshot.get(
				ClientSettingsServiceScript.TARGET_FPS_KEY,
				ClientSettingsServiceScript.default_snapshot()[
					ClientSettingsServiceScript.TARGET_FPS_KEY
				],
			)
		)
	)


func _initialize_presentation_controls() -> void:
	_refreshing_presentation_controls = true
	_presentation_fps_option.clear()
	for target_fps in ClientSettingsServiceScript.ALLOWED_PRESENTATION_FPS:
		var item_index := _presentation_fps_option.item_count
		_presentation_fps_option.add_item("%d FPS" % target_fps)
		_presentation_fps_option.set_item_metadata(item_index, target_fps)
	_refreshing_presentation_controls = false
	_office_mode_toggle.toggled.connect(_on_office_mode_toggled)
	_presentation_fps_option.item_selected.connect(
		_on_presentation_fps_selected
	)
	_static_presentation_toggle.toggled.connect(
		_on_static_presentation_toggled
	)
	if not _client_settings_error.is_empty():
		_presentation_settings_feedback_text = (
			"本机显示设置已使用安全默认值"
		)
	_refresh_presentation_controls_and_layout()


func _refresh_presentation_controls_and_layout() -> void:
	var snapshot := get_client_settings_snapshot()
	if not _valid_client_settings_snapshot(snapshot):
		snapshot = ClientSettingsServiceScript.default_snapshot()
	var office_enabled := bool(
		snapshot[ClientSettingsServiceScript.OFFICE_MODE_KEY]
	)
	var static_enabled := bool(
		snapshot[ClientSettingsServiceScript.STATIC_PRESENTATION_KEY]
	)
	var target_fps := int(
		snapshot[ClientSettingsServiceScript.TARGET_FPS_KEY]
	)
	_refreshing_presentation_controls = true
	_office_mode_toggle.button_pressed = office_enabled
	_static_presentation_toggle.button_pressed = static_enabled
	_select_presentation_fps_option(target_fps)
	_refreshing_presentation_controls = false
	_presentation_panel.visible = true
	_office_panel.visible = office_enabled
	_content.visible = not office_enabled
	_farming_panel.visible = not office_enabled
	_cultivation_summary_panel.visible = not office_enabled
	_controls_panel.visible = not office_enabled
	_presentation_settings_feedback.text = (
		_presentation_settings_feedback_text
	)
	_presentation_settings_feedback.visible = not (
		_presentation_settings_feedback_text.is_empty()
	)


func _select_presentation_fps_option(target_fps: int) -> void:
	for item_index in range(_presentation_fps_option.item_count):
		if int(
			_presentation_fps_option.get_item_metadata(item_index)
		) == target_fps:
			_presentation_fps_option.select(item_index)
			return


func _handle_presentation_settings_result(
	result: Dictionary,
	immediate_full_refresh_on_change: bool,
) -> void:
	if result.is_empty():
		_presentation_settings_feedback_text = "显示设置未更新"
	elif (
		bool(result.get("accepted", false))
		and bool(result.get("changed", false))
		and not bool(result.get("persisted", false))
	):
		_presentation_settings_feedback_text = "本机显示设置未保存"
	elif not bool(result.get("accepted", false)):
		_presentation_settings_feedback_text = "显示设置未更新"
	elif not String(result.get("error", "")).is_empty():
		_presentation_settings_feedback_text = "本机显示设置未完全应用"
	elif bool(result.get("changed", false)):
		_presentation_settings_feedback_text = "本机显示设置已保存"
	else:
		_presentation_settings_feedback_text = ""
	_refresh_presentation_controls_and_layout()
	if not (
		bool(result.get("accepted", false))
		and bool(result.get("changed", false))
	):
		return
	_reset_presentation_refresh_accumulator()
	if immediate_full_refresh_on_change and _runtime_ready:
		refresh_from_session()


func _process_automatic_presentation_refresh(delta: float) -> void:
	_presentation_refresh_elapsed += maxf(0.0, delta)
	var interval_seconds := _automatic_presentation_refresh_interval_seconds()
	var refresh_due := _presentation_force_refresh_pending
	if interval_seconds <= 0.0:
		refresh_due = true
	elif (
		_presentation_refresh_elapsed > interval_seconds
		or is_equal_approx(_presentation_refresh_elapsed, interval_seconds)
	):
		refresh_due = true
	if refresh_due:
		refresh_from_session()


func _automatic_presentation_refresh_interval_seconds() -> float:
	var snapshot := get_client_settings_snapshot()
	if not _valid_client_settings_snapshot(snapshot):
		snapshot = ClientSettingsServiceScript.default_snapshot()
	if bool(snapshot[ClientSettingsServiceScript.STATIC_PRESENTATION_KEY]):
		return STATIC_PRESENTATION_REFRESH_INTERVAL_SECONDS
	if bool(snapshot[ClientSettingsServiceScript.OFFICE_MODE_KEY]):
		return OFFICE_PRESENTATION_REFRESH_INTERVAL_SECONDS
	return 0.0


func _request_immediate_presentation_refresh() -> void:
	_presentation_force_refresh_pending = true


func _reset_presentation_refresh_accumulator() -> void:
	_presentation_refresh_elapsed = 0.0


func _complete_full_presentation_refresh() -> void:
	_reset_presentation_refresh_accumulator()
	_presentation_force_refresh_pending = false


func _observe_presentation_events() -> void:
	_consume_office_major_events()
	_consume_pending_retained_equipment_event()


func _on_office_mode_toggled(enabled: bool) -> void:
	if _refreshing_presentation_controls:
		return
	set_office_mode_enabled(enabled)


func _on_presentation_fps_selected(item_index: int) -> void:
	if (
		_refreshing_presentation_controls
		or item_index < 0
		or item_index >= _presentation_fps_option.item_count
	):
		return
	set_target_presentation_fps(
		int(_presentation_fps_option.get_item_metadata(item_index))
	)


func _on_static_presentation_toggled(enabled: bool) -> void:
	if _refreshing_presentation_controls:
		return
	set_static_presentation_enabled(enabled)


func _request_client_settings_change(
	method_name: String,
	arguments: Array = [],
	apply_target_fps: bool = false,
) -> Dictionary:
	if not _object_has_methods(_client_settings_service, [method_name]):
		return _client_settings_request_failure(
			"Client Settings 修改入口不可用"
		)
	var result_value: Variant = _client_settings_service.callv(
		method_name, arguments
	)
	if typeof(result_value) != TYPE_DICTIONARY:
		return _client_settings_request_failure(
			"Client Settings 修改结果无效"
		)
	var result := _dictionary_copy(result_value)
	_client_settings_last_result = result.duplicate(true)
	_client_settings_error = String(result.get("error", ""))
	if (
		apply_target_fps
		and bool(result.get("accepted", false))
		and bool(result.get("changed", false))
	):
		var snapshot := get_client_settings_snapshot()
		var runtime_applied := _apply_target_presentation_fps(
			int(snapshot[ClientSettingsServiceScript.TARGET_FPS_KEY])
		)
		result["runtime_applied"] = runtime_applied
		if not runtime_applied:
			_append_client_settings_error("Presentation FPS 应用失败")
	_client_settings_last_result = result.duplicate(true)
	return result


func _apply_target_presentation_fps(target_fps: int) -> bool:
	if not _object_has_methods(
		_presentation_runtime, ["set_target_presentation_fps"]
	):
		_append_client_settings_error("Presentation runtime 不可用")
		return false
	var result_value: Variant = _presentation_runtime.call(
		"set_target_presentation_fps", target_fps
	)
	if typeof(result_value) == TYPE_BOOL and not bool(result_value):
		return false
	return true


func _valid_client_settings_snapshot(snapshot: Dictionary) -> bool:
	for key in [
		ClientSettingsServiceScript.OFFICE_MODE_KEY,
		ClientSettingsServiceScript.TARGET_FPS_KEY,
		ClientSettingsServiceScript.STATIC_PRESENTATION_KEY,
	]:
		if not snapshot.has(key):
			return false
	if typeof(snapshot[ClientSettingsServiceScript.OFFICE_MODE_KEY]) != TYPE_BOOL:
		return false
	if (
		typeof(snapshot[ClientSettingsServiceScript.STATIC_PRESENTATION_KEY])
		!= TYPE_BOOL
	):
		return false
	var fps_value: Variant = snapshot[
		ClientSettingsServiceScript.TARGET_FPS_KEY
	]
	return (
		typeof(fps_value) == TYPE_INT
		and int(fps_value)
		in ClientSettingsServiceScript.ALLOWED_PRESENTATION_FPS
	)


func _client_settings_request_failure(error: String) -> Dictionary:
	_client_settings_error = error
	_client_settings_last_result = {
		"accepted": false,
		"changed": false,
		"persisted": false,
		"status": "non_fatal_failure",
		"error": error,
		"snapshot": get_client_settings_snapshot(),
	}
	return _client_settings_last_result.duplicate(true)


func _append_client_settings_error(error: String) -> void:
	if error.is_empty():
		return
	if _client_settings_error.is_empty():
		_client_settings_error = error
	elif not _client_settings_error.contains(error):
		_client_settings_error += "；" + error


func _initialize_runtime() -> bool:
	_configure_persistence_options()
	if _uses_runtime_dependency_overrides():
		if not _initialize_from_overrides():
			return false
		if _save_service != null:
			return _initialize_persistence()
		return true

	var balance_repository = BalanceRepositoryScript.new()
	if not balance_repository.load_from_directory():
		_initialization_error = balance_repository.get_error_report()
		return false
	_core_stats_config = balance_repository.get_config("core_stats")
	_progression_config = balance_repository.get_config("progression")
	_equipment_config = balance_repository.get_config("equipment")
	_equipment_slots_config = balance_repository.get_config("equipment_slots")
	_affixes_config = balance_repository.get_config("affixes")
	_loot_config = balance_repository.get_config("loot")
	_reward_policy_config = balance_repository.get_config("reward_policy")
	_resources_config = balance_repository.get_config("resources")
	_professions_config = balance_repository.get_config("professions")
	_stages_config = balance_repository.get_config("stages")
	_boss_mechanics_config = balance_repository.get_config("boss_mechanics")
	_combat_runtime_config = balance_repository.get_config("combat_runtime")
	_session_runtime_config = balance_repository.get_config("session_runtime")
	_skills_config = balance_repository.get_config("skills")
	_offline_config = balance_repository.get_config("offline")
	_cultivation_config = balance_repository.get_config("cultivation_domain")
	_alchemy_config = balance_repository.get_config("alchemy")
	_equipment_evaluation_config = balance_repository.get_config(
		"equipment_evaluation"
	)

	var initial_profession_id := _first_profession_id()
	if initial_profession_id.is_empty():
		_initialization_error = "没有可用职业配置"
		return false
	_character_state = CharacterStateScript.create_default(
		_core_stats_config,
		_progression_config,
		_equipment_slots_config,
		initial_profession_id,
	)
	_equipment_repository = EquipmentRepositoryScript.new(
		_equipment_config, _equipment_slots_config
	)
	_affix_repository = AffixRepositoryScript.new(_affixes_config)
	if not _equipment_repository.is_valid() or not _affix_repository.is_valid():
		_initialization_error = "装备配置无效"
		var equipment_errors := String(_equipment_repository.get_error_report())
		var affix_errors := String(_affix_repository.get_error_report())
		if not equipment_errors.is_empty():
			_initialization_error += "\n" + equipment_errors
		if not affix_errors.is_empty():
			_initialization_error += "\n" + affix_errors
		return false
	_collection_state = CollectionStateScript.new(
		_affix_repository.get_legendary_rule_ids()
	)
	_cultivation_state = CultivationDomainStateScript.new(
		_cultivation_config, _alchemy_config
	)
	if not _collection_state.is_valid() or not _cultivation_state.is_valid():
		_initialization_error = "M11 长期状态配置无效"
		return false
	_equipment_loadout = EquipmentLoadoutScript.new()
	_slot_enhancement_state = SlotEnhancementStateScript.new(
		_equipment_slots_config
	)
	_equipment_stat_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository,
		_affix_repository,
		_slot_enhancement_state,
	)
	if not _equipment_stat_aggregator.is_valid():
		_initialization_error = "装备属性聚合器初始化失败"
		return false
	_equipment_inventory = EquipmentInventoryScript.new()
	_equipment_manager = EquipmentManagerScript.new(
		{
			"inventory": _equipment_inventory,
			"loadout": _equipment_loadout,
			"equipment_repository": _equipment_repository,
		}
	)
	_stage_repository = StageRepositoryScript.new(_stages_config)
	_boss_mechanic_repository = BossMechanicRepositoryScript.new(
		_boss_mechanics_config
	)
	_combat_math = CombatMathScript.new(_core_stats_config)
	_skill_repository = SkillRepositoryScript.new(_skills_config)
	_session_rng = GameRNGScript.new(_create_session_seed())
	_resource_wallet = ResourceWalletScript.new(_resources_config)
	_feature_unlock_resolver = FeatureUnlockResolverScript.new(
		_progression_config
	)
	_active_skill_resolver = ActiveSkillResolverScript.new(
		{
			"skill_repository": _skill_repository,
			"feature_unlock_resolver": _feature_unlock_resolver,
		}
	)
	_legendary_rule_active_set_resolver = LegendaryRuleActiveSetResolverScript.new(
		{
			"equipment_loadout": _equipment_loadout,
			"feature_unlock_resolver": _feature_unlock_resolver,
			"affix_repository": _affix_repository,
		}
	)
	_cultivation_rules = CultivationRulesScript.new(
		_cultivation_config, _alchemy_config, _progression_config
	)
	_cultivation_contribution_calculator = (
		CultivationContributionCalculatorScript.new(_cultivation_rules)
	)
	_character_progression_service = CharacterProgressionServiceScript.new(
		_core_stats_config,
		_progression_config,
		_professions_config,
	)
	_battle_reward_resolver = BattleRewardResolverScript.new(
		_reward_policy_config
	)
	_battle_reward_settlement_service = BattleRewardSettlementServiceScript.new(
		_battle_reward_resolver,
		_character_progression_service,
		_resource_wallet,
	)
	_breakthrough_service = BreakthroughServiceScript.new(_progression_config)
	_session_controller = BattleSessionControllerScript.new(
		{
			"character_state": _character_state,
			"core_stats": _core_stats_config,
			"professions": _professions_config,
			"combat_runtime": _combat_runtime_config,
			"session_runtime": _session_runtime_config,
			"stage_repository": _stage_repository,
			"boss_mechanic_repository": _boss_mechanic_repository,
			"enemy_factory": EnemyFactoryScript.new(
				_combat_runtime_config, _boss_mechanic_repository
			),
			"skill_repository": _skill_repository,
			"active_skill_resolver": _active_skill_resolver,
			"legendary_rule_active_set_resolver": (
				_legendary_rule_active_set_resolver
			),
			"session_rng": _session_rng,
			"equipment_loadout": _equipment_loadout,
			"equipment_stat_aggregator": _equipment_stat_aggregator,
			"slot_enhancement_state": _slot_enhancement_state,
			"cultivation_state": _cultivation_state,
			"cultivation_contribution_calculator": (
				_cultivation_contribution_calculator
			),
			"reward_settlement_service": _battle_reward_settlement_service,
			"breakthrough_service": _breakthrough_service,
			"resource_wallet": _resource_wallet,
		}
	)
	_cultivation_gameplay_service = CultivationGameplayServiceScript.new(
		{
			"character_state": _character_state,
			"cultivation_state": _cultivation_state,
			"wallet": _resource_wallet,
			"rules": _cultivation_rules,
			"active_battle_query": Callable(_session_controller, "has_active_battle"),
		}
	)
	_alchemy_service = AlchemyServiceScript.new(
		{
			"character_state": _character_state,
			"cultivation_state": _cultivation_state,
			"wallet": _resource_wallet,
			"rules": _cultivation_rules,
			"feature_unlock_resolver": _feature_unlock_resolver,
			"character_progression_service": _character_progression_service,
		}
	)
	_cultivation_time_settlement_service = (
		CultivationTimeSettlementServiceScript.new(
			{
				"character_state": _character_state,
				"cultivation_state": _cultivation_state,
				"wallet": _resource_wallet,
				"rules": _cultivation_rules,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"character_progression_service": _character_progression_service,
			}
		)
	)
	_loot_repository = LootRepositoryScript.new(_loot_config)
	_equipment_generator = EquipmentGeneratorScript.new(
		_equipment_repository, _affix_repository
	)
	if not _loot_repository.is_valid() or not _equipment_generator.is_valid():
		_initialization_error = "掉落配置或装备生成器无效"
		var loot_errors := String(_loot_repository.get_error_report())
		if not loot_errors.is_empty():
			_initialization_error += "\n" + loot_errors
		return false
	_root_loot_seed_stream = GameRNGScript.new(_create_loot_seed())
	_equipment_instance_serial = EquipmentInstanceSerialScript.new()
	_loot_generator = LootGeneratorScript.new(
		{
			"loot_repository": _loot_repository,
			"equipment_repository": _equipment_repository,
			"equipment_generator": _equipment_generator,
			"stage_repository": _stage_repository,
			"root_loot_seed_stream": _root_loot_seed_stream,
			"instance_id_factory": Callable(_equipment_instance_serial, "next_id"),
		}
	)
	_session_loot_bridge = SessionLootBridgeScript.new(
		{
			"session_controller": _session_controller,
			"loot_generator": _loot_generator,
		}
	)
	_loot_inventory_collector = LootInventoryCollectorScript.new(
		{
			"session_loot_bridge": _session_loot_bridge,
			"inventory": _equipment_inventory,
			"loadout": _equipment_loadout,
			"equipment_repository": _equipment_repository,
			"collection_state": _collection_state,
		}
	)
	_auto_salvage_settings = AutoSalvageSettingsScript.new()
	_slot_enhancement_service = SlotEnhancementServiceScript.new(
		{
			"equipment_repository": _equipment_repository,
			"feature_unlock_resolver": _feature_unlock_resolver,
			"character_state": _character_state,
			"slot_enhancement_state": _slot_enhancement_state,
			"wallet": _resource_wallet,
		}
	)
	_equipment_salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": _equipment_inventory,
			"loadout": _equipment_loadout,
			"wallet": _resource_wallet,
			"equipment_repository": _equipment_repository,
		}
	)
	_equipment_lock_service = EquipmentLockServiceScript.new(
		{
			"inventory": _equipment_inventory,
			"loadout": _equipment_loadout,
		}
	)
	_safe_common_auto_salvage_policy = SafeCommonAutoSalvagePolicyScript.new(
		_equipment_repository
	)
	_equipment_comparison_service = EquipmentComparisonServiceScript.new(
		{
			"character_state": _character_state,
			"equipment_loadout": _equipment_loadout,
			"equipment_repository": _equipment_repository,
			"affix_repository": _affix_repository,
			"equipment_stat_aggregator": _equipment_stat_aggregator,
			"slot_enhancement_state": _slot_enhancement_state,
			"core_stats": _core_stats_config,
			"professions": _professions_config,
			"combat_math": _combat_math,
			"cultivation_state": _cultivation_state,
			"cultivation_contribution_calculator": (
				_cultivation_contribution_calculator
			),
		}
	)
	_equipment_evaluation_service = EquipmentEvaluationServiceScript.new(
		{
			"character_state": _character_state,
			"equipment_comparison_service": _equipment_comparison_service,
			"combat_math": _combat_math,
			"skill_repository": _skill_repository,
			"feature_unlock_resolver": _feature_unlock_resolver,
			"equipment_loadout": _equipment_loadout,
			"affix_repository": _affix_repository,
			"equipment_evaluation": _equipment_evaluation_config,
		}
	)
	_equipment_recommendation_classifier = (
		EquipmentRecommendationClassifierScript.new(
			_equipment_evaluation_config
		)
	)
	_auto_salvage_service = AutoSalvageServiceScript.new(
		{
			"settings": _auto_salvage_settings,
			"feature_unlock_resolver": _feature_unlock_resolver,
			"character_state": _character_state,
			"inventory": _equipment_inventory,
			"loadout": _equipment_loadout,
			"equipment_repository": _equipment_repository,
			"policy": _safe_common_auto_salvage_policy,
			"salvage_service": _equipment_salvage_service,
			"evaluation_service": _equipment_evaluation_service,
			"recommendation_classifier": _equipment_recommendation_classifier,
		}
	)
	_offline_service = _dependency_overrides.get("offline_service")
	if _dependency_overrides.has("cultivation_rules"):
		_cultivation_rules = _dependency_overrides["cultivation_rules"]
	if _dependency_overrides.has("cultivation_contribution_calculator"):
		_cultivation_contribution_calculator = _dependency_overrides[
			"cultivation_contribution_calculator"
		]
	if _dependency_overrides.has("cultivation_gameplay_service"):
		_cultivation_gameplay_service = _dependency_overrides[
			"cultivation_gameplay_service"
		]
	if _dependency_overrides.has("cultivation_time_settlement_service"):
		_cultivation_time_settlement_service = _dependency_overrides[
			"cultivation_time_settlement_service"
		]
	if _dependency_overrides.has("alchemy_service"):
		_alchemy_service = _dependency_overrides["alchemy_service"]
	if _offline_service == null:
		_offline_service = OfflineServiceScript.new(
			{
				"offline_config": _offline_config,
				"core_stats": _core_stats_config,
				"professions": _professions_config,
				"combat_runtime": _combat_runtime_config,
				"session_runtime": _session_runtime_config,
				"character_state": _character_state,
				"progression_source": _session_controller,
				"stage_repository": _stage_repository,
				"enemy_factory": EnemyFactoryScript.new(_combat_runtime_config),
				"skill_repository": _skill_repository,
				"active_skill_resolver": _active_skill_resolver,
				"legendary_rule_active_set_resolver": (
					_legendary_rule_active_set_resolver
				),
				"equipment_loadout": _equipment_loadout,
				"equipment_stat_aggregator": _equipment_stat_aggregator,
				"reward_resolver": _battle_reward_resolver,
				"character_progression_service": _character_progression_service,
				"wallet": _resource_wallet,
				"loot_repository": _loot_repository,
				"equipment_repository": _equipment_repository,
				"equipment_generator": _equipment_generator,
				"equipment_inventory": _equipment_inventory,
				"collection_state": _collection_state,
				"equipment_instance_serial": _equipment_instance_serial,
				"auto_salvage_service": _auto_salvage_service,
				"cultivation_state": _cultivation_state,
				"cultivation_contribution_calculator": (
					_cultivation_contribution_calculator
				),
			}
		)
	_log_formatter = CombatLogFormatterScript.new(
		_skills_config, _boss_mechanics_config
	)
	_progression_math = ProgressionMathScript.new(_progression_config)
	_breakthrough_ui_formatter = BreakthroughUIFormatterScript.new(
		_progression_config, _resources_config
	)
	if not _validate_runtime_dependencies():
		return false
	_save_service = _dependency_overrides.get("save_service")
	if _save_service == null:
		_save_service = SaveServiceScript.new(_save_service_dependencies())
	return _initialize_persistence()


func _initialize_from_overrides() -> bool:
	_character_state = _dependency_overrides.get("character_state")
	_session_controller = _dependency_overrides.get("session_controller")
	_stage_repository = _dependency_overrides.get("stage_repository")
	_core_stats_config = _dictionary_copy(_dependency_overrides.get("core_stats"))
	_progression_config = _dictionary_copy(_dependency_overrides.get("progression"))
	_equipment_config = _dictionary_copy(_dependency_overrides.get("equipment"))
	_equipment_slots_config = _dictionary_copy(
		_dependency_overrides.get("equipment_slots")
	)
	_affixes_config = _dictionary_copy(_dependency_overrides.get("affixes"))
	_loot_config = _dictionary_copy(_dependency_overrides.get("loot"))
	_reward_policy_config = _dictionary_copy(
		_dependency_overrides.get("reward_policy")
	)
	_resources_config = _dictionary_copy(_dependency_overrides.get("resources"))
	_professions_config = _dictionary_copy(_dependency_overrides.get("professions"))
	_stages_config = _dictionary_copy(_dependency_overrides.get("stages"))
	_boss_mechanics_config = _dictionary_copy(
		_dependency_overrides.get("boss_mechanics")
	)
	_combat_runtime_config = _dictionary_copy(
		_dependency_overrides.get("combat_runtime")
	)
	_session_runtime_config = _dictionary_copy(
		_dependency_overrides.get("session_runtime")
	)
	_skills_config = _dictionary_copy(_dependency_overrides.get("skills"))
	_offline_config = _dictionary_copy(_dependency_overrides.get("offline"))
	_cultivation_config = _dictionary_copy(
		_dependency_overrides.get("cultivation_domain")
	)
	_alchemy_config = _dictionary_copy(_dependency_overrides.get("alchemy"))
	_equipment_evaluation_config = _dictionary_copy(
		_dependency_overrides.get("equipment_evaluation")
	)
	_equipment_repository = _dependency_overrides.get("equipment_repository")
	_affix_repository = _dependency_overrides.get("affix_repository")
	_cultivation_state = _dependency_overrides.get("cultivation_state")
	_collection_state = _dependency_overrides.get("collection_state")
	_equipment_loadout = _dependency_overrides.get("equipment_loadout")
	_equipment_stat_aggregator = _dependency_overrides.get(
		"equipment_stat_aggregator"
	)
	_slot_enhancement_state = _dependency_overrides.get(
		"slot_enhancement_state"
	)
	_slot_enhancement_service = _dependency_overrides.get(
		"slot_enhancement_service"
	)
	_equipment_generator = _dependency_overrides.get("equipment_generator")
	_equipment_inventory = _dependency_overrides.get("equipment_inventory")
	_equipment_instance_serial = _dependency_overrides.get(
		"equipment_instance_serial"
	)
	_equipment_manager = _dependency_overrides.get("equipment_manager")
	_equipment_lock_service = _dependency_overrides.get("equipment_lock_service")
	_equipment_comparison_service = _dependency_overrides.get(
		"equipment_comparison_service"
	)
	_equipment_evaluation_service = _dependency_overrides.get(
		"equipment_evaluation_service"
	)
	_equipment_recommendation_classifier = _dependency_overrides.get(
		"equipment_recommendation_classifier"
	)
	_boss_mechanic_repository = _dependency_overrides.get(
		"boss_mechanic_repository"
	)
	_skill_repository = _dependency_overrides.get("skill_repository")
	_active_skill_resolver = _dependency_overrides.get("active_skill_resolver")
	_legendary_rule_active_set_resolver = _dependency_overrides.get(
		"legendary_rule_active_set_resolver"
	)
	_session_rng = _dependency_overrides.get("session_rng")
	_resource_wallet = _dependency_overrides.get("resource_wallet")
	_character_progression_service = _dependency_overrides.get(
		"character_progression_service"
	)
	_battle_reward_resolver = _dependency_overrides.get(
		"battle_reward_resolver"
	)
	_battle_reward_settlement_service = _dependency_overrides.get(
		"battle_reward_settlement_service"
	)
	_breakthrough_service = _dependency_overrides.get("breakthrough_service")
	_root_loot_seed_stream = _dependency_overrides.get("root_loot_seed_stream")
	_loot_repository = _dependency_overrides.get("loot_repository")
	_loot_generator = _dependency_overrides.get("loot_generator")
	_session_loot_bridge = _dependency_overrides.get("session_loot_bridge")
	_loot_inventory_collector = _dependency_overrides.get(
		"loot_inventory_collector"
	)
	_save_service = _dependency_overrides.get("save_service")
	_offline_service = _dependency_overrides.get("offline_service")
	_cultivation_rules = _dependency_overrides.get("cultivation_rules")
	_cultivation_contribution_calculator = _dependency_overrides.get(
		"cultivation_contribution_calculator"
	)
	_cultivation_gameplay_service = _dependency_overrides.get(
		"cultivation_gameplay_service"
	)
	_cultivation_time_settlement_service = _dependency_overrides.get(
		"cultivation_time_settlement_service"
	)
	_alchemy_service = _dependency_overrides.get("alchemy_service")
	_auto_salvage_settings = _dependency_overrides.get("auto_salvage_settings")
	_feature_unlock_resolver = _dependency_overrides.get("feature_unlock_resolver")
	_equipment_salvage_service = _dependency_overrides.get(
		"equipment_salvage_service"
	)
	_safe_common_auto_salvage_policy = _dependency_overrides.get(
		"safe_common_auto_salvage_policy"
	)
	_auto_salvage_service = _dependency_overrides.get("auto_salvage_service")
	if _feature_unlock_resolver == null and not _progression_config.is_empty():
		_feature_unlock_resolver = FeatureUnlockResolverScript.new(
			_progression_config
		)
	if (
		_collection_state == null
		and _object_has_method(_affix_repository, "get_legendary_rule_ids")
	):
		_collection_state = CollectionStateScript.new(
			_affix_repository.call("get_legendary_rule_ids")
		)
	if (
		_cultivation_state == null
		and not _cultivation_config.is_empty()
		and not _alchemy_config.is_empty()
	):
		_cultivation_state = CultivationDomainStateScript.new(
			_cultivation_config, _alchemy_config
		)
	if (
		_cultivation_rules == null
		and not _cultivation_config.is_empty()
		and not _alchemy_config.is_empty()
		and not _progression_config.is_empty()
	):
		_cultivation_rules = CultivationRulesScript.new(
			_cultivation_config, _alchemy_config, _progression_config
		)
	if _cultivation_contribution_calculator == null and _cultivation_rules != null:
		_cultivation_contribution_calculator = (
			CultivationContributionCalculatorScript.new(_cultivation_rules)
		)
	if (
		_cultivation_gameplay_service == null
		and _character_state != null
		and _cultivation_state != null
		and _resource_wallet != null
		and _cultivation_rules != null
		and _session_controller != null
	):
		_cultivation_gameplay_service = CultivationGameplayServiceScript.new(
			{
				"character_state": _character_state,
				"cultivation_state": _cultivation_state,
				"wallet": _resource_wallet,
				"rules": _cultivation_rules,
				"active_battle_query": Callable(
					_session_controller, "has_active_battle"
				),
			}
		)
	if (
		_alchemy_service == null
		and _character_state != null
		and _cultivation_state != null
		and _resource_wallet != null
		and _cultivation_rules != null
		and _feature_unlock_resolver != null
		and _character_progression_service != null
	):
		_alchemy_service = AlchemyServiceScript.new(
			{
				"character_state": _character_state,
				"cultivation_state": _cultivation_state,
				"wallet": _resource_wallet,
				"rules": _cultivation_rules,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"character_progression_service": _character_progression_service,
			}
		)
	if (
		_cultivation_time_settlement_service == null
		and _character_state != null
		and _cultivation_state != null
		and _resource_wallet != null
		and _cultivation_rules != null
		and _feature_unlock_resolver != null
		and _character_progression_service != null
	):
		_cultivation_time_settlement_service = (
			CultivationTimeSettlementServiceScript.new(
				{
					"character_state": _character_state,
					"cultivation_state": _cultivation_state,
					"wallet": _resource_wallet,
					"rules": _cultivation_rules,
					"feature_unlock_resolver": _feature_unlock_resolver,
					"character_progression_service": _character_progression_service,
				}
			)
		)
	if (
		_slot_enhancement_service == null
		and _equipment_repository != null
		and _feature_unlock_resolver != null
		and _character_state != null
		and _slot_enhancement_state != null
		and _resource_wallet != null
	):
		_slot_enhancement_service = SlotEnhancementServiceScript.new(
			{
				"equipment_repository": _equipment_repository,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"character_state": _character_state,
				"slot_enhancement_state": _slot_enhancement_state,
				"wallet": _resource_wallet,
			}
		)
	if (
		_equipment_lock_service == null
		and _equipment_inventory != null
		and _equipment_loadout != null
	):
		_equipment_lock_service = EquipmentLockServiceScript.new(
			{
				"inventory": _equipment_inventory,
				"loadout": _equipment_loadout,
			}
		)
	_log_formatter = _dependency_overrides.get(
		"log_formatter",
		CombatLogFormatterScript.new(_skills_config, _boss_mechanics_config),
	)
	_combat_math = _dependency_overrides.get(
		"combat_math", CombatMathScript.new(_core_stats_config)
	)
	if _skill_repository == null and not _skills_config.is_empty():
		_skill_repository = SkillRepositoryScript.new(_skills_config)
	if (
		_active_skill_resolver == null
		and _skill_repository != null
		and _feature_unlock_resolver != null
	):
		_active_skill_resolver = ActiveSkillResolverScript.new(
			{
				"skill_repository": _skill_repository,
				"feature_unlock_resolver": _feature_unlock_resolver,
			}
		)
	if (
		_legendary_rule_active_set_resolver == null
		and _equipment_loadout != null
		and _feature_unlock_resolver != null
		and _affix_repository != null
	):
		_legendary_rule_active_set_resolver = (
			LegendaryRuleActiveSetResolverScript.new(
				{
					"equipment_loadout": _equipment_loadout,
					"feature_unlock_resolver": _feature_unlock_resolver,
					"affix_repository": _affix_repository,
				}
			)
		)
	if (
		_equipment_evaluation_service == null
		and _character_state != null
		and _equipment_comparison_service != null
		and _skill_repository != null
		and not _equipment_evaluation_config.is_empty()
	):
		_equipment_evaluation_service = EquipmentEvaluationServiceScript.new(
			{
				"character_state": _character_state,
				"equipment_comparison_service": _equipment_comparison_service,
				"combat_math": _combat_math,
				"skill_repository": _skill_repository,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"equipment_loadout": _equipment_loadout,
				"affix_repository": _affix_repository,
				"equipment_evaluation": _equipment_evaluation_config,
			}
		)
	if (
		_equipment_recommendation_classifier == null
		and not _equipment_evaluation_config.is_empty()
	):
		_equipment_recommendation_classifier = (
			EquipmentRecommendationClassifierScript.new(
				_equipment_evaluation_config
			)
		)
	_progression_math = ProgressionMathScript.new(_progression_config)
	_breakthrough_ui_formatter = BreakthroughUIFormatterScript.new(
		_progression_config, _resources_config
	)
	return _validate_runtime_dependencies()


func _configure_persistence_options() -> void:
	if _dependency_overrides.has("periodic_save_interval_seconds"):
		periodic_save_interval_seconds = float(
			_dependency_overrides["periodic_save_interval_seconds"]
		)
	var time_provider_value: Variant = _dependency_overrides.get(
		"unix_time_provider"
	)
	if typeof(time_provider_value) == TYPE_CALLABLE:
		_unix_time_provider = time_provider_value


func _uses_runtime_dependency_overrides() -> bool:
	return (
		_dependency_overrides.has("character_state")
		or _dependency_overrides.has("session_controller")
	)


func _save_service_dependencies() -> Dictionary:
	var dependencies := {
		"progression_config": _progression_config,
		"professions_config": _professions_config,
		"resources_config": _resources_config,
		"equipment_slots_config": _equipment_slots_config,
		"stage_repository": _stage_repository,
		"equipment_repository": _equipment_repository,
		"affix_repository": _affix_repository,
		"cultivation_config": _cultivation_config,
		"alchemy_config": _alchemy_config,
	}
	for path_id in [
		"save_path",
		"backup_path",
		"temporary_path",
		"backup_temporary_path",
	]:
		if _dependency_overrides.has(path_id):
			dependencies[path_id] = String(_dependency_overrides[path_id])
	return dependencies


func _initialize_persistence() -> bool:
	if not _object_has_methods(
		_save_service,
		["load_data", "build_save_data", "restore_data", "save_runtime"],
	):
		_initialization_error = "MainController SaveService 运行依赖无效"
		return false
	var runtime_dependency_error := _save_runtime_dependency_error()
	if not runtime_dependency_error.is_empty():
		_initialization_error = runtime_dependency_error
		return false
	_save_runtime = {
		"character_state": _character_state,
		"session_state": _session_controller,
		"wallet": _resource_wallet,
		"inventory": _equipment_inventory,
		"loadout": _equipment_loadout,
		"slot_enhancement_state": _slot_enhancement_state,
		"auto_salvage_settings": _auto_salvage_settings,
		"equipment_instance_serial": _equipment_instance_serial,
		"cultivation_state": _cultivation_state,
		"collection_state": _collection_state,
	}
	var load_result_value: Variant = _save_service.call("load_data")
	if typeof(load_result_value) != TYPE_DICTIONARY:
		_initialization_error = "存档加载失败：SaveService 返回无效结果"
		return false
	var load_result: Dictionary = load_result_value
	if not bool(load_result.get("success", false)):
		_initialization_error = _startup_load_error(load_result)
		return false
	_startup_save_status = String(load_result.get("status", ""))
	_startup_recovered_from_backup = bool(
		load_result.get("recovered_from_backup", false)
	)
	if _startup_save_status == SaveServiceScript.STATUS_NEW_GAME:
		_startup_offline_result = _empty_startup_offline_result()
		_last_successful_save_anchor = 0
		_persistence_enabled = true
		_save_event_cursor = _current_session_event_sequence()
		return true
	var document_value: Variant = load_result.get("data")
	if typeof(document_value) != TYPE_DICTIONARY:
		_initialization_error = "存档加载失败：已验证存档缺少恢复数据"
		return false
	var document: Dictionary = document_value
	var restore_result_value: Variant = _save_service.call(
		"restore_data", document, _save_runtime
	)
	if typeof(restore_result_value) != TYPE_DICTIONARY:
		_initialization_error = "存档恢复失败：SaveService 返回无效结果"
		return false
	var restore_result: Dictionary = restore_result_value
	if not bool(restore_result.get("success", false)):
		_initialization_error = "存档恢复失败：%s%s" % [
			String(restore_result.get("error", "restore_failed")),
			_error_message_suffix(restore_result),
		]
		return false
	_startup_saved_at_unix = int(document.get("saved_at_unix", 0))
	_last_successful_save_anchor = _startup_saved_at_unix
	if not _object_has_methods(_offline_service, ["settle"]):
		_initialization_error = "OfflineService 运行依赖无效"
		return false
	var before_offline_value: Variant = _save_service.call(
		"build_save_data", _save_runtime, _startup_saved_at_unix
	)
	if (
		typeof(before_offline_value) != TYPE_DICTIONARY
		or not bool((before_offline_value as Dictionary).get("success", false))
	):
		_initialization_error = "Offline 前长期状态快照失败"
		return false
	var before_offline: Dictionary = (
		(before_offline_value as Dictionary).get("data", {}) as Dictionary
	).duplicate(true)
	var before_offline_remainders: Dictionary = {}
	if _object_has_method(
		_cultivation_time_settlement_service, "runtime_remainder_snapshot"
	):
		var remainder_value: Variant = _cultivation_time_settlement_service.call(
			"runtime_remainder_snapshot"
		)
		if typeof(remainder_value) != TYPE_DICTIONARY:
			_initialization_error = "Offline pre-settlement cultivation remainder snapshot failed"
			return false
		before_offline_remainders = (remainder_value as Dictionary).duplicate(true)
	var startup_now := _current_unix_time()
	var offline_result_value: Variant = _offline_service.call(
		"settle", _startup_saved_at_unix, startup_now
	)
	if typeof(offline_result_value) != TYPE_DICTIONARY:
		_startup_offline_result = _empty_startup_offline_result()
		_startup_offline_result["success"] = false
		_startup_offline_result["error"] = "invalid_offline_result"
		_startup_offline_result["message"] = "OfflineService 返回无效结果"
		return _fail_offline_startup(before_offline, before_offline_remainders)
	_startup_offline_result = (offline_result_value as Dictionary).duplicate(true)
	if not bool(_startup_offline_result.get("success", false)):
		return _fail_offline_startup(before_offline, before_offline_remainders)
	var settled_seconds := int(
		_startup_offline_result.get("settled_offline_seconds", 0)
	)
	if settled_seconds > 0 and _cultivation_time_settlement_service != null:
		var cave_result_value: Variant = _cultivation_time_settlement_service.call(
			"settle_elapsed", float(settled_seconds)
		)
		if (
			typeof(cave_result_value) != TYPE_DICTIONARY
			or not bool((cave_result_value as Dictionary).get("success", false))
		):
			var cave_result: Dictionary = (
				(cave_result_value as Dictionary).duplicate(true)
				if typeof(cave_result_value) == TYPE_DICTIONARY
				else {}
			)
			_startup_offline_result["success"] = false
			_startup_offline_result["error"] = String(
				cave_result.get("error", "cultivation_settlement_failed")
			)
			_startup_offline_result["message"] = "Offline cultivation settlement failed"
			return _fail_offline_startup(
				before_offline, before_offline_remainders
			)
		var cave_result: Dictionary = cave_result_value
		_startup_offline_result["cave_cultivation_gained"] = int(
			cave_result.get("cultivation_gained", 0)
		)
		_startup_offline_result["insight_generated"] = int(
			cave_result.get("insight_generated", 0)
		)
		_startup_offline_result["technique_levels_gained"] = int(
			cave_result.get("technique_levels_gained", 0)
		)
		_startup_offline_result["harvested_materials"] = _dictionary_copy(
			cave_result.get("harvested_materials")
		)
	_persistence_enabled = true
	if settled_seconds > 0:
		if not _save_runtime_now("offline_settlement", startup_now):
			_startup_offline_result["success"] = false
			_startup_offline_result["error"] = "post_offline_save_failed"
			_startup_offline_result["message"] = (
				"Offline 已应用，但立即保存失败"
			)
			return _fail_offline_startup(
				before_offline, before_offline_remainders
			)
	_save_event_cursor = _current_session_event_sequence()
	return true


func _fail_offline_startup(
	before_offline: Dictionary, before_offline_remainders: Dictionary = {}
) -> bool:
	var rollback_value: Variant = _save_service.call(
		"restore_data", before_offline, _save_runtime
	)
	var rollback_succeeded := (
		typeof(rollback_value) == TYPE_DICTIONARY
		and bool((rollback_value as Dictionary).get("success", false))
	)
	if (
		rollback_succeeded
		and not before_offline_remainders.is_empty()
		and _object_has_method(
			_cultivation_time_settlement_service, "restore_runtime_remainders"
		)
	):
		rollback_succeeded = bool(
			_cultivation_time_settlement_service.call(
				"restore_runtime_remainders", before_offline_remainders
			)
		)
	_persistence_enabled = false
	_save_dirty = false
	_save_flush_scheduled = false
	_initialization_error = "Offline 启动结算失败：%s%s" % [
		String(_startup_offline_result.get("error", "offline_failed")),
		"；长期状态已恢复" if rollback_succeeded else "；长期状态回滚失败",
	]
	return false


func _save_runtime_dependency_error() -> String:
	var required_methods := {
		"character_state": [_character_state, ["save_snapshot", "restore_save_snapshot"]],
		"session_controller": [
			_session_controller,
			["progression_snapshot", "restore_progression_snapshot"],
		],
		"wallet": [_resource_wallet, ["to_dictionary", "restore_snapshot"]],
		"inventory": [_equipment_inventory, ["get_items", "restore_snapshot"]],
		"loadout": [_equipment_loadout, ["get_items_by_slot", "restore_snapshot"]],
		"slot_enhancement_state": [
			_slot_enhancement_state,
			["levels_snapshot", "restore_snapshot"],
		],
		"auto_salvage_settings": [
			_auto_salvage_settings,
			["to_dictionary", "restore_snapshot"],
		],
		"equipment_instance_serial": [
			_equipment_instance_serial,
			["next_serial_snapshot", "restore_snapshot"],
		],
		"cultivation_state": [
			_cultivation_state,
			["to_dictionary", "restore_snapshot"],
		],
		"collection_state": [
			_collection_state,
			["to_dictionary", "restore_snapshot"],
		],
	}
	for dependency_id in required_methods:
		var requirement: Array = required_methods[dependency_id]
		if not _object_has_methods(requirement[0], requirement[1]):
			return "MainController Save runtime 依赖无效：%s" % dependency_id
	return ""


func _startup_load_error(result: Dictionary) -> String:
	return "存档加载失败，已保留原文件：%s%s" % [
		String(result.get("error", "load_failed")),
		_error_message_suffix(result),
	]


func _error_message_suffix(result: Dictionary) -> String:
	var message := String(result.get("message", ""))
	return " — " + message if not message.is_empty() else ""


func _validate_runtime_dependencies() -> bool:
	if (
		not _object_has_method(_character_state, "to_dictionary")
		or not _object_has_method(_character_state, "foundation_snapshot")
		or not _object_has_method(_stage_repository, "get_stage")
		or not _object_has_method(_stage_repository, "get_stage_numbers")
		or not _object_has_method(_combat_math, "battle_power")
		or not _object_has_method(_progression_math, "exp_to_next_level")
		or not _object_has_method(_progression_math, "profession_exp_to_next")
		or not _object_has_method(_progression_math, "cultivation_required")
		or not _object_has_method(
			_progression_math, "major_breakthrough_cultivation"
		)
		or not _object_has_method(_log_formatter, "format_envelope")
		or _core_stats_config.is_empty()
		or _progression_config.is_empty()
		or _professions_config.is_empty()
		or _stages_config.is_empty()
		or _session_runtime_config.is_empty()
	):
		_initialization_error = "MainController 运行依赖不完整"
		return false
	if (
		_dependency_overrides.is_empty()
		and (
			not _object_has_method(_active_skill_resolver, "is_valid")
			or not bool(_active_skill_resolver.call("is_valid"))
		)
	):
		_initialization_error = "MainController active skill resolver 无效"
		return false
	if (
		_dependency_overrides.is_empty()
		and (
			not _object_has_method(
				_legendary_rule_active_set_resolver, "is_valid"
			)
			or not bool(_legendary_rule_active_set_resolver.call("is_valid"))
		)
	):
		_initialization_error = "MainController Legendary Rule resolver 无效"
		return false
	var m11_batch_b_dependencies := [
		_cultivation_rules,
		_cultivation_contribution_calculator,
		_cultivation_gameplay_service,
		_cultivation_time_settlement_service,
		_alchemy_service,
	]
	var provided_m11_batch_b_count := 0
	for dependency in m11_batch_b_dependencies:
		if dependency != null:
			provided_m11_batch_b_count += 1
	var requires_m11_batch_b := _dependency_overrides.is_empty()
	if (
		(requires_m11_batch_b and provided_m11_batch_b_count != m11_batch_b_dependencies.size())
		or (
			provided_m11_batch_b_count > 0
			and provided_m11_batch_b_count != m11_batch_b_dependencies.size()
		)
	):
		_initialization_error = "MainController M11 Batch B runtime dependencies are incomplete"
		return false
	if provided_m11_batch_b_count == m11_batch_b_dependencies.size():
		for dependency in m11_batch_b_dependencies:
			if (
				not _object_has_method(dependency, "is_valid")
				or not bool(dependency.call("is_valid"))
			):
				_initialization_error = "MainController M11 Batch B runtime dependency is invalid"
				return false
	var m4_dependencies := [
		_resource_wallet,
		_character_progression_service,
		_battle_reward_resolver,
		_battle_reward_settlement_service,
	]
	var provided_m4_dependency_count := 0
	for dependency in m4_dependencies:
		if dependency != null:
			provided_m4_dependency_count += 1
	var requires_m4_runtime := _dependency_overrides.is_empty()
	if (
		(requires_m4_runtime and provided_m4_dependency_count != m4_dependencies.size())
		or (
			provided_m4_dependency_count > 0
			and provided_m4_dependency_count != m4_dependencies.size()
		)
	):
		_initialization_error = "MainController M4 Reward 运行依赖必须完整提供"
		return false
	if provided_m4_dependency_count == m4_dependencies.size():
		if not _validate_m4_runtime_dependencies():
			return false
	if (
		_dependency_overrides.is_empty()
		or _breakthrough_service != null
	):
		if (
			not _object_has_method(
				_breakthrough_service, "evaluate_breakthrough"
			)
			or not _object_has_method(
				_breakthrough_service, "attempt_breakthrough"
			)
		):
			_initialization_error = "MainController M5 Breakthrough 运行依赖无效"
			return false
	var has_equipment_loadout := _equipment_loadout != null
	var has_equipment_aggregator := _equipment_stat_aggregator != null
	var has_slot_enhancement_state := _slot_enhancement_state != null
	if (
		has_equipment_loadout != has_equipment_aggregator
		or has_equipment_loadout != has_slot_enhancement_state
	):
		_initialization_error = "MainController 装备与槽位强化依赖必须完整提供"
		return false
	if has_equipment_loadout:
		if (
			not _object_has_method(_equipment_loadout, "get_items_by_slot")
			or not _object_has_method(_equipment_stat_aggregator, "is_valid")
			or not _object_has_method(_equipment_stat_aggregator, "aggregate")
			or not _object_has_method(
				_equipment_stat_aggregator, "uses_slot_enhancement_state"
			)
			or not _object_has_method(_slot_enhancement_state, "is_valid")
			or not bool(_slot_enhancement_state.call("is_valid"))
			or not bool(
				_equipment_stat_aggregator.call(
					"uses_slot_enhancement_state", _slot_enhancement_state
				)
			)
			or not bool(_equipment_stat_aggregator.call("is_valid"))
		):
			_initialization_error = "MainController 装备属性依赖无效"
			return false
	var m3_06_dependencies := [
		_equipment_generator,
		_equipment_inventory,
		_equipment_manager,
		_equipment_comparison_service,
		_session_rng,
		_root_loot_seed_stream,
		_loot_repository,
		_loot_generator,
		_session_loot_bridge,
		_loot_inventory_collector,
	]
	var provided_m3_06_dependency_count := 0
	for dependency in m3_06_dependencies:
		if dependency != null:
			provided_m3_06_dependency_count += 1
	if (
		provided_m3_06_dependency_count > 0
		and provided_m3_06_dependency_count != m3_06_dependencies.size()
	):
		_initialization_error = "MainController M3-06 运行依赖必须完整提供"
		return false
	if provided_m3_06_dependency_count == m3_06_dependencies.size():
		if not _validate_m3_06_runtime_dependencies():
			return false
	var m9_dependencies := [
		_equipment_evaluation_service,
		_equipment_recommendation_classifier,
	]
	var provided_m9_dependency_count := 0
	for dependency in m9_dependencies:
		if dependency != null:
			provided_m9_dependency_count += 1
	var requires_m9_runtime := _dependency_overrides.is_empty()
	if (
		(requires_m9_runtime and provided_m9_dependency_count != m9_dependencies.size())
		or (
			provided_m9_dependency_count > 0
			and provided_m9_dependency_count != m9_dependencies.size()
		)
	):
		_initialization_error = "MainController M9 装备评估依赖必须完整提供"
		return false
	if provided_m9_dependency_count == m9_dependencies.size():
		if not _validate_m9_runtime_dependencies():
			return false
	var m6_05_dependencies := [
		_auto_salvage_settings,
		_equipment_salvage_service,
		_safe_common_auto_salvage_policy,
		_auto_salvage_service,
		_slot_enhancement_service,
	]
	var provided_m6_05_dependency_count := 0
	for dependency in m6_05_dependencies:
		if dependency != null:
			provided_m6_05_dependency_count += 1
	var requires_m6_05_runtime := _dependency_overrides.is_empty()
	if (
		(requires_m6_05_runtime and provided_m6_05_dependency_count != m6_05_dependencies.size())
		or (
			provided_m6_05_dependency_count > 0
			and provided_m6_05_dependency_count != m6_05_dependencies.size()
		)
	):
		_initialization_error = "MainController M6 装备进阶依赖必须完整提供"
		return false
	if provided_m6_05_dependency_count == m6_05_dependencies.size():
		if not _validate_m6_05_runtime_dependencies():
			return false
	for method_name in [
		"advance",
		"start_auto_battle",
		"pause_auto_battle",
		"resume_auto_battle",
		"can_request_profession_change",
		"request_profession_change",
		"continue_challenge",
		"request_farming_selection",
		"request_go_farming",
		"request_continue_progression",
		"evaluate_breakthrough",
		"request_breakthrough",
		"get_session_events_since",
		"get_state",
		"get_current_combat_state",
		"drain_pending_combat_events",
	]:
		if not _object_has_method(_session_controller, method_name):
			_initialization_error = "SessionController 缺少接口：%s" % method_name
			return false
	return true


func _validate_m4_runtime_dependencies() -> bool:
	if (
		_reward_policy_config.is_empty()
		or (_dependency_overrides.is_empty() and _resources_config.is_empty())
	):
		_initialization_error = "MainController Reward / Resources 配置无效"
		return false
	if (
		not _object_has_method(_resource_wallet, "get_gold")
		or not _object_has_method(_resource_wallet, "get_material")
		or not _object_has_method(_resource_wallet, "can_apply_delta")
		or not _object_has_method(_resource_wallet, "apply_delta")
		or not _object_has_method(_resource_wallet, "to_dictionary")
		or not _object_has_method(
			_character_progression_service, "apply_character_growth"
		)
		or not _object_has_method(
			_character_progression_service, "apply_profession_growth"
		)
		or not _object_has_method(_battle_reward_resolver, "resolve")
		or not _object_has_method(
			_battle_reward_settlement_service, "settle_victory"
		)
	):
		_initialization_error = "MainController M4 Reward 运行依赖无效"
		return false
	return true


func _validate_m3_06_runtime_dependencies() -> bool:
	if (
		not _object_has_method(_session_rng, "next_seed")
		or not _object_has_method(_root_loot_seed_stream, "next_seed")
		or _root_loot_seed_stream == _session_rng
	):
		_initialization_error = "Loot seed stream 必须与 Session RNG 隔离"
		return false
	if (
		not _object_has_method(_loot_repository, "is_valid")
		or not bool(_loot_repository.call("is_valid"))
		or not _object_has_method(_equipment_generator, "is_valid")
		or not bool(_equipment_generator.call("is_valid"))
	):
		_initialization_error = "MainController Loot Repository / Generator 无效"
		return false
	if (
		not _object_has_method(_equipment_inventory, "get_items")
		or not _object_has_method(_equipment_manager, "equip")
		or not _object_has_method(_equipment_manager, "unequip")
		or not _object_has_method(_loot_generator, "generate_for_battle_finished")
		or not _object_has_method(_session_loot_bridge, "process")
		or not _object_has_method(_session_loot_bridge, "drain_pending_errors")
		or not _object_has_method(_loot_inventory_collector, "process")
		or not _object_has_method(_loot_inventory_collector, "drain_pending_errors")
		or not _object_has_method(_equipment_comparison_service, "is_valid")
		or not bool(_equipment_comparison_service.call("is_valid"))
		or not _object_has_method(
			_equipment_comparison_service, "uses_slot_enhancement_state"
		)
		or not bool(
			_equipment_comparison_service.call(
				"uses_slot_enhancement_state", _slot_enhancement_state
			)
		)
		or not _object_has_method(_session_controller, "get_session_events_since")
	):
		_initialization_error = "MainController M3-06 Loot / Inventory 依赖无效"
		return false
	return true


func _validate_m6_05_runtime_dependencies() -> bool:
	if not _has_m3_06_runtime() or _resource_wallet == null:
		_initialization_error = "MainController M6-05 需要完整 Loot 与 ResourceWallet runtime"
		return false
	if (
		not _object_has_method(_auto_salvage_settings, "is_valid")
		or not bool(_auto_salvage_settings.call("is_valid"))
		or not _object_has_method(_feature_unlock_resolver, "is_valid")
		or not bool(_feature_unlock_resolver.call("is_valid"))
		or not _object_has_method(_equipment_salvage_service, "salvage_one")
		or not _object_has_method(_equipment_salvage_service, "salvage_batch")
		or not _object_has_method(_equipment_lock_service, "set_locked")
		or not _object_has_method(
			_equipment_lock_service, "uses_runtime_dependencies"
		)
		or not bool(
			_equipment_lock_service.call(
				"uses_runtime_dependencies",
				_equipment_inventory,
				_equipment_loadout,
			)
		)
		or not _object_has_method(_slot_enhancement_service, "evaluate")
		or not _object_has_method(_slot_enhancement_service, "enhance")
		or not _object_has_method(
			_slot_enhancement_service, "uses_runtime_dependencies"
		)
		or not bool(
			_slot_enhancement_service.call(
				"uses_runtime_dependencies",
				_equipment_repository,
				_feature_unlock_resolver,
				_character_state,
				_slot_enhancement_state,
				_resource_wallet,
			)
		)
		or not _object_has_method(_safe_common_auto_salvage_policy, "is_valid")
		or not bool(_safe_common_auto_salvage_policy.call("is_valid"))
		or not _object_has_method(
			_loot_inventory_collector, "drain_pending_newly_collected"
		)
		or not _object_has_method(
			_auto_salvage_service, "request_safe_common_enabled"
		)
		or not _object_has_method(
			_auto_salvage_service, "request_rare_clear_downgrade_enabled"
		)
		or not _object_has_method(
			_auto_salvage_service, "process_newly_collected"
		)
		or not _object_has_method(
			_auto_salvage_service, "uses_runtime_dependencies"
		)
		or not bool(
			_auto_salvage_service.call(
				"uses_runtime_dependencies",
				_auto_salvage_settings,
				_feature_unlock_resolver,
				_character_state,
				_equipment_inventory,
				_equipment_loadout,
				_equipment_repository,
				_safe_common_auto_salvage_policy,
				_equipment_salvage_service,
				_equipment_evaluation_service,
				_equipment_recommendation_classifier,
			)
		)
	):
		_initialization_error = "MainController M6-05 自动分解 runtime 无效"
		return false
	return true


func _validate_m9_runtime_dependencies() -> bool:
	if not _has_m3_06_runtime():
		_initialization_error = "MainController M9 需要完整装备比较 runtime"
		return false
	if (
		not _object_has_method(_equipment_evaluation_service, "is_valid")
		or not bool(_equipment_evaluation_service.call("is_valid"))
		or not _object_has_method(_equipment_evaluation_service, "evaluate")
		or not _object_has_method(
			_equipment_recommendation_classifier, "is_valid"
		)
		or not bool(_equipment_recommendation_classifier.call("is_valid"))
		or not _object_has_method(
			_equipment_recommendation_classifier, "classify"
		)
	):
		_initialization_error = "MainController M9 装备评估 runtime 无效"
		return false
	return true


func _initialize_equipment_panel() -> bool:
	if not _has_m3_06_runtime():
		_equipment_button.disabled = true
		return true
	_equipment_panel = EquipmentPanelScene.instantiate()
	var panel_dependencies := {
		"inventory": _equipment_inventory,
		"loadout": _equipment_loadout,
		"equipment_manager": _equipment_manager,
		"equipment_repository": _equipment_repository,
		"affix_repository": _affix_repository,
		"collection_state": _collection_state,
		"comparison_service": _equipment_comparison_service,
		"session_controller": _session_controller,
	}
	if _has_m9_runtime():
		panel_dependencies.merge(
			{
				"evaluation_service": _equipment_evaluation_service,
				"recommendation_classifier": _equipment_recommendation_classifier,
			}
		)
	if _has_m6_05_runtime():
		panel_dependencies.merge(
			{
				"salvage_service": _equipment_salvage_service,
				"equipment_lock_service": _equipment_lock_service,
				"slot_enhancement_service": _slot_enhancement_service,
				"slot_enhancement_state": _slot_enhancement_state,
				"resource_wallet": _resource_wallet,
				"auto_salvage_settings": _auto_salvage_settings,
				"auto_salvage_service": _auto_salvage_service,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"character_state": _character_state,
				"auto_salvage_feedback_source": self,
			}
		)
	if not bool(
		_equipment_panel.call(
			"configure",
			panel_dependencies,
		)
	):
		_initialization_error = "装备面板初始化失败"
		_equipment_panel.free()
		_equipment_panel = null
		return false
	_equipment_panel.equipment_changed.connect(_on_equipment_changed)
	_equipment_panel.gameplay_settings_changed.connect(
		_on_gameplay_settings_changed
	)
	_equipment_panel.operation_failed.connect(_record_runtime_error)
	_equipment_panel.close_requested.connect(_on_equipment_panel_closed)
	add_child(_equipment_panel)
	_equipment_button.disabled = false
	return true


func _initialize_cave_panel() -> bool:
	if not _has_cave_ui_runtime():
		_cave_button.disabled = true
		return true
	_cave_panel = CavePanelScene.instantiate()
	if not bool(
		_cave_panel.call(
			"configure",
			{
				"character_state": _character_state,
				"cultivation_state": _cultivation_state,
				"resource_wallet": _resource_wallet,
				"cultivation_rules": _cultivation_rules,
				"cultivation_gameplay_service": _cultivation_gameplay_service,
				"alchemy_service": _alchemy_service,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"cultivation_config": _cultivation_config,
				"alchemy_config": _alchemy_config,
				"resources_config": _resources_config,
				"progression_config": _progression_config,
			}
		)
	):
		_initialization_error = "洞府面板初始化失败"
		_cave_panel.free()
		_cave_panel = null
		return false
	_cave_panel.gameplay_changed.connect(_on_cave_gameplay_changed)
	_cave_panel.operation_failed.connect(_record_runtime_error)
	_cave_panel.close_requested.connect(_on_cave_panel_closed)
	add_child(_cave_panel)
	_refresh_online_cultivation_progress()
	_cave_button.disabled = false
	return true


func _process_loot_runtime() -> bool:
	if not _has_m3_06_runtime():
		return true
	var succeeded := bool(_session_loot_bridge.call("process"))
	var error_messages: Array[String] = []
	_append_runtime_errors(
		error_messages,
		_session_loot_bridge.call("drain_pending_errors"),
		"Loot bridge processing error",
	)
	if not bool(_loot_inventory_collector.call("process")):
		succeeded = false
	_append_runtime_errors(
		error_messages,
		_loot_inventory_collector.call("drain_pending_errors"),
		"Inventory collector error",
	)
	_process_auto_salvage_runtime()
	if not error_messages.is_empty():
		_record_runtime_error("\n".join(error_messages))
	return succeeded and error_messages.is_empty()


func _process_auto_salvage_runtime() -> void:
	if not _has_m6_05_runtime():
		return
	var collections_value: Variant = _loot_inventory_collector.call(
		"drain_pending_newly_collected"
	)
	if typeof(collections_value) != TYPE_ARRAY:
		_record_runtime_error("自动分解 newly-collected handoff 无效")
		return
	for collection_value in collections_value as Array:
		if typeof(collection_value) != TYPE_DICTIONARY:
			_record_runtime_error("自动分解 newly-collected batch 无效")
			continue
		var collection: Dictionary = collection_value
		var result = _auto_salvage_service.call(
			"process_newly_collected", collection.get("instance_ids", [])
		)
		if not _object_has_method(result, "to_dictionary"):
			_record_runtime_error("自动分解服务返回无效结果")
			continue
		_last_auto_salvage_feedback = result.call("to_dictionary")
		_last_auto_salvage_feedback["source_session_event_sequence"] = int(
			collection.get("source_session_event_sequence", 0)
		)
		_last_auto_salvage_feedback["battle_serial"] = int(
			collection.get("battle_serial", 0)
		)
		_last_auto_salvage_feedback["stage_number"] = int(
			collection.get("stage_number", 0)
		)
		if _auto_salvage_changed_long_term_state(
			_last_auto_salvage_feedback
		):
			_mark_save_dirty()
		if (
			bool(_last_auto_salvage_feedback.get("technical_failure", false))
			or bool(_last_auto_salvage_feedback.get("gameplay_rejection", false))
		):
			var error := String(
				_last_auto_salvage_feedback.get("error", "auto_salvage_failed")
			)
			var diagnostic := String(
				_last_auto_salvage_feedback.get("diagnostic", "")
			)
			_record_runtime_error(
				"自动分解异常：%s%s"
				% [error, " — " + diagnostic if not diagnostic.is_empty() else ""]
			)
		_observe_retained_equipment_from_final_ownership(
			collection.get("instance_ids", [])
		)


func _observe_session_save_events() -> void:
	if not _persistence_enabled:
		return
	var events_value: Variant = _session_controller.call(
		"get_session_events_since", _save_event_cursor
	)
	if typeof(events_value) != TYPE_ARRAY:
		_record_persistence_error(
			{"error": "invalid_session_event_stream", "message": "无法观察长期状态提交事件"}
		)
		return
	var long_term_state_changed := false
	for event_value in events_value as Array:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		_save_event_cursor = maxi(
			_save_event_cursor,
			int(event.get("sequence", _save_event_cursor)),
		)
		if String(event.get("type", "")) in [
			"reward_settled",
			"profession_changed",
			"breakthrough_succeeded",
			"farming_selection_changed",
			"online_activity_mode_changed",
		]:
			long_term_state_changed = true
	if long_term_state_changed:
		_mark_save_dirty()


func _mark_save_dirty() -> void:
	if not _persistence_enabled:
		return
	_save_dirty = true
	if _save_flush_scheduled:
		return
	_save_flush_scheduled = true
	call_deferred("_flush_deferred_save")


func _mark_continuous_save_dirty() -> void:
	if _persistence_enabled:
		_save_dirty = true


func _flush_deferred_save() -> void:
	_save_flush_scheduled = false
	if not _save_dirty or not _persistence_enabled:
		return
	_save_runtime_now("deferred")


func _process_periodic_save(delta: float) -> void:
	if not _persistence_enabled or periodic_save_interval_seconds <= 0.0:
		return
	_periodic_save_elapsed += maxf(0.0, delta)
	if _periodic_save_elapsed < periodic_save_interval_seconds:
		return
	_periodic_save_elapsed = fmod(
		_periodic_save_elapsed, periodic_save_interval_seconds
	)
	_save_runtime_now("periodic")


func _save_runtime_now(trigger: String, requested_unix: int = -1) -> bool:
	if not _persistence_enabled or _save_in_progress:
		return false
	var current_anchor := (
		_current_unix_time() if requested_unix < 0 else maxi(0, requested_unix)
	)
	var effective_anchor := maxi(current_anchor, _last_successful_save_anchor)
	_save_in_progress = true
	var result_value: Variant = _save_service.call(
		"save_runtime", _save_runtime, effective_anchor
	)
	_save_in_progress = false
	var result: Dictionary = (
		(result_value as Dictionary).duplicate(true)
		if typeof(result_value) == TYPE_DICTIONARY
		else {
			"success": false,
			"error": "invalid_save_result",
			"message": "SaveService 返回无效结果",
		}
	)
	result["trigger"] = trigger
	_last_save_result = result.duplicate(true)
	if not bool(result.get("success", false)):
		_save_dirty = true
		_record_persistence_error(result)
		return false
	_save_dirty = false
	_last_successful_save_anchor = maxi(
		_last_successful_save_anchor,
		int(result.get("saved_at_unix", effective_anchor)),
	)
	_persistence_error = ""
	_refresh_runtime_error()
	return true


func _current_unix_time() -> int:
	if _unix_time_provider.is_valid():
		var provided_value: Variant = _unix_time_provider.call()
		if typeof(provided_value) in [TYPE_INT, TYPE_FLOAT]:
			return maxi(0, floori(float(provided_value)))
	return maxi(0, floori(Time.get_unix_time_from_system()))


func _current_session_event_sequence() -> int:
	if not _object_has_method(_session_controller, "get_state"):
		return 0
	var state_value: Variant = _session_controller.call("get_state")
	if typeof(state_value) != TYPE_DICTIONARY:
		return 0
	return int((state_value as Dictionary).get("session_event_sequence", 0))


static func _empty_startup_offline_result() -> Dictionary:
	return {
		"raw_offline_seconds": 0,
		"settled_offline_seconds": 0,
		"capped_to_7_days": false,
		"clock_rollback": false,
		"farming_stage": 0,
		"chunks_processed": 0,
		"estimated_victories": 0,
		"character_exp_gained": 0,
		"cultivation_gained": 0,
		"gold_gained": 0,
		"profession_exp_gained": 0,
		"cave_cultivation_gained": 0,
		"insight_generated": 0,
		"technique_levels_gained": 0,
		"harvested_materials": {},
		"loot_opportunities": 0,
		"equipment_generated": 0,
		"equipment_retained": 0,
		"equipment_auto_salvaged": 0,
		"equipment_essence_gained": 0,
		"success": true,
		"error": "",
		"message": "",
	}


func _initialize_startup_feedback() -> void:
	_startup_persistence_status.text = _build_startup_persistence_feedback()
	_startup_persistence_status.visible = not (
		_startup_persistence_status.text.is_empty()
	)
	_show_startup_offline_summary()


func _build_startup_persistence_feedback() -> String:
	var messages: Array[String] = []
	if _startup_recovered_from_backup:
		messages.append("主存档异常，已从备份存档恢复")
	elif _startup_save_status == SaveServiceScript.STATUS_NEW_GAME:
		messages.append("新游戏")
	elif _startup_save_status == SaveServiceScript.STATUS_LOADED:
		messages.append("本地存档已加载")
	if bool(_startup_offline_result.get("clock_rollback", false)):
		messages.append("系统时间早于上次存档，本次未结算离线收益")
	return "\n".join(messages)


func _show_startup_offline_summary() -> bool:
	if _startup_offline_summary_presented:
		return false
	if not bool(_startup_offline_result.get("success", false)):
		return false
	if int(_startup_offline_result.get("settled_offline_seconds", 0)) <= 0:
		return false
	_startup_offline_summary_presented = true
	_offline_summary_dialog = OfflineSummaryDialogScene.instantiate()
	add_child(_offline_summary_dialog)
	return bool(
		_offline_summary_dialog.call(
			"present", _startup_offline_result.duplicate(true)
		)
	)


func _record_persistence_error(result: Dictionary) -> void:
	_persistence_error = "存档失败：%s%s" % [
		String(result.get("error", "save_failed")),
		_error_message_suffix(result),
	]
	_refresh_runtime_error()
	_request_immediate_presentation_refresh()


func _auto_salvage_changed_long_term_state(feedback: Dictionary) -> bool:
	var entries_value: Variant = feedback.get("entries", [])
	if typeof(entries_value) != TYPE_ARRAY:
		return false
	for entry_value in entries_value as Array:
		if (
			typeof(entry_value) == TYPE_DICTIONARY
			and String((entry_value as Dictionary).get("decision", ""))
			== "salvaged"
		):
			return true
	return false


func _append_runtime_errors(
	target: Array[String], errors_value: Variant, fallback: String
) -> void:
	if typeof(errors_value) != TYPE_ARRAY:
		target.append(fallback)
		return
	for error_value in errors_value:
		if typeof(error_value) != TYPE_DICTIONARY:
			target.append(fallback)
			continue
		var message := String((error_value as Dictionary).get("error", ""))
		target.append(message if not message.is_empty() else fallback)


func _record_runtime_error(message: String) -> void:
	if message.is_empty():
		return
	_runtime_operation_error = message
	_refresh_runtime_error()
	_request_immediate_presentation_refresh()
	if _equipment_panel != null:
		_equipment_panel.call("set_runtime_error", message)
	if _cave_panel != null:
		_cave_panel.call("set_runtime_error", message)


func _combined_runtime_error() -> String:
	var messages: Array[String] = []
	if not _runtime_operation_error.is_empty():
		messages.append(_runtime_operation_error)
	if not _persistence_error.is_empty():
		messages.append(_persistence_error)
	return "\n".join(messages)


func _refresh_runtime_error() -> void:
	if not is_instance_valid(_runtime_error):
		return
	var combined_error := _combined_runtime_error()
	_runtime_error.visible = not combined_error.is_empty()
	_runtime_error.text = (
		"运行时错误：%s" % combined_error
		if _runtime_error.visible
		else ""
	)


func _refresh_equipment_panel() -> void:
	if _equipment_panel != null and _equipment_panel.visible:
		_equipment_panel.call("refresh_view")


func _refresh_cave_panel() -> void:
	if _cave_panel != null and _cave_panel.visible:
		_cave_panel.call("refresh_view")


func _refresh_cultivation_summary(character: Dictionary) -> void:
	if not _has_cave_ui_runtime():
		_cultivation_summary_line_1.text = "修炼：暂不可用"
		_cultivation_summary_line_2.text = "聚灵阵／药园：暂不可用"
		_office_cultivation_value.text = "洞府：暂不可用"
		return
	var cultivation: Dictionary = _cultivation_state.call("to_dictionary")
	var path_id := String(cultivation.get("selected_path_id", ""))
	var path: Dictionary = _cultivation_rules.call("get_path", path_id)
	var study_id := String(cultivation.get("selected_study_technique_id", ""))
	var study: Dictionary = _cultivation_rules.call("get_technique", study_id)
	var techniques: Dictionary = cultivation.get("techniques", {})
	var study_state: Dictionary = techniques.get(study_id, {})
	var study_level := int(study_state.get("level", 0))
	var insight := int(study_state.get("insight", 0))
	var requirement := int(
		_cultivation_rules.call("insight_requirement", study_level + 1)
	)
	_cultivation_summary_line_1.text = (
		"修炼：%s　每10秒 +%.2f 修为／+%.2f 参悟　功法：%s Lv.%d（%d / %d）"
		% [
			String(path.get("display_name_zh", path_id)),
			float(_cultivation_rules.call("cultivation_per_minute", cultivation)) / 6.0,
			float(_cultivation_rules.call("insight_per_minute", cultivation)) / 6.0,
			String(study.get("display_name_zh", study_id)),
			study_level,
			insight,
			requirement,
		]
	)
	var plot_lines: Array[String] = []
	var plots: Array = cultivation.get("garden_plots", [])
	for plot_index in range(3):
		if not bool(_alchemy_service.call("is_plot_unlocked", plot_index)):
			plot_lines.append("地%d未解锁" % (plot_index + 1))
			continue
		var plot: Dictionary = plots[plot_index] if plot_index < plots.size() else {}
		var crop_value: Variant = plot.get("crop_id")
		if crop_value == null:
			plot_lines.append("地%d空闲" % (plot_index + 1))
			continue
		var crop_id := String(crop_value)
		var crop: Dictionary = _cultivation_rules.call("get_crop", crop_id)
		var cycle := float(crop.get("base_cycle_seconds", 0.0))
		var progress := float(plot.get("progress_seconds", 0.0))
		var percent := 0.0 if cycle <= 0.0 else progress / cycle * 100.0
		plot_lines.append(
			"地%d %s %.0f%%"
			% [
				plot_index + 1,
				String(crop.get("display_name_zh", crop_id)),
				percent,
			]
		)
	_cultivation_summary_line_2.text = (
		"聚灵阵 Lv.%d　药园：%s（成熟自动收获）"
		% [
			int(cultivation.get("spirit_gathering_array_level", 0)),
			"｜".join(plot_lines),
		]
	)
	_office_cultivation_value.text = "%s\n%s" % [
		_cultivation_summary_line_1.text,
		_cultivation_summary_line_2.text,
	]


func _refresh_combat_build(character: Dictionary, combat_state: Dictionary) -> void:
	if _skill_repository == null or _feature_unlock_resolver == null:
		_combat_build_value.text = "职业被动／技能：暂不可用"
		return
	var profession_id := String(character.get("profession_id", ""))
	var global_layer := int(character.get("global_layer", 0))
	var primary: Dictionary = _skill_repository.call(
		"get_primary_skill", profession_id
	)
	var secondary: Dictionary = _skill_repository.call(
		"get_secondary_skill", profession_id
	)
	var secondary_unlocked := bool(
		_feature_unlock_resolver.call(
			"is_unlocked", "secondary_skill", global_layer
		)
	)
	var secondary_text := String(secondary.get("display_name_zh", "--"))
	if not secondary_unlocked:
		var requirement: Dictionary = _feature_unlock_resolver.call(
			"get_requirement", "secondary_skill"
		)
		secondary_text = "%s（未解锁：%s %d 层）" % [
			secondary_text,
			String(requirement.get("minimum_major_realm_display_name_zh", "")),
			int(requirement.get("minimum_minor_layer", 0)),
		]
	var passive: Dictionary = combat_state.get("profession_passive", {})
	var passive_text := _profession_passive_text(profession_id, passive)
	var status_text := _combat_status_text(combat_state)
	_combat_build_value.text = (
		"被动：%s　Skill 1：%s　Skill 2：%s\n战斗状态：%s"
		% [
			passive_text,
			String(primary.get("display_name_zh", "--")),
			secondary_text,
			status_text,
		]
	)


func _profession_passive_text(profession_id: String, passive: Dictionary) -> String:
	match profession_id:
		"warrior":
			return "越战越勇（%d / %d 层）" % [
				int(passive.get("stack_count", 0)),
				int(passive.get("maximum_stacks", 0)),
			]
		"ranger":
			return "猎杀节奏（已触发 %d 次）" % int(
				passive.get("trigger_count", 0)
			)
		"mage":
			return "法力涌动（%d / %d 层）" % [
				int(passive.get("stack_count", 0)),
				int(passive.get("maximum_stacks", 0)),
			]
		_:
			return "--"


func _combat_status_text(combat_state: Dictionary) -> String:
	if combat_state.is_empty():
		return "未在战斗中"
	var simulation_time := float(combat_state.get("simulation_time", 0.0))
	var lines: Array[String] = []
	var effects: Dictionary = combat_state.get("active_player_effects", {})
	var effect_ids: Array = effects.keys()
	effect_ids.sort()
	for effect_id_value in effect_ids:
		var effect_value: Variant = effects.get(effect_id_value)
		if typeof(effect_value) != TYPE_DICTIONARY:
			continue
		var effect: Dictionary = effect_value
		var skill: Dictionary = _skill_repository.call(
			"get_skill", String(effect.get("skill_id", ""))
		)
		var effect_kind := (
			"Debuff"
			if String(effect.get("behavior_type", ""))
			== "target_player_damage_taken_debuff"
			else "Buff"
		)
		lines.append("%s（%s）%.1fs" % [
			String(skill.get("display_name_zh", effect.get("skill_id", "buff"))),
			effect_kind,
			maxf(0.0, float(effect.get("expires_at", 0.0)) - simulation_time),
		])
	var statuses: Dictionary = combat_state.get("active_statuses", {})
	var status_ids: Array = statuses.keys()
	status_ids.sort()
	for status_key_value in status_ids:
		var status_value: Variant = statuses.get(status_key_value)
		if typeof(status_value) != TYPE_DICTIONARY:
			continue
		var status: Dictionary = status_value
		var config: Dictionary = status.get("config", {})
		lines.append("%s %.1fs" % [
			String(config.get("display_name_zh", status.get("status_id", "debuff"))),
			maxf(0.0, float(status.get("expires_at", 0.0)) - simulation_time),
		])
	return "无临时效果" if lines.is_empty() else "｜".join(lines)


func _has_m3_06_runtime() -> bool:
	return (
		_equipment_generator != null
		and _equipment_inventory != null
		and _equipment_manager != null
		and _equipment_comparison_service != null
		and _session_rng != null
		and _root_loot_seed_stream != null
		and _loot_repository != null
		and _loot_generator != null
		and _session_loot_bridge != null
		and _loot_inventory_collector != null
	)


func _has_m6_05_runtime() -> bool:
	return (
		_has_m3_06_runtime()
		and _resource_wallet != null
		and _auto_salvage_settings != null
		and _feature_unlock_resolver != null
		and _equipment_salvage_service != null
		and _equipment_lock_service != null
		and _safe_common_auto_salvage_policy != null
		and _auto_salvage_service != null
		and _slot_enhancement_service != null
		and _equipment_evaluation_service != null
		and _equipment_recommendation_classifier != null
	)


func _has_m9_runtime() -> bool:
	return (
		_has_m3_06_runtime()
		and _equipment_evaluation_service != null
		and _equipment_recommendation_classifier != null
	)


func _has_cave_ui_runtime() -> bool:
	return (
		_character_state != null
		and _cultivation_state != null
		and _resource_wallet != null
		and _cultivation_rules != null
		and _cultivation_gameplay_service != null
		and _alchemy_service != null
		and _feature_unlock_resolver != null
		and not _cultivation_config.is_empty()
		and not _alchemy_config.is_empty()
		and not _resources_config.is_empty()
		and _object_has_method(_cultivation_state, "to_dictionary")
		and _object_has_method(_cultivation_rules, "is_valid")
		and bool(_cultivation_rules.call("is_valid"))
		and _object_has_method(_cultivation_gameplay_service, "is_valid")
		and bool(_cultivation_gameplay_service.call("is_valid"))
		and _object_has_method(_alchemy_service, "is_valid")
		and bool(_alchemy_service.call("is_valid"))
	)


func _calculate_final_stats() -> Dictionary:
	var equipment_contribution: Dictionary = {}
	if _equipment_loadout != null and _equipment_stat_aggregator != null:
		var contribution_value: Variant = _equipment_stat_aggregator.call(
			"aggregate", _equipment_loadout
		)
		if (
			typeof(contribution_value) != TYPE_DICTIONARY
			or (contribution_value as Dictionary).is_empty()
		):
			return {}
		equipment_contribution = (contribution_value as Dictionary).duplicate(true)
	var cultivation_contribution: Dictionary = {}
	if (
		_cultivation_state != null
		and _cultivation_contribution_calculator != null
	):
		var cultivation_value: Variant = _cultivation_state.call("to_dictionary")
		if typeof(cultivation_value) != TYPE_DICTIONARY:
			return {}
		var cultivation_contribution_value: Variant = (
			_cultivation_contribution_calculator.call(
				"calculate", (cultivation_value as Dictionary).duplicate(true)
			)
		)
		if (
			typeof(cultivation_contribution_value) != TYPE_DICTIONARY
			or (cultivation_contribution_value as Dictionary).is_empty()
		):
			return {}
		cultivation_contribution = (
			(cultivation_contribution_value as Dictionary).duplicate(true)
		)
	return StatCalculatorScript.calculate(
		_character_state,
		_core_stats_config,
		_professions_config,
		equipment_contribution,
		cultivation_contribution,
	)


func _refresh_player_panel(
	character: Dictionary,
	final_stats: Dictionary,
	combat_state: Dictionary,
	last_result: Dictionary,
	session_state: Dictionary,
	breakthrough_evaluation: Dictionary
) -> void:
	var level := int(character.get("level", 0))
	var required_level := int(breakthrough_evaluation.get("required_level", 0))
	_level_value.text = (
		"Lv.%d / %d" % [level, required_level]
		if required_level > 0
		else "Lv.%d / --" % level
	)
	var realm_id := String(character.get("major_realm", ""))
	_realm_value.text = String(
		_breakthrough_ui_formatter.call(
			"realm_layer_name",
			realm_id,
			int(character.get("minor_layer", 0)),
		)
	)
	var profession_id := String(character.get("profession_id", ""))
	var profession_name := _find_display_name(
		_professions_config.get("professions", []), profession_id
	)
	var profession_level := int(character.get("profession_level", 0))
	_profession_value.text = "%s · Lv.%d" % [
		profession_name,
		profession_level,
	]
	_battle_power_value.text = str(int(_combat_math.call("battle_power", final_stats)))
	_refresh_growth_values(
		character, level, profession_level, breakthrough_evaluation
	)
	_refresh_reward_feedback(session_state)

	var maximum_hp := maxf(0.0, float(final_stats.get("hp", 0.0)))
	var current_hp := maximum_hp
	var player_snapshot := _dictionary_copy(combat_state.get("player"))
	if not player_snapshot.is_empty():
		maximum_hp = float(player_snapshot.get("max_hp", maximum_hp))
		current_hp = float(player_snapshot.get("current_hp", maximum_hp))
	elif not last_result.is_empty():
		current_hp = float(last_result.get("player_hp_remaining", maximum_hp))
	_set_hp_display(_player_hp_bar, _player_hp_label, current_hp, maximum_hp)


func _refresh_growth_values(
	character: Dictionary,
	level: int,
	profession_level: int,
	breakthrough_evaluation: Dictionary
) -> void:
	var character_level_rules: Dictionary = _progression_config.get(
		"character_level", {}
	)
	var character_maximum := int(character_level_rules.get("maximum", 0))
	if character_maximum > 0 and level >= character_maximum:
		var overflow_rate := float(
			character_level_rules.get("overflow_exp_to_cultivation_rate", 0.0)
		)
		_exp_value.text = "MAX（战斗经验按 %s%% 转修为）" % (
			_format_percentage(overflow_rate)
		)
	else:
		var exp_requirement := int(
			_progression_math.call(
				"exp_to_next_level",
				level,
				int(character.get("global_layer", 0)),
			)
		)
		_exp_value.text = _format_current_requirement(
			int(character.get("current_exp", 0)), exp_requirement
		)

	var profession_rules: Dictionary = _progression_config.get(
		"profession_level", {}
	)
	var profession_maximum := int(profession_rules.get("alpha_maximum", 0))
	if profession_maximum > 0 and profession_level >= profession_maximum:
		_profession_exp_value.text = "MAX"
	else:
		var profession_requirement := int(
			_progression_math.call(
				"profession_exp_to_next", profession_level
			)
		)
		_profession_exp_value.text = _format_current_requirement(
			int(character.get("profession_exp", 0)), profession_requirement
		)

	_cultivation_value.text = _format_current_requirement(
		int(breakthrough_evaluation.get("current_cultivation", 0)),
		int(breakthrough_evaluation.get("required_cultivation", 0)),
	)

	_gold_value.text = "--"
	if _object_has_method(_resource_wallet, "get_gold"):
		_gold_value.text = str(int(_resource_wallet.call("get_gold")))
	_equipment_essence_label.text = _find_display_name(
		_resources_config.get("resources", []), "equipment_essence"
	)
	if _equipment_essence_label.text.is_empty():
		_equipment_essence_label.text = "装备精华"
	_equipment_essence_value.text = "--"
	if _object_has_method(_resource_wallet, "get_material"):
		_equipment_essence_value.text = str(
			int(_resource_wallet.call("get_material", "equipment_essence"))
		)


func _refresh_reward_feedback(session_state: Dictionary) -> void:
	var settlement := _dictionary_copy(
		session_state.get("last_reward_settlement")
	)
	_last_reward_value.text = _reward_feedback_text(settlement)
	_growth_feedback_value.text = _growth_feedback_text(settlement)


func _reward_feedback_text(settlement: Dictionary) -> String:
	if not _is_successful_settlement(settlement):
		return "--"

	var grant := _dictionary_copy(settlement.get("grant"))
	var character_progression := _dictionary_copy(
		settlement.get("character_progression")
	)
	var profession_progression := _dictionary_copy(
		settlement.get("profession_progression")
	)
	var profession_id := String(
		profession_progression.get(
			"profession_id", settlement.get("profession_id_snapshot", "")
		)
	)
	var profession_name := _find_display_name(
		_professions_config.get("professions", []), profession_id
	)
	var cultivation_gained := int(
		character_progression.get(
			"total_cultivation_gained", grant.get("cultivation", 0)
		)
	)
	var reward_lines: Array[String] = [
		"经验 +%d" % int(grant.get("character_exp", 0)),
		"修为 +%d" % cultivation_gained,
		"金币 +%d" % int(settlement.get("gold_gained", 0)),
		"%s经验 +%d" % [
			profession_name,
			int(
				profession_progression.get(
					"profession_exp_granted",
					grant.get("profession_exp", 0),
				)
			),
		],
	]
	var overflow_exp := int(character_progression.get("overflow_exp", 0))
	if overflow_exp > 0:
		reward_lines.append(
			"经验溢出 %d → 修为 +%d" % [
				overflow_exp,
				int(character_progression.get("overflow_cultivation", 0)),
			]
		)
	var first_clear_bonus := int(
		grant.get("boss_first_clear_exp_bonus", 0)
	)
	if first_clear_bonus > 0:
		reward_lines.append("首通经验加成 +%d" % first_clear_bonus)
	return "\n".join(reward_lines)


func _growth_feedback_text(settlement: Dictionary) -> String:
	if not _is_successful_settlement(settlement):
		return "--"
	var character_progression := _dictionary_copy(
		settlement.get("character_progression")
	)
	var profession_progression := _dictionary_copy(
		settlement.get("profession_progression")
	)
	var profession_id := String(
		profession_progression.get(
			"profession_id", settlement.get("profession_id_snapshot", "")
		)
	)
	var profession_name := _find_display_name(
		_professions_config.get("professions", []), profession_id
	)
	var growth_lines: Array[String] = []
	var character_levels_gained := int(
		character_progression.get("character_levels_gained", 0)
	)
	if character_levels_gained > 0:
		growth_lines.append(
			"角色升级：Lv.%d → Lv.%d（+%d）" % [
				int(character_progression.get("character_level_before", 0)),
				int(character_progression.get("character_level_after", 0)),
				character_levels_gained,
			]
		)
	var profession_levels_gained := int(
		profession_progression.get("profession_levels_gained", 0)
	)
	if profession_levels_gained > 0:
		growth_lines.append(
			"%s升级：Lv.%d → Lv.%d（+%d）" % [
				profession_name,
				int(profession_progression.get("profession_level_before", 0)),
				int(profession_progression.get("profession_level_after", 0)),
				profession_levels_gained,
			]
		)
	var milestones_value: Variant = profession_progression.get(
		"milestones_reached", []
	)
	if typeof(milestones_value) == TYPE_ARRAY:
		for milestone_value in milestones_value:
			if typeof(milestone_value) != TYPE_INT:
				continue
			growth_lines.append(
				"职业里程碑：%s Lv.%d" % [
					profession_name,
					int(milestone_value),
				]
			)
	return "--" if growth_lines.is_empty() else "\n".join(growth_lines)


func _is_successful_settlement(settlement: Dictionary) -> bool:
	if settlement.is_empty() or not String(settlement.get("error", "")).is_empty():
		return false
	return bool(settlement.get("success", false))


func _format_current_requirement(current_value: int, requirement: int) -> String:
	if requirement <= 0:
		return "%d / --" % current_value
	return "%d / %d" % [current_value, requirement]


func _format_percentage(rate: float) -> String:
	var percentage := rate * 100.0
	if is_equal_approx(percentage, float(roundi(percentage))):
		return str(roundi(percentage))
	return "%.1f" % percentage


func _refresh_encounter_panel(
	session_state: Dictionary,
	combat_state: Dictionary,
	stage: Dictionary,
	last_result: Dictionary
) -> void:
	var region_id := String(stage.get("region_id", ""))
	_region_value.text = _find_display_name(
		_stages_config.get("regions", []), region_id
	)
	var stage_number := int(session_state.get("current_stage_number", 0))
	_stage_value.text = "第 %d 关" % stage_number

	var enemy_snapshot := _dictionary_copy(combat_state.get("enemy"))
	var enemy_type_id := String(stage.get("enemy_type_id", ""))
	if not enemy_snapshot.is_empty():
		enemy_type_id = String(
			enemy_snapshot.get("enemy_type_id", enemy_type_id)
		)
	_enemy_type_value.text = UITextCatalogScript.enemy_type_name(enemy_type_id)
	_refresh_boss_mechanic_projection(
		stage,
		enemy_snapshot,
		_dictionary_copy(combat_state.get("boss_mechanic")),
	)

	var enemy_maximum_hp := maxf(0.0, float(stage.get("hp", 0.0)))
	var enemy_current_hp := 0.0
	if not enemy_snapshot.is_empty():
		enemy_maximum_hp = float(
			enemy_snapshot.get("max_hp", enemy_maximum_hp)
		)
		enemy_current_hp = float(
			enemy_snapshot.get("current_hp", enemy_maximum_hp)
		)
	elif not last_result.is_empty():
		enemy_current_hp = float(last_result.get("enemy_hp_remaining", 0.0))
	_set_hp_display(
		_enemy_hp_bar, _enemy_hp_label, enemy_current_hp, enemy_maximum_hp
	)

	var phase_id := String(session_state.get("phase", "idle"))
	_phase_value.text = UITextCatalogScript.phase_name(phase_id)
	if (
		bool(session_state.get("is_paused", false))
		and phase_id in ["battle", "intermission", "revive"]
	):
		_phase_value.text += "（已暂停）"
	_refresh_progression_status(session_state)
	_refresh_technical_stop(phase_id, session_state)
	_refresh_boss_hint(combat_state, enemy_type_id)


func _refresh_boss_mechanic_projection(
	stage: Dictionary,
	enemy_snapshot: Dictionary,
	runtime_snapshot: Dictionary
) -> void:
	var projection: Dictionary = BossMechanicPresenterScript.create_projection(
		stage, enemy_snapshot, runtime_snapshot
	)
	_boss_mechanic_header.text = String(projection.get("header", ""))
	_boss_mechanic_description.text = String(
		projection.get("description", "")
	)
	_boss_mechanic_state.text = String(projection.get("state", ""))
	var is_visible := bool(projection.get("visible", false))
	_boss_mechanic_section.visible = is_visible
	_combat_log.custom_minimum_size.y = (
		BOSS_COMBAT_LOG_MINIMUM_HEIGHT
		if is_visible
		else DEFAULT_COMBAT_LOG_MINIMUM_HEIGHT
	)


func _refresh_statistics_panel(
	session_state: Dictionary,
	combat_state: Dictionary,
	last_result: Dictionary
) -> void:
	_dps_value.text = _format_last_dps(last_result)
	var simulation_time := float(last_result.get("duration_seconds", 0.0))
	if not combat_state.is_empty():
		simulation_time = float(combat_state.get("simulation_time", 0.0))
	_battle_time_value.text = "%.2f 秒" % simulation_time

	var phase_id := String(session_state.get("phase", "idle"))
	if phase_id == "technical_stop":
		_outcome_value.text = "技术停止"
	elif last_result.is_empty():
		_outcome_value.text = "--"
	else:
		_outcome_value.text = UITextCatalogScript.outcome_name(
			String(last_result.get("outcome", ""))
		)

	var metrics := _dictionary_copy(combat_state.get("metrics"))
	if metrics.is_empty():
		metrics = last_result
	_basic_attack_value.text = str(
		int(metrics.get("player_basic_attack_count", 0))
	)
	_skill_cast_value.text = str(int(metrics.get("skill_cast_count", 0)))
	_critical_value.text = str(int(metrics.get("critical_hit_count", 0)))
	_highest_cleared_value.text = str(
		int(session_state.get("highest_cleared_stage", 0))
	)
	_boss_failure_value.text = str(
		int(session_state.get("consecutive_boss_failures", 0))
	)


func _refresh_progression_status(session_state: Dictionary) -> void:
	if bool(session_state.get("progression_complete", false)):
		_progression_value.text = "Alpha 关卡已全部完成"
		return
	if bool(session_state.get("progression_blocked_by_boss", false)):
		if int(session_state.get("pending_challenge_stage", 0)) > 0:
			_progression_value.text = "已登记下一场继续挑战"
		else:
			_progression_value.text = "已退回稳定关卡，可调整后继续挑战"
		return
	_progression_value.text = "连续通关：第 %d 关" % int(
		session_state.get("highest_cleared_stage", 0)
	)


func _refresh_farming_panel(
	session_state: Dictionary, last_result: Dictionary
) -> Dictionary:
	_refresh_progression_target(session_state)
	_refresh_farming_stage_options(session_state)
	var resolver = FarmingStageResolverScript.new()
	var resolved: Dictionary = resolver.resolve(session_state, _stage_repository)
	_refresh_resolved_farming_state(session_state, last_result, resolved)
	return resolved


func _refresh_office_panel(
	session_state: Dictionary,
	stage: Dictionary,
	character: Dictionary,
	last_result: Dictionary,
	breakthrough_evaluation: Dictionary,
	resolved_farming: Dictionary,
) -> void:
	var mode := String(
		session_state.get(
			"online_activity_mode", FarmingStageResolverScript.MODE_PROGRESSION
		)
	)
	var activity_text := (
		"挂机" if mode == FarmingStageResolverScript.MODE_FARMING else "推进"
	)
	var phase_text := UITextCatalogScript.phase_name(
		String(session_state.get("phase", "idle"))
	)
	if bool(session_state.get("is_paused", false)):
		phase_text += "（已暂停）"
	_office_activity_value.text = "%s · %s" % [activity_text, phase_text]

	var stage_number := int(session_state.get("current_stage_number", 0))
	var region_name := _find_display_name(
		_stages_config.get("regions", []), String(stage.get("region_id", ""))
	)
	_office_location_value.text = "%s · 第 %d 关" % [
		region_name if not region_name.is_empty() else "未知区域",
		stage_number,
	]
	_office_progression_target_value.text = _progression_target_text(
		session_state
	)
	if bool(resolved_farming.get("success", false)):
		_office_farming_value.text = _current_farming_text(
			session_state,
			resolved_farming,
			bool(resolved_farming.get("has_stage", false)),
		)
	else:
		_office_farming_value.text = "当前挂机：状态不可用"

	_office_character_value.text = _office_character_text(character)
	_office_resources_value.text = _office_resources_text(character)
	_office_efficiency_value.text = _office_efficiency_text(last_result)
	var settlement := _dictionary_copy(
		session_state.get("last_reward_settlement")
	)
	_office_reward_value.text = _compact_feedback_text(
		_reward_feedback_text(settlement)
	)
	var growth_text := _compact_feedback_text(
		_growth_feedback_text(settlement)
	)
	if bool(breakthrough_evaluation.get("is_eligible", false)):
		growth_text = (
			"突破已可用"
			if growth_text == "--"
			else "%s · 突破已可用" % growth_text
		)
	_office_growth_value.text = "最近成长：%s" % growth_text
	var major_event_text := _presentation_major_event_text(session_state)
	_office_major_event_value.text = "重大事件：%s" % (
		major_event_text if not major_event_text.is_empty() else "--"
	)


func _refresh_static_major_event_surface(session_state: Dictionary) -> void:
	var snapshot := get_client_settings_snapshot()
	if not _valid_client_settings_snapshot(snapshot):
		snapshot = ClientSettingsServiceScript.default_snapshot()
	var major_event_text := _presentation_major_event_text(session_state)
	var should_display := (
		not bool(snapshot[ClientSettingsServiceScript.OFFICE_MODE_KEY])
		and bool(snapshot[ClientSettingsServiceScript.STATIC_PRESENTATION_KEY])
		and not major_event_text.is_empty()
	)
	_static_major_event_value.visible = should_display
	_static_major_event_value.text = (
		"最近重大事件：%s" % major_event_text if should_display else ""
	)


func _presentation_major_event_text(session_state: Dictionary) -> String:
	if not _office_major_event_text.is_empty():
		return _office_major_event_text
	if String(session_state.get("phase", "")) == "technical_stop":
		return "运行遇到技术问题"
	return ""


func _office_character_text(character: Dictionary) -> String:
	var realm_text := String(
		_breakthrough_ui_formatter.call(
			"realm_layer_name",
			String(character.get("major_realm", "")),
			int(character.get("minor_layer", 0)),
		)
	)
	var profession_name := _find_display_name(
		_professions_config.get("professions", []),
		String(character.get("profession_id", "")),
	)
	return "Lv.%d · %s · %s Lv.%d" % [
		int(character.get("level", 0)),
		realm_text,
		profession_name,
		int(character.get("profession_level", 0)),
	]


func _office_resources_text(character: Dictionary) -> String:
	var gold_text := "--"
	if _object_has_method(_resource_wallet, "get_gold"):
		gold_text = str(int(_resource_wallet.call("get_gold")))
	var equipment_essence_text := "--"
	if _object_has_method(_resource_wallet, "get_material"):
		equipment_essence_text = str(
			int(_resource_wallet.call("get_material", "equipment_essence"))
		)
	return "金币 %s · 修为 %d · 装备精华 %s" % [
		gold_text,
		int(character.get("cultivation", 0)),
		equipment_essence_text,
	]


func _office_efficiency_text(last_result: Dictionary) -> String:
	if last_result.is_empty():
		return "执行效率：--"
	var outcome_text := UITextCatalogScript.outcome_name(
		String(last_result.get("outcome", ""))
	)
	var duration_seconds := float(last_result.get("duration_seconds", 0.0))
	var time_epsilon := float(_combat_runtime_config.get("time_epsilon", 0.0))
	if duration_seconds <= time_epsilon:
		return "上一场：%s · 瞬杀" % outcome_text
	return "上一场：%s · %.2f 秒 · DPS %.1f" % [
		outcome_text,
		duration_seconds,
		float(last_result.get("average_dps", 0.0)),
	]


func _compact_feedback_text(feedback_text: String) -> String:
	return feedback_text.replace("\n", " · ")


func _consume_office_major_events() -> void:
	if not _object_has_method(_session_controller, "get_session_events_since"):
		return
	var events_value: Variant = _session_controller.call(
		"get_session_events_since", _office_event_cursor
	)
	if typeof(events_value) != TYPE_ARRAY:
		return
	for event_value in events_value as Array:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		_office_event_cursor = maxi(
			_office_event_cursor,
			int(event.get("sequence", _office_event_cursor)),
		)
		var message := _office_major_event_message(
			String(event.get("type", "")),
			_dictionary_copy(event.get("payload")),
		)
		if not message.is_empty():
			_office_major_event_text = message
			_request_immediate_presentation_refresh()


func _observe_retained_equipment_from_final_ownership(
	instance_ids_value: Variant
) -> void:
	if (
		typeof(instance_ids_value) != TYPE_ARRAY
		or not _object_has_method(_equipment_inventory, "has_item")
	):
		return
	var retained_count := 0
	var observed_ids: Dictionary = {}
	for instance_id_value in instance_ids_value as Array:
		if (
			typeof(instance_id_value) != TYPE_STRING
			and typeof(instance_id_value) != TYPE_STRING_NAME
		):
			continue
		var instance_id := String(instance_id_value)
		if instance_id.is_empty() or observed_ids.has(instance_id):
			continue
		observed_ids[instance_id] = true
		if bool(_equipment_inventory.call("has_item", instance_id)):
			retained_count += 1
	if retained_count > 0:
		_pending_retained_equipment_count += retained_count
		_request_immediate_presentation_refresh()


func _consume_pending_retained_equipment_event() -> void:
	if _pending_retained_equipment_count <= 0:
		return
	_office_major_event_text = "获得新装备 ×%d" % (
		_pending_retained_equipment_count
	)
	_pending_retained_equipment_count = 0
	_request_immediate_presentation_refresh()


func _office_major_event_message(
	event_type: String, payload: Dictionary
) -> String:
	match event_type:
		"battle_finished":
			var result := _dictionary_copy(payload.get("result"))
			if result.is_empty():
				result = _dictionary_copy(payload.get("combat_result"))
			var outcome := String(
				payload.get("outcome", result.get("outcome", ""))
			)
			return "本场战斗失败" if outcome == "defeat" else ""
		"stage_cleared":
			var cleared_stage := _event_payload_int(
				payload,
				["stage_number", "cleared_stage_number", "highest_cleared_stage"],
			)
			return "已通关第 %d 关" % cleared_stage if cleared_stage > 0 else "已通关新关卡"
		"progression_completed":
			return "主线推进已完成"
		"character_level_changed":
			var character_level := _event_payload_int(
				payload,
				["level_after", "new_level", "character_level_after"],
			)
			return "角色升级至 Lv.%d" % character_level if character_level > 0 else "角色等级提升"
		"profession_level_changed":
			var profession_level := _event_payload_int(
				payload,
				["level_after", "new_level", "profession_level_after"],
			)
			return "职业升级至 Lv.%d" % profession_level if profession_level > 0 else "职业等级提升"
		"profession_milestone_reached":
			var milestone_level := _event_payload_int(
				payload,
				["milestone_level", "level", "profession_level"],
			)
			return "职业里程碑 Lv.%d" % milestone_level if milestone_level > 0 else "达成职业里程碑"
		"breakthrough_succeeded":
			return "突破成功"
		"breakthrough_rejected":
			return "突破条件尚未满足"
		"boss_fallback_applied":
			return "Boss 连续失败，已返回挂机"
		"progression_challenge_return_applied":
			return "推进失败，已返回挂机"
		"online_activity_mode_changed":
			var mode := String(
				payload.get(
					"online_activity_mode",
					payload.get(
						"new_mode",
						payload.get(
							"new_online_activity_mode",
							payload.get("to_mode", payload.get("mode", "")),
						),
					),
				)
			)
			if mode not in [
				FarmingStageResolverScript.MODE_PROGRESSION,
				FarmingStageResolverScript.MODE_FARMING,
			]:
				return ""
			return "已切换为%s" % (
				"挂机" if mode == FarmingStageResolverScript.MODE_FARMING else "推进"
			)
		"technical_stop":
			return "运行遇到技术问题"
	return ""


func _event_payload_int(payload: Dictionary, keys: Array[String]) -> int:
	for key in keys:
		if payload.has(key):
			return int(payload[key])
	for nested_key in ["result", "character_progression", "profession_progression"]:
		var nested := _dictionary_copy(payload.get(nested_key))
		for key in keys:
			if nested.has(key):
				return int(nested[key])
		for child_key in ["character_progression", "profession_progression"]:
			var child := _dictionary_copy(nested.get(child_key))
			for key in keys:
				if child.has(key):
					return int(child[key])
	return 0


func _refresh_resolved_farming_state(
	session_state: Dictionary,
	last_result: Dictionary,
	resolved: Dictionary,
) -> void:
	if not bool(resolved.get("success", false)):
		_current_farming_value.text = "当前挂机：状态不可用"
		_farming_stage_option.disabled = true
		_go_farming_button.disabled = true
		_continue_progression_button.disabled = true
		_farming_hint.text = ""
		_farming_hint.visible = false
		_record_runtime_error("挂机状态解析失败，请检查存档与关卡配置")
		return
	var has_farming_stage := bool(resolved.get("has_stage", false))
	_refresh_current_farming_text(session_state, resolved, has_farming_stage)
	_refresh_farming_controls_and_hint(
		session_state, last_result, has_farming_stage
	)


func _refresh_current_farming_text(
	session_state: Dictionary,
	resolved: Dictionary,
	has_farming_stage: bool,
) -> void:
	_current_farming_value.text = _current_farming_text(
		session_state, resolved, has_farming_stage
	)


func _current_farming_text(
	session_state: Dictionary,
	resolved: Dictionary,
	has_farming_stage: bool,
) -> String:
	var selected := int(session_state.get("selected_farming_stage_number", 0))
	if not has_farming_stage:
		return "当前挂机：自动（暂无已通关普通关）"
	if selected == 0:
		return (
			"当前挂机：自动最高稳定普通关（第 %d 关）"
			% int(resolved.get("stage_number", 0))
		)
	return _explicit_farming_text(selected)


func _explicit_farming_text(stage_number: int) -> String:
	var stage := _dictionary_copy(_stage_repository.call("get_stage", stage_number))
	var region_name := _find_display_name(
		_stages_config.get("regions", []),
		String(stage.get("region_id", "")),
	)
	return "当前挂机：第 %d 关 · %s" % [stage_number, region_name]


func _refresh_farming_controls_and_hint(
	session_state: Dictionary,
	last_result: Dictionary,
	has_farming_stage: bool,
) -> void:
	var is_technical_stop := String(session_state.get("phase", "")) == "technical_stop"
	var mode := String(session_state.get("online_activity_mode", "progression"))
	_farming_stage_option.disabled = is_technical_stop
	_go_farming_button.disabled = (
		is_technical_stop
		or not has_farming_stage
		or mode == FarmingStageResolverScript.MODE_FARMING
	)
	_continue_progression_button.disabled = (
		is_technical_stop
		or bool(session_state.get("progression_complete", false))
		or mode == FarmingStageResolverScript.MODE_PROGRESSION
	)
	_continue_progression_button.text = "继续推进"
	_refresh_farming_hint(session_state, last_result, has_farming_stage)


func _refresh_progression_target(session_state: Dictionary) -> void:
	_progression_target_value.text = _progression_target_text(session_state)


func _progression_target_text(session_state: Dictionary) -> String:
	if bool(session_state.get("progression_complete", false)):
		return "推进目标：已完成（第 %d 关）" % (
			_final_stage_number()
		)
	var target_number := int(session_state.get("highest_cleared_stage", 0)) + 1
	var target := _dictionary_copy(_stage_repository.call("get_stage", target_number))
	if target.is_empty() or int(target.get("number", 0)) != target_number:
		_record_runtime_error("推进目标解析失败，请检查长期进度与关卡配置")
		return "推进目标：状态不可用"
	return "推进目标：第 %d 关 · %s" % [
		target_number,
		UITextCatalogScript.enemy_type_name(String(target.get("enemy_type_id", ""))),
	]


func _final_stage_number() -> int:
	var stage_numbers_value: Variant = _stage_repository.call("get_stage_numbers")
	if (
		typeof(stage_numbers_value) != TYPE_ARRAY
		or (stage_numbers_value as Array).is_empty()
	):
		return 0
	return int((stage_numbers_value as Array)[-1])


func _refresh_farming_stage_options(session_state: Dictionary) -> void:
	var available := _available_farming_stage_numbers(
		int(session_state.get("highest_cleared_stage", 0))
	)
	if available != _farming_option_stage_numbers:
		_refreshing_farming_option = true
		_farming_stage_option.clear()
		for stage_number in available:
			var item_index := _farming_stage_option.item_count
			_farming_stage_option.add_item(_farming_option_text(stage_number))
			_farming_stage_option.set_item_metadata(item_index, stage_number)
		_farming_option_stage_numbers = available.duplicate()
		_refreshing_farming_option = false
	_select_farming_stage_option(
		int(session_state.get("selected_farming_stage_number", 0))
	)


func _available_farming_stage_numbers(highest_cleared: int) -> Array[int]:
	var result: Array[int] = [0]
	var stage_numbers_value: Variant = _stage_repository.call("get_stage_numbers")
	if typeof(stage_numbers_value) != TYPE_ARRAY:
		return result
	for stage_number_value in stage_numbers_value as Array:
		var stage_number := int(stage_number_value)
		if stage_number <= 0 or stage_number > highest_cleared:
			continue
		var stage := _dictionary_copy(_stage_repository.call("get_stage", stage_number))
		if String(stage.get("enemy_type_id", "")) == "normal":
			result.append(stage_number)
	return result


func _farming_option_text(stage_number: int) -> String:
	if stage_number == 0:
		return "自动（最高稳定普通关）"
	var stage := _dictionary_copy(_stage_repository.call("get_stage", stage_number))
	var region_name := _find_display_name(
		_stages_config.get("regions", []), String(stage.get("region_id", ""))
	)
	return "第 %d 关 · %s" % [stage_number, region_name]


func _select_farming_stage_option(stage_number: int) -> void:
	for item_index in range(_farming_stage_option.item_count):
		if int(_farming_stage_option.get_item_metadata(item_index)) != stage_number:
			continue
		if _farming_stage_option.selected != item_index:
			_refreshing_farming_option = true
			_farming_stage_option.select(item_index)
			_refreshing_farming_option = false
		return


func _refresh_farming_hint(
	session_state: Dictionary,
	last_result: Dictionary,
	has_farming_stage: bool,
) -> void:
	_expire_farming_feedback(session_state, last_result, has_farming_stage)
	var hint_text := _farming_feedback_text
	if hint_text.is_empty() and _should_suggest_farming_after_defeat(
		session_state, last_result, has_farming_stage
	):
		hint_text = "推进受阻，可选择已通关普通关挂机获得成长"
	_farming_hint.text = hint_text
	_farming_hint.visible = not hint_text.is_empty()


func _expire_farming_feedback(
	session_state: Dictionary,
	last_result: Dictionary,
	has_farming_stage: bool,
) -> void:
	if _farming_feedback_text.is_empty():
		return
	if (
		_should_suggest_farming_after_defeat(
			session_state, last_result, has_farming_stage
		)
		and (
			last_result != _farming_feedback_last_result
			or int(session_state.get("session_event_sequence", 0))
			!= _farming_feedback_event_sequence
		)
	):
		_clear_farming_feedback()
		return
	if not _farming_feedback_pending_route.is_empty():
		var pending_route := _dictionary_copy(
			session_state.get("pending_route", {})
		)
		if pending_route != _farming_feedback_pending_route:
			_clear_farming_feedback()
		return
	if (
		int(session_state.get("session_event_sequence", 0))
		!= _farming_feedback_event_sequence
	):
		_clear_farming_feedback()


func _should_suggest_farming_after_defeat(
	session_state: Dictionary,
	last_result: Dictionary,
	has_farming_stage: bool,
) -> bool:
	if (
		not has_farming_stage
		or String(session_state.get("online_activity_mode", ""))
		!= FarmingStageResolverScript.MODE_PROGRESSION
		or String(last_result.get("outcome", "")) != "defeat"
	):
		return false
	var stage := _dictionary_copy(
		_stage_repository.call(
			"get_stage", int(session_state.get("current_stage_number", 0))
		)
	)
	return String(stage.get("enemy_type_id", "")) in ["normal", "elite"]


func _refresh_technical_stop(
	phase_id: String, session_state: Dictionary
) -> void:
	_technical_reason.visible = phase_id == "technical_stop"
	if not _technical_reason.visible:
		_technical_reason.text = ""
		return
	var reason_id := String(session_state.get("technical_stop_reason", ""))
	_technical_reason.text = "技术停止：%s" % (
		UITextCatalogScript.technical_reason_name(reason_id)
	)


func _refresh_boss_hint(
	combat_state: Dictionary, enemy_type_id: String
) -> void:
	var hint_seconds := float(
		_session_runtime_config.get("boss_bottleneck_hint_seconds", INF)
	)
	_bottleneck_hint.visible = (
		enemy_type_id == "boss"
		and String(combat_state.get("battle_status", "")) == "running"
		and float(combat_state.get("simulation_time", 0.0)) >= hint_seconds
	)
	_bottleneck_hint.text = (
		"当前构筑可能遇到输出瓶颈" if _bottleneck_hint.visible else ""
	)


func _refresh_controls(session_state: Dictionary) -> void:
	var phase_id := String(session_state.get("phase", "idle"))
	var is_paused := bool(session_state.get("is_paused", false))
	_start_button.disabled = phase_id != "idle"
	_pause_button.disabled = phase_id in ["idle", "technical_stop"]
	_pause_button.text = (
		"继续自动战斗"
		if is_paused and phase_id in ["battle", "intermission", "revive"]
		else "暂停自动战斗"
	)
	_profession_option.disabled = not bool(
		_session_controller.call("can_request_profession_change")
	)
	_select_profession_option(String(_character_state.get("profession_id")))


func _format_last_dps(last_result: Dictionary) -> String:
	if last_result.is_empty():
		return "--"
	var duration_seconds := float(last_result.get("duration_seconds", 0.0))
	var time_epsilon := float(_combat_runtime_config.get("time_epsilon", 0.0))
	if duration_seconds <= time_epsilon:
		return "瞬杀"
	return "%.1f" % float(last_result.get("average_dps", 0.0))


func _set_hp_display(
	progress_bar: ProgressBar,
	value_label: Label,
	current_hp: float,
	maximum_hp: float
) -> void:
	var safe_maximum := maxf(0.0, maximum_hp)
	var safe_current := clampf(current_hp, 0.0, safe_maximum)
	progress_bar.max_value = maxf(1.0, safe_maximum)
	progress_bar.value = safe_current
	value_label.text = "%.1f / %.1f" % [safe_current, safe_maximum]


func _drain_and_display_combat_events() -> void:
	var envelopes_value: Variant = _session_controller.call(
		"drain_pending_combat_events"
	)
	if typeof(envelopes_value) != TYPE_ARRAY:
		return
	consume_combat_event_envelopes(envelopes_value)


func _update_combat_log_text() -> void:
	if not is_instance_valid(_combat_log):
		return
	_combat_log.text = "\n".join(_visible_log_lines)
	_combat_log_visual_dirty = false


func _flush_combat_log_visual_if_allowed() -> void:
	if not _combat_log_visual_dirty or not _combat_log_visual_updates_allowed():
		return
	_update_combat_log_text()


func _combat_log_visual_updates_allowed() -> bool:
	var snapshot := get_client_settings_snapshot()
	if not _valid_client_settings_snapshot(snapshot):
		snapshot = ClientSettingsServiceScript.default_snapshot()
	return (
		not bool(snapshot[ClientSettingsServiceScript.OFFICE_MODE_KEY])
		and not bool(
			snapshot[ClientSettingsServiceScript.STATIC_PRESENTATION_KEY]
		)
	)


func _on_start_pressed() -> void:
	if not _runtime_ready:
		return
	_session_controller.call("start_auto_battle")
	_drain_and_display_combat_events()
	refresh_from_session()


func _on_pause_pressed() -> void:
	if not _runtime_ready:
		return
	var session_state := _dictionary_copy(_session_controller.call("get_state"))
	if bool(session_state.get("is_paused", false)):
		_session_controller.call("resume_auto_battle")
	else:
		_session_controller.call("pause_auto_battle")
	refresh_from_session()


func _on_farming_stage_selected(item_index: int) -> void:
	if (
		not _runtime_ready
		or _refreshing_farming_option
		or item_index < 0
		or item_index >= _farming_stage_option.item_count
	):
		return
	var stage_number := int(_farming_stage_option.get_item_metadata(item_index))
	var was_active_battle := _has_active_battle_snapshot()
	var response := _dictionary_copy(
		_session_controller.call("request_farming_selection", stage_number)
	)
	_observe_session_save_events()
	_handle_farming_request_response(response, "selection", was_active_battle)
	refresh_from_session()


func _on_go_farming_pressed() -> void:
	if not _runtime_ready or _go_farming_button.disabled:
		return
	var was_active_battle := _has_active_battle_snapshot()
	var response := _dictionary_copy(
		_session_controller.call("request_go_farming")
	)
	_observe_session_save_events()
	_handle_farming_request_response(response, "go_farming", was_active_battle)
	refresh_from_session()


func _on_continue_progression_pressed() -> void:
	if not _runtime_ready or _continue_progression_button.disabled:
		return
	var was_active_battle := _has_active_battle_snapshot()
	var response := _dictionary_copy(
		_session_controller.call("request_continue_progression")
	)
	_observe_session_save_events()
	_handle_farming_request_response(
		response, "continue_progression", was_active_battle
	)
	refresh_from_session()


func _handle_farming_request_response(
	response: Dictionary,
	action: String,
	was_active_battle: bool,
) -> void:
	if response.is_empty() or bool(response.get("technical_failure", false)):
		_clear_farming_feedback()
		_record_runtime_error("挂机控制请求失败，请检查长期状态与关卡配置")
		return
	if bool(response.get("gameplay_rejection", false)):
		_set_farming_feedback(
			_farming_rejection_text(String(response.get("error", "")))
		)
		return
	if bool(response.get("idempotent", false)):
		_set_farming_feedback(_farming_no_op_text(action))
		return
	if not bool(response.get("accepted", false)):
		_set_farming_feedback("当前状态不能执行该操作")
		return
	var pending_route_changed := bool(
		response.get("pending_route_changed", false)
	)
	var pending_route := _dictionary_copy(response.get("pending_route", {}))
	var applies_after_active_battle := (
		was_active_battle
		and not pending_route.is_empty()
		and (action != "selection" or pending_route_changed)
	)
	var feedback_text := ""
	match action:
		"selection":
			feedback_text = (
				"挂机目标已更新，本场结束后生效"
				if applies_after_active_battle
				else "挂机目标已更新"
			)
		"go_farming":
			feedback_text = (
				"已登记前往挂机，本场结束后生效"
				if applies_after_active_battle
				else "已登记前往挂机"
			)
		"continue_progression":
			feedback_text = (
				"已登记继续推进，本场结束后生效"
				if applies_after_active_battle
				else "已登记继续推进"
			)
	_set_farming_feedback(
		feedback_text,
		pending_route if applies_after_active_battle else {},
	)


func _set_farming_feedback(
	feedback_text: String,
	pending_route: Dictionary = {},
) -> void:
	var session_state := _dictionary_copy(_session_controller.call("get_state"))
	_farming_feedback_text = feedback_text
	_farming_feedback_event_sequence = int(
		session_state.get("session_event_sequence", 0)
	)
	_farming_feedback_pending_route = pending_route.duplicate(true)
	_farming_feedback_last_result = _dictionary_copy(
		session_state.get("last_combat_result", {})
	)


func _clear_farming_feedback() -> void:
	_farming_feedback_text = ""
	_farming_feedback_event_sequence = -1
	_farming_feedback_pending_route.clear()
	_farming_feedback_last_result.clear()


func _farming_rejection_text(error_id: String) -> String:
	match error_id:
		"no_farming_stage":
			return "暂无已通关普通关可供挂机"
		"progression_complete":
			return "推进已完成，无需继续推进"
		"invalid_farming_selection":
			return "该关卡不能作为挂机目标"
		"progression_target_unavailable":
			return "当前没有可用的推进目标"
		_:
			return "当前状态不能执行该操作"


func _farming_no_op_text(action: String) -> String:
	match action:
		"selection":
			return "挂机目标未变化"
		"go_farming":
			return "当前已在挂机模式"
		"continue_progression":
			return "当前已在推进模式"
		_:
			return "当前状态未变化"


func _has_active_battle_snapshot() -> bool:
	var session_state := _dictionary_copy(_session_controller.call("get_state"))
	if String(session_state.get("phase", "")) != "battle":
		return false
	return not _dictionary_copy(
		_session_controller.call("get_current_combat_state")
	).is_empty()


func _on_equipment_button_pressed() -> void:
	if not _runtime_ready or _equipment_panel == null:
		return
	if _equipment_panel.visible:
		_equipment_panel.call("close_panel")
	else:
		_equipment_panel.call("open_panel")
	_equipment_button.text = "关闭装备" if _equipment_panel.visible else "装备"


func _on_cave_button_pressed() -> void:
	if not _runtime_ready or _cave_panel == null:
		return
	if _cave_panel.visible:
		_cave_panel.call("close_panel")
	else:
		_cave_panel.call("open_panel")
	_cave_button.text = "关闭洞府" if _cave_panel.visible else "洞府"


func _on_breakthrough_pressed() -> void:
	if not _runtime_ready or _breakthrough_button.disabled:
		return
	var response := _dictionary_copy(
		_session_controller.call("request_breakthrough")
	)
	if bool(response.get("pending", false)):
		_breakthrough_feedback_text = String(
			_breakthrough_ui_formatter.call("pending_feedback")
		)
	else:
		var result := _dictionary_copy(response.get("result"))
		if not result.is_empty():
			_breakthrough_feedback_text = String(
				_breakthrough_ui_formatter.call("result_feedback", result)
			)
	_observe_session_save_events()
	_consume_breakthrough_events()
	refresh_from_session()


func _on_equipment_panel_closed() -> void:
	_equipment_button.text = "装备"


func _on_cave_panel_closed() -> void:
	_cave_button.text = "洞府"


func _on_equipment_changed() -> void:
	_mark_save_dirty()
	refresh_from_session()


func _on_gameplay_settings_changed() -> void:
	_mark_save_dirty()
	refresh_from_session()


func _on_cave_gameplay_changed() -> void:
	_mark_save_dirty()
	refresh_from_session()


func _on_debug_live_progression_changed() -> void:
	_mark_save_dirty()
	refresh_from_session()


func _on_profession_selected(item_index: int) -> void:
	if not _runtime_ready or item_index < 0 or item_index >= _profession_option.item_count:
		return
	var profession_id := String(_profession_option.get_item_metadata(item_index))
	var current_profession_id := String(_character_state.get("profession_id"))
	if profession_id == current_profession_id:
		refresh_from_session()
		return
	if bool(_session_controller.call("request_profession_change", profession_id)):
		_observe_session_save_events()
		_pending_profession_hint_id = profession_id
		_profession_change_hint.text = "已切换为%s，下场战斗生效" % (
			_find_display_name(
				_professions_config.get("professions", []), profession_id
			)
		)
		_profession_change_hint.visible = true
	else:
		_profession_change_hint.text = "当前状态不能切换职业"
		_profession_change_hint.visible = true
	refresh_from_session()


func _show_initialization_error() -> void:
	_phase_value.text = "技术停止"
	_technical_reason.visible = true
	_technical_reason.text = "初始化失败：%s" % _initialization_error
	_bottleneck_hint.visible = false
	_start_button.disabled = true
	_pause_button.disabled = true
	_continue_progression_button.disabled = true
	_go_farming_button.disabled = true
	_farming_stage_option.disabled = true
	_equipment_button.disabled = true
	_breakthrough_button.disabled = true
	_profession_option.disabled = true
	_profession_change_hint.visible = false


func _refresh_breakthrough_panel(
	evaluation: Dictionary,
	session_state: Dictionary
) -> void:
	if evaluation.is_empty() or _breakthrough_ui_formatter == null:
		_breakthrough_readiness_value.text = "--%"
		_breakthrough_materials_label.visible = false
		_breakthrough_materials_value.visible = false
		_breakthrough_blockers_value.text = "突破信息暂不可用"
		_breakthrough_button.disabled = true
		_breakthrough_button.text = "突破"
		return
	_breakthrough_readiness_value.text = "%d%%" % int(
		evaluation.get("readiness_percent", 0)
	)
	var materials_text := String(
		_breakthrough_ui_formatter.call("material_requirements", evaluation)
	)
	var has_materials := not materials_text.is_empty()
	_breakthrough_materials_label.visible = has_materials
	_breakthrough_materials_value.visible = has_materials
	_breakthrough_materials_value.text = materials_text
	var pending := not _dictionary_copy(
		session_state.get("pending_breakthrough")
	).is_empty()
	var kind := String(evaluation.get("breakthrough_kind", ""))
	if kind == "cap":
		_breakthrough_blockers_value.text = String(
			_breakthrough_ui_formatter.call("cap_feedback")
		)
		_breakthrough_button.disabled = true
		_breakthrough_button.text = "已达上限"
	elif pending:
		_breakthrough_blockers_value.text = String(
			_breakthrough_ui_formatter.call("pending_feedback")
		)
		_breakthrough_button.disabled = true
		_breakthrough_button.text = "突破已登记"
	else:
		_breakthrough_blockers_value.text = String(
			_breakthrough_ui_formatter.call("blockers_text", evaluation)
		)
		_breakthrough_button.disabled = (
			not bool(evaluation.get("is_eligible", false))
			or String(session_state.get("phase", "")) == "technical_stop"
		)
		_breakthrough_button.text = "突破"
	if _breakthrough_feedback_text.is_empty():
		var last_result := _dictionary_copy(
			session_state.get("last_breakthrough_result")
		)
		if not last_result.is_empty():
			_breakthrough_feedback_text = String(
				_breakthrough_ui_formatter.call(
					"result_feedback", last_result
				)
			)
	_breakthrough_feedback_value.text = _breakthrough_feedback_text
	_breakthrough_feedback_value.visible = not _breakthrough_feedback_text.is_empty()


func _consume_breakthrough_events() -> void:
	if not _object_has_method(_session_controller, "get_session_events_since"):
		return
	var events_value: Variant = _session_controller.call(
		"get_session_events_since", _breakthrough_event_cursor
	)
	if typeof(events_value) != TYPE_ARRAY:
		return
	for event_value in events_value as Array:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		_breakthrough_event_cursor = maxi(
			_breakthrough_event_cursor,
			int(event.get("sequence", _breakthrough_event_cursor)),
		)
		var event_type := String(event.get("type", ""))
		var payload := _dictionary_copy(event.get("payload"))
		if event_type == "breakthrough_requested" and bool(
			payload.get("pending", false)
		):
			_breakthrough_feedback_text = String(
				_breakthrough_ui_formatter.call("pending_feedback")
			)
		elif event_type in ["breakthrough_succeeded", "breakthrough_rejected"]:
			var result := _dictionary_copy(payload.get("result"))
			_breakthrough_feedback_text = String(
				_breakthrough_ui_formatter.call("result_feedback", result)
			)


func _populate_profession_options() -> void:
	_profession_option.clear()
	for profession_value in _professions_config.get("professions", []):
		if typeof(profession_value) != TYPE_DICTIONARY:
			continue
		var profession: Dictionary = profession_value
		var profession_id := String(profession.get("id", ""))
		var display_name := String(profession.get("display_name_zh", ""))
		if profession_id.is_empty() or display_name.is_empty():
			continue
		var item_index := _profession_option.item_count
		_profession_option.add_item(display_name)
		_profession_option.set_item_metadata(item_index, profession_id)
	_select_profession_option(String(_character_state.get("profession_id")))


func _select_profession_option(profession_id: String) -> void:
	for item_index in range(_profession_option.item_count):
		if String(_profession_option.get_item_metadata(item_index)) == profession_id:
			_profession_option.select(item_index)
			return


func _handle_profession_hint_event(envelope: Dictionary) -> void:
	if _pending_profession_hint_id.is_empty():
		return
	var event := _dictionary_copy(envelope.get("event"))
	if String(event.get("type", "")) != "battle_started":
		return
	var payload := _dictionary_copy(event.get("payload"))
	if String(payload.get("profession_id", "")) != _pending_profession_hint_id:
		return
	_pending_profession_hint_id = ""
	_profession_change_hint.text = ""
	_profession_change_hint.visible = false


func _initialize_debug_tools() -> void:
	if not _debug_tools_enabled():
		return
	_debug_panel = DebugPanelScene.instantiate()
	if not bool(
		_debug_panel.call(
			"configure",
			{
				"debug_enabled": true,
				"live_character_state": _character_state,
				"live_session_controller": _session_controller,
				"stage_repository": _stage_repository,
				"core_stats": _core_stats_config,
				"progression": _progression_config,
				"equipment_slots": _equipment_slots_config,
				"affixes": _affixes_config,
				"professions": _professions_config,
				"stages": _stages_config,
				"combat_runtime": _combat_runtime_config,
				"skills": _skills_config,
				"boss_mechanics": _boss_mechanics_config,
				"equipment_repository": _equipment_repository,
				"affix_repository": _affix_repository,
				"equipment_generator": _equipment_generator,
				"loot_inventory_collector": _loot_inventory_collector,
				"equipment_inventory": _equipment_inventory,
				"equipment_loadout": _equipment_loadout,
				"equipment_manager": _equipment_manager,
				"resource_wallet": _resource_wallet,
				"resources": _resources_config,
				"slot_enhancement_state": _slot_enhancement_state,
				"slot_enhancement_service": _slot_enhancement_service,
				"feature_unlock_resolver": _feature_unlock_resolver,
				"auto_salvage_settings": _auto_salvage_settings,
				"auto_salvage_service": _auto_salvage_service,
				"cultivation_state": _cultivation_state,
				"cultivation_rules": _cultivation_rules,
				"cultivation_gameplay_service": _cultivation_gameplay_service,
				"cultivation_time_settlement_service": (
					_cultivation_time_settlement_service
				),
				"alchemy_service": _alchemy_service,
				"cultivation_contribution_calculator": (
					_cultivation_contribution_calculator
				),
				"final_stats_provider": Callable(self, "_calculate_final_stats"),
			},
		)
	):
		_debug_panel.free()
		_debug_panel = null
		return
	add_child(_debug_panel)
	_debug_panel.visible = false
	_debug_panel.close_requested.connect(_on_debug_panel_close_requested)
	_debug_panel.live_progression_changed.connect(
		_on_debug_live_progression_changed
	)
	_debug_toggle_button = Button.new()
	_debug_toggle_button.name = "DebugPanelToggle"
	_debug_toggle_button.text = "Debug Panel"
	_debug_toggle_button.custom_minimum_size = Vector2(130.0, 42.0)
	_debug_toggle_button.pressed.connect(_on_debug_panel_toggle_pressed)
	_controls_container.add_child(_debug_toggle_button)


func _debug_tools_enabled() -> bool:
	if _dependency_overrides.has("debug_tools_enabled"):
		return bool(_dependency_overrides["debug_tools_enabled"])
	return OS.is_debug_build()


func _on_debug_panel_toggle_pressed() -> void:
	if _debug_panel == null:
		return
	_debug_panel.visible = not _debug_panel.visible


func _on_debug_panel_close_requested() -> void:
	if _debug_panel != null:
		_debug_panel.visible = false


func _first_profession_id() -> String:
	for profession_value in _professions_config.get("professions", []):
		if typeof(profession_value) != TYPE_DICTIONARY:
			continue
		var profession_id := String(
			(profession_value as Dictionary).get("id", "")
		)
		if not profession_id.is_empty():
			return profession_id
	return ""


func _find_display_name(entries: Array, stable_id: String) -> String:
	for entry_value in entries:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		if String(entry.get("id", "")) == stable_id:
			return String(entry.get("display_name_zh", stable_id))
	return stable_id if not stable_id.is_empty() else "--"


func _create_session_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()


func _create_loot_seed() -> int:
	return _create_session_seed() ^ 0x4C4F4F54


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)


static func _object_has_methods(value: Variant, method_names: Array) -> bool:
	if typeof(value) != TYPE_OBJECT or value == null:
		return false
	for method_name in method_names:
		if not value.has_method(String(method_name)):
			return false
	return true
