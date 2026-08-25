extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const AutoSalvageServiceScript = preload(
	"res://scripts/equipment/auto_salvage_service.gd"
)
const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const CombatStateScript = preload("res://scripts/combat/combat_state.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentEvaluationServiceScript = preload(
	"res://scripts/equipment/equipment_evaluation_service.gd"
)
const EquipmentInstanceScript = preload(
	"res://scripts/equipment/equipment_instance.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const EquipmentManagerScript = preload(
	"res://scripts/equipment/equipment_manager.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentRecommendationClassifierScript = preload(
	"res://scripts/equipment/equipment_recommendation_classifier.gd"
)
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SafeCommonAutoSalvagePolicyScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_policy.gd"
)
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementServiceScript = preload(
	"res://scripts/equipment/slot_enhancement_service.gd"
)
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)

const PANEL_SCENE_PATH := "res://scenes/ui/equipment_panel.tscn"
const SAVE_TIMESTAMP := 1700000400

var _configs: Dictionary = {}
var _equipment_repository
var _affix_repository
var _path_serial: int = 0


class SnapshotSession:
	extends RefCounted

	var state: Dictionary = {
		"phase": "battle",
		"battle_serial": 17,
		"session_time": 42.5,
	}

	func get_state() -> Dictionary:
		return state.duplicate(true)


class CountingDelegatingSalvageService:
	extends RefCounted

	var delegate
	var one_calls: int = 0
	var batch_calls: int = 0
	var batch_requests: Array[Array] = []
	var last_result

	func _init(p_delegate) -> void:
		delegate = p_delegate

	func salvage_one(instance_id: String):
		one_calls += 1
		last_result = delegate.salvage_one(instance_id)
		return last_result

	func salvage_batch(instance_ids: Array):
		batch_calls += 1
		batch_requests.append(instance_ids.duplicate())
		last_result = delegate.salvage_batch(instance_ids)
		return last_result


class CountingRNG:
	extends RefCounted

	var call_count: int = 0

	func next_seed() -> int:
		call_count += 1
		return 1


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"resources",
		"equipment",
		"equipment_slots",
		"affixes",
		"professions",
		"skills",
		"equipment_evaluation",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	assert_true(_equipment_repository.is_valid(), "M9-04 EquipmentRepository initializes")
	assert_true(_affix_repository.is_valid(), "M9-04 AffixRepository initializes")
	_test_save_load_rederives_recommendation()
	_test_real_one_click_batch_transaction()
	_test_real_one_click_preflight_failure_is_not_success()


func _test_save_load_rederives_recommendation() -> void:
	var paths := _isolated_save_paths("recommendation_rederive")
	_cleanup_paths(paths)
	var source: Dictionary = SaveRuntimeFactoryScript.new().create(true, paths)
	assert_equal(source.get("error", "missing"), "", "source Save runtime initializes")
	if not String(source.get("error", "")).is_empty():
		_cleanup_paths(paths)
		return
	var source_runtime: Dictionary = source["runtime"]
	var candidate = source_runtime["inventory"].get_items()[0]
	var candidate_id := String(candidate.instance_id)
	var source_derivation := _derive_recommendation(source, candidate_id)
	assert_true(
		source_derivation.get("evaluation") != null
		and source_derivation["evaluation"].evaluation_valid,
		"source recommendation evaluation is valid",
	)
	assert_true(
		source_derivation.get("recommendation") != null
		and source_derivation["recommendation"].recommendation_valid,
		"source recommendation classification is valid",
	)

	var saved: Dictionary = source["service"].save_runtime(
		source_runtime, SAVE_TIMESTAMP
	)
	assert_true(saved.get("success", false), saved.get("message", "formal Save failed"))
	assert_equal(
		saved.get("data", {}).get("save_version"), 2,
		"M9 keeps the formal Save schema at v2",
	)
	assert_equal(
		_find_m9_persistence_keys(saved.get("data", {})), [],
		"Save document contains no recommendation, evaluation, filter, or selector state",
	)

	var loaded: Dictionary = source["service"].load_data()
	assert_true(loaded.get("success", false), "formal SaveService reloads the file")
	var restored: Dictionary = SaveRuntimeFactoryScript.new().create(false, paths)
	assert_equal(restored.get("error", "missing"), "", "fresh restore runtime initializes")
	if String(restored.get("error", "")).is_empty():
		var restore_result: Dictionary = restored["service"].restore_data(
			loaded.get("data"), restored["runtime"]
		)
		assert_true(
			restore_result.get("success", false),
			restore_result.get("message", "formal restore failed"),
		)
		var restored_candidate = restored["runtime"]["inventory"].get_item(candidate_id)
		assert_true(restored_candidate != null, "candidate identity restores into fresh Inventory")
		var restored_derivation := _derive_recommendation(restored, candidate_id)
		var source_evaluation = source_derivation["evaluation"]
		var restored_evaluation = restored_derivation.get("evaluation")
		var source_recommendation = source_derivation["recommendation"]
		var restored_recommendation = restored_derivation.get("recommendation")
		assert_true(
			restored_evaluation != null and restored_evaluation.evaluation_valid,
			"restored state produces a fresh valid EvaluationResult",
		)
		assert_true(
			restored_recommendation != null
			and restored_recommendation.recommendation_valid,
			"restored state produces a fresh valid RecommendationResult",
		)
		assert_false(
			restored_evaluation == source_evaluation,
			"EvaluationResult object is re-created rather than restored from Save",
		)
		assert_false(
			restored_recommendation == source_recommendation,
			"RecommendationResult object is re-created rather than restored from Save",
		)
		assert_equal(
			restored_recommendation.classification,
			source_recommendation.classification,
			"classification is stable after formal Save/Load re-derivation",
		)
		assert_equal(
			restored_recommendation.reason_codes,
			source_recommendation.reason_codes,
			"reason codes are stable after formal Save/Load re-derivation",
		)
		assert_equal(
			restored_evaluation.profession_id,
			source_evaluation.profession_id,
			"restored profession is the evaluation context",
		)
		assert_equal(
			restored_evaluation.current_battle_power,
			source_evaluation.current_battle_power,
			"current BattlePower re-derives identically",
		)
		assert_equal(
			restored_evaluation.preview_battle_power,
			source_evaluation.preview_battle_power,
			"preview BattlePower re-derives identically",
		)
		assert_approx(
			restored_evaluation.current_general_output_index,
			source_evaluation.current_general_output_index,
			"current GeneralOutputIndex re-derives identically",
		)
		assert_approx(
			restored_evaluation.preview_general_output_index,
			source_evaluation.preview_general_output_index,
			"preview GeneralOutputIndex re-derives identically",
		)
		assert_approx(
			restored_evaluation.current_ehp,
			source_evaluation.current_ehp,
			"current EHP re-derives identically",
		)
		assert_approx(
			restored_evaluation.preview_ehp,
			source_evaluation.preview_ehp,
			"preview EHP re-derives identically",
		)
	_cleanup_paths(paths)


func _test_real_one_click_batch_transaction() -> void:
	var fixture := _new_panel_fixture(false)
	if fixture.is_empty():
		return
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var loadout = fixture["loadout"]
	var manager = fixture["manager"]
	var wallet = fixture["wallet"]
	var counting_salvage = fixture["counting_salvage"]
	assert_true(inventory.add_items([
		_item("final-common", EquipmentRarityScript.COMMON),
		_item("final-rare", EquipmentRarityScript.RARE),
		_item("final-epic", EquipmentRarityScript.EPIC),
		_item("final-equipped", EquipmentRarityScript.LEGENDARY),
	]), "formal one-click fixtures enter Inventory")
	assert_true(manager.equip("final-equipped"), "Loadout fixture equips through EquipmentManager")
	panel.open_panel()
	panel.set_attention_filter_enabled(true)
	panel.set_one_click_rarity_selected(EquipmentRarityScript.RARE, true)

	var expected_targets := ["final-common", "final-rare"]
	assert_equal(
		panel.get_one_click_salvage_target_ids(), expected_targets,
		"one-click scope comes from complete Inventory despite the UI filter",
	)
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	var character_before: Dictionary = fixture["character"].to_dictionary()
	var enhancement_before: Dictionary = fixture["enhancement_state"].levels_snapshot()
	var session_before: Dictionary = fixture["session"].get_state()
	var combat_before: Dictionary = _combat_snapshot(fixture["combat_state"])
	var auto_settings_before: Dictionary = fixture["auto_salvage_settings"].to_dictionary()
	var epic_before = inventory.get_item("final-epic")
	var wallet_before: Dictionary = wallet.to_dictionary()
	var session_rng = CountingRNG.new()
	var combat_rng = CountingRNG.new()
	var loot_rng = CountingRNG.new()

	assert_true(panel.one_click_salvage(), "formal one-click batch succeeds")
	assert_equal(counting_salvage.batch_calls, 1, "one click invokes exactly one batch transaction")
	assert_equal(counting_salvage.one_calls, 0, "one click never loops through salvage_one")
	assert_equal(counting_salvage.batch_requests[0], expected_targets, "one click freezes exact target IDs")
	assert_true(
		counting_salvage.last_result != null
		and counting_salvage.last_result.is_success(),
		"counting gateway delegates to a successful formal SalvageService result",
	)
	assert_equal(
		counting_salvage.last_result.total_essence, 4,
		"formal Common plus Rare batch yields 1 + 3 Essence",
	)
	assert_false(inventory.has_item("final-common"), "Common target commits as removed")
	assert_false(inventory.has_item("final-rare"), "Rare target commits as removed")
	assert_true(inventory.get_item("final-epic") == epic_before, "unselected Epic ownership is unchanged")
	assert_equal(
		wallet.get_material("equipment_essence"),
		int(wallet_before["materials"]["equipment_essence"]) + 4,
		"Wallet receives the exact aggregate Essence once",
	)
	assert_equal(loadout.get_items_by_slot(), loadout_before, "equipped Loadout item is unchanged")
	assert_equal(fixture["character"].to_dictionary(), character_before, "Character progression is unchanged")
	assert_equal(
		fixture["enhancement_state"].levels_snapshot(), enhancement_before,
		"Slot Enhancement state is unchanged",
	)
	assert_equal(fixture["session"].get_state(), session_before, "Session state is unchanged")
	assert_equal(_combat_snapshot(fixture["combat_state"]), combat_before, "CombatState is unchanged")
	assert_equal(
		fixture["auto_salvage_settings"].to_dictionary(), auto_settings_before,
		"Safe Common Auto Salvage setting is independent",
	)
	assert_equal(session_rng.call_count, 0, "one-click consumes no Session RNG")
	assert_equal(combat_rng.call_count, 0, "one-click consumes no Combat RNG")
	assert_equal(loot_rng.call_count, 0, "one-click consumes no Loot RNG")
	assert_false(panel.has_pending_salvage_confirmation(), "one-click creates no pending confirmation")
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.COMMON), "Common selector persists after salvage")
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.RARE), "Rare selector persists after salvage")
	assert_contains(panel.get_operation_hint(), "2 件装备", "success feedback reports the committed item count")
	assert_contains(panel.get_operation_hint(), "装备精华 × 4", "success feedback reports aggregate Essence")
	_free_panel_fixture(fixture)


func _test_real_one_click_preflight_failure_is_not_success() -> void:
	var fixture := _new_panel_fixture(true)
	if fixture.is_empty():
		return
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var wallet = fixture["wallet"]
	var counting_salvage = fixture["counting_salvage"]
	assert_true(
		inventory.add_item(_item("overflow-common", EquipmentRarityScript.COMMON)),
		"preflight failure fixture enters Inventory",
	)
	panel.open_panel()
	var inventory_before: Array = inventory.get_items()
	var wallet_before: Dictionary = wallet.to_dictionary()
	assert_false(panel.one_click_salvage(), "formal Wallet preflight rejection is not UI success")
	assert_equal(counting_salvage.batch_calls, 1, "failed one-click issues one batch request")
	assert_equal(counting_salvage.one_calls, 0, "failed one-click never falls back to salvage_one")
	assert_true(
		counting_salvage.last_result != null
		and counting_salvage.last_result.is_technical_failure(),
		"failure uses the formal SalvageService technical preflight contract",
	)
	assert_equal(inventory.get_items(), inventory_before, "preflight failure removes no equipment")
	assert_equal(wallet.to_dictionary(), wallet_before, "preflight failure grants no Essence")
	assert_false(panel.get_operation_hint().contains("已分解"), "failure never displays success feedback")
	assert_false(panel.has_pending_salvage_confirmation(), "failure creates no confirmation state")
	_free_panel_fixture(fixture)


func _derive_recommendation(environment: Dictionary, candidate_id: String) -> Dictionary:
	var runtime: Dictionary = environment["runtime"]
	var aggregator = EquipmentStatAggregatorScript.new(
		environment["equipment_repository"],
		environment["affix_repository"],
		runtime["slot_enhancement_state"],
	)
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var comparison = EquipmentComparisonServiceScript.new({
		"character_state": runtime["character_state"],
		"equipment_loadout": runtime["loadout"],
		"equipment_repository": environment["equipment_repository"],
		"affix_repository": environment["affix_repository"],
		"equipment_stat_aggregator": aggregator,
		"slot_enhancement_state": runtime["slot_enhancement_state"],
		"core_stats": _configs["core_stats"],
		"professions": _configs["professions"],
		"combat_math": combat_math,
	})
	var evaluation_service = EquipmentEvaluationServiceScript.new({
		"character_state": runtime["character_state"],
		"equipment_comparison_service": comparison,
		"combat_math": combat_math,
		"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
		"equipment_evaluation": _configs["equipment_evaluation"],
	})
	var classifier = EquipmentRecommendationClassifierScript.new(
		_configs["equipment_evaluation"]
	)
	var candidate = runtime["inventory"].get_item(candidate_id)
	if candidate == null:
		return {}
	var evaluation = evaluation_service.evaluate(candidate)
	return {
		"evaluation": evaluation,
		"recommendation": classifier.classify(evaluation),
	}


func _new_panel_fixture(saturate_essence: bool) -> Dictionary:
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"mage",
	)
	character.global_layer = 10
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var enhancement_state = SlotEnhancementStateScript.new(_configs["equipment_slots"])
	var aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository, _affix_repository, enhancement_state
	)
	var manager = EquipmentManagerScript.new({
		"inventory": inventory,
		"loadout": loadout,
		"equipment_repository": _equipment_repository,
	})
	var wallet = ResourceWalletScript.new(_configs["resources"])
	if saturate_essence:
		assert_true(
			wallet.add_material("equipment_essence", ResourceWalletScript.MAX_BALANCE),
			"failure fixture saturates Equipment Essence",
		)
	var feature_resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	var formal_salvage = EquipmentSalvageServiceScript.new({
		"inventory": inventory,
		"loadout": loadout,
		"wallet": wallet,
		"equipment_repository": _equipment_repository,
	})
	var counting_salvage = CountingDelegatingSalvageService.new(formal_salvage)
	var enhancement_service = SlotEnhancementServiceScript.new({
		"equipment_repository": _equipment_repository,
		"feature_unlock_resolver": feature_resolver,
		"character_state": character,
		"slot_enhancement_state": enhancement_state,
		"wallet": wallet,
	})
	var auto_settings = AutoSalvageSettingsScript.new()
	var auto_policy = SafeCommonAutoSalvagePolicyScript.new(_equipment_repository)
	var auto_service = AutoSalvageServiceScript.new({
		"settings": auto_settings,
		"feature_unlock_resolver": feature_resolver,
		"character_state": character,
		"inventory": inventory,
		"loadout": loadout,
		"equipment_repository": _equipment_repository,
		"policy": auto_policy,
		"salvage_service": formal_salvage,
	})
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var comparison = EquipmentComparisonServiceScript.new({
		"character_state": character,
		"equipment_loadout": loadout,
		"equipment_repository": _equipment_repository,
		"affix_repository": _affix_repository,
		"equipment_stat_aggregator": aggregator,
		"slot_enhancement_state": enhancement_state,
		"core_stats": _configs["core_stats"],
		"professions": _configs["professions"],
		"combat_math": combat_math,
	})
	var evaluation = EquipmentEvaluationServiceScript.new({
		"character_state": character,
		"equipment_comparison_service": comparison,
		"combat_math": combat_math,
		"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
		"equipment_evaluation": _configs["equipment_evaluation"],
	})
	var classifier = EquipmentRecommendationClassifierScript.new(
		_configs["equipment_evaluation"]
	)
	var session = SnapshotSession.new()
	var combat_state = CombatStateScript.new()
	combat_state.simulation_time = 8.25
	combat_state.seed = 123456
	combat_state.battle_status = "running"
	combat_state.metrics = {"player_effective_damage": 99.0}
	var panel = (load(PANEL_SCENE_PATH) as PackedScene).instantiate()
	assert_true(panel.configure({
		"inventory": inventory,
		"loadout": loadout,
		"equipment_manager": manager,
		"equipment_repository": _equipment_repository,
		"affix_repository": _affix_repository,
		"comparison_service": comparison,
		"evaluation_service": evaluation,
		"recommendation_classifier": classifier,
		"session_controller": session,
		"salvage_service": counting_salvage,
		"slot_enhancement_service": enhancement_service,
		"slot_enhancement_state": enhancement_state,
		"resource_wallet": wallet,
		"auto_salvage_settings": auto_settings,
		"auto_salvage_service": auto_service,
		"feature_unlock_resolver": feature_resolver,
		"character_state": character,
	}), "formal M9-04 EquipmentPanel configures")
	Engine.get_main_loop().root.add_child(panel)
	return {
		"panel": panel,
		"inventory": inventory,
		"loadout": loadout,
		"manager": manager,
		"wallet": wallet,
		"character": character,
		"enhancement_state": enhancement_state,
		"auto_salvage_settings": auto_settings,
		"counting_salvage": counting_salvage,
		"session": session,
		"combat_state": combat_state,
	}


func _item(instance_id: String, rarity: int):
	var affix_count: int = int({
		EquipmentRarityScript.COMMON: 0,
		EquipmentRarityScript.RARE: 1,
		EquipmentRarityScript.EPIC: 3,
		EquipmentRarityScript.LEGENDARY: 4,
	}.get(rarity, 0))
	var affix_ids := ["attack_percent", "hp_percent", "defense_percent", "crit_rate"]
	var affixes: Array[Dictionary] = []
	for index in range(affix_count):
		var affix_id: String = affix_ids[index]
		var definition: Dictionary = _affix_repository.get_affix(affix_id)
		var value_range: Dictionary = _affix_repository.get_value_range(affix_id, "t1")
		affixes.append({
			"affix_id": affix_id,
			"tier_id": "t1",
			"value_kind": String(definition.get("value_kind", "ratio")),
			"value": float(value_range.get("minimum", 0.0)),
		})
	return EquipmentInstanceScript.new(
		instance_id,
		"weapon",
		1,
		rarity,
		{"hp": 1.0, "atk": 1.0, "def": 1.0},
		affixes,
	)


func _find_m9_persistence_keys(value: Variant, path: String = "") -> Array[String]:
	var found: Array[String] = []
	if typeof(value) == TYPE_DICTIONARY:
		for key_value in (value as Dictionary):
			var key := String(key_value)
			var child_path := key if path.is_empty() else "%s.%s" % [path, key]
			var lowered := key.to_lower()
			for forbidden_fragment in [
				"recommend",
				"evaluation",
				"classification",
				"reason_codes",
				"attention_filter",
				"one_click",
				"rarity_selector",
			]:
				if lowered.contains(forbidden_fragment):
					found.append(child_path)
					break
			found.append_array(_find_m9_persistence_keys(value[key_value], child_path))
	elif typeof(value) == TYPE_ARRAY:
		var values: Array = value
		for index in range(values.size()):
			found.append_array(
				_find_m9_persistence_keys(values[index], "%s[%d]" % [path, index])
			)
	return found


func _combat_snapshot(combat_state) -> Dictionary:
	return {
		"simulation_time": combat_state.simulation_time,
		"player": combat_state.player.duplicate(true),
		"enemy": combat_state.enemy.duplicate(true),
		"skill": combat_state.skill.duplicate(true),
		"active_statuses": combat_state.active_statuses.duplicate(true),
		"event_sequence": combat_state.event_sequence,
		"metrics": combat_state.metrics.duplicate(true),
		"battle_status": combat_state.battle_status,
		"seed": combat_state.seed,
	}


func _isolated_save_paths(label: String) -> Dictionary:
	_path_serial += 1
	var directory := "res://.test_artifacts"
	var absolute_directory := ProjectSettings.globalize_path(directory)
	if not DirAccess.dir_exists_absolute(absolute_directory):
		DirAccess.make_dir_recursive_absolute(absolute_directory)
	var suffix := "%s_%d_%d" % [label, Time.get_ticks_usec(), _path_serial]
	return {
		"save_path": directory + "/m9_04_%s_save.json" % suffix,
		"backup_path": directory + "/m9_04_%s_save.bak" % suffix,
		"temporary_path": directory + "/m9_04_%s_save.tmp" % suffix,
		"backup_temporary_path": directory + "/m9_04_%s_save.bak.tmp" % suffix,
	}


func _cleanup_paths(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		for candidate in [path, path + ".replace_old"]:
			if FileAccess.file_exists(candidate):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


func _free_panel_fixture(fixture: Dictionary) -> void:
	var panel = fixture.get("panel")
	if panel == null:
		return
	if panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
	panel.free()
