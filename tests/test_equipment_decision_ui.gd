extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const AutoSalvageServiceScript = preload("res://scripts/equipment/auto_salvage_service.gd")
const AutoSalvageSettingsScript = preload("res://scripts/equipment/auto_salvage_settings.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentEvaluationServiceScript = preload(
	"res://scripts/equipment/equipment_evaluation_service.gd"
)
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentLockServiceScript = preload(
	"res://scripts/equipment/equipment_lock_service.gd"
)
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRecommendationClassifierScript = preload(
	"res://scripts/equipment/equipment_recommendation_classifier.gd"
)
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSalvageResultScript = preload(
	"res://scripts/equipment/equipment_salvage_result.gd"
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
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementServiceScript = preload(
	"res://scripts/equipment/slot_enhancement_service.gd"
)
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)

const PANEL_SCENE_PATH := "res://scenes/ui/equipment_panel.tscn"

var _configs: Dictionary = {}
var _equipment_repository
var _affix_repository


class DisplaySession:
	extends RefCounted

	func get_state() -> Dictionary:
		return {"phase": "idle", "battle_serial": 0}


class ScriptedEvaluationService:
	extends RefCounted

	var profiles: Dictionary = {}
	var call_count: int = 0

	func _init(p_profiles: Dictionary) -> void:
		profiles = p_profiles.duplicate(true)

	func is_valid() -> bool:
		return true

	func evaluate(item) -> Dictionary:
		call_count += 1
		var data: Dictionary = profiles.get(String(item.instance_id), {}).duplicate(true)
		data["candidate_equipment_instance_id"] = String(item.instance_id)
		data["slot"] = EquipmentSlotScript.WEAPON
		data["slot_id"] = "weapon"
		data["profession_id"] = String(data.get("profession_id", "warrior"))
		if not data.has("evaluation_valid"):
			data["evaluation_valid"] = true
		return data


class ScriptedRecommendationClassifier:
	extends RefCounted

	func is_valid() -> bool:
		return true

	func classify(evaluation: Dictionary) -> Dictionary:
		if not bool(evaluation.get("evaluation_valid", false)):
			return {
				"recommendation_valid": false,
				"classification": "",
				"reason_codes": ["evaluation_unavailable"],
				"error": "evaluation_unavailable",
				"upstream_evaluation_error": String(evaluation.get("error", "")),
				"candidate_equipment_instance_id": String(
					evaluation.get("candidate_equipment_instance_id", "")
				),
			}
		return {
			"recommendation_valid": true,
			"classification": String(evaluation.get("mock_classification", "sidegrade")),
			"reason_codes": (evaluation.get("mock_reason_codes", []) as Array).duplicate(),
			"candidate_equipment_instance_id": String(
				evaluation.get("candidate_equipment_instance_id", "")
			),
			"profession_id": String(evaluation.get("profession_id", "")),
		}


class CountingEvaluationService:
	extends RefCounted

	var delegate
	var call_count: int = 0

	func _init(p_delegate) -> void:
		delegate = p_delegate

	func is_valid() -> bool:
		return bool(delegate.is_valid())

	func evaluate(item):
		call_count += 1
		return delegate.evaluate(item)


class RecordingSalvageService:
	extends RefCounted

	var delegate
	var forced_result
	var one_calls: int = 0
	var batch_calls: int = 0
	var batch_requests: Array[Array] = []

	func _init(p_delegate, p_forced_result = null) -> void:
		delegate = p_delegate
		forced_result = p_forced_result

	func salvage_one(instance_id: String):
		one_calls += 1
		if forced_result != null:
			return forced_result
		return delegate.salvage_one(instance_id)

	func salvage_batch(instance_ids: Array):
		batch_calls += 1
		batch_requests.append(instance_ids.duplicate())
		if forced_result != null:
			return forced_result
		return delegate.salvage_batch(instance_ids)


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
	assert_true(_equipment_repository.is_valid(), "M9-03 EquipmentRepository initializes")
	assert_true(_affix_repository.is_valid(), "M9-03 AffixRepository initializes")
	_test_badges_filter_detail_and_read_only_refresh()
	_test_formal_profession_and_loadout_invalidation()
	_test_rarity_selector_defaults_lifetime_and_button_state()
	_test_one_click_rarity_scope_and_confirmation_bypass()
	_test_one_click_ignores_filter_and_recommendations()
	_test_one_click_failure_feedback_is_single_request()
	_test_lock_and_one_click_locked_skip_feedback()


func _test_lock_and_one_click_locked_skip_feedback() -> void:
	var profiles := {
		"locked-epic": _profile("sidegrade", 0.0, 0.0, 0.0, []),
		"open-common": _profile("sidegrade", 0.0, 0.0, 0.0, []),
	}
	var fixture := _new_fixture(profiles)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var locked_item = _item("locked-epic", EquipmentRarityScript.EPIC)
	var open_item = _item("open-common", EquipmentRarityScript.COMMON)
	assert_true(inventory.add_items([locked_item, open_item]), "lock fixture enters Inventory")
	panel.open_panel()
	assert_true(panel.select_inventory_item(locked_item.instance_id), "Epic item selects")
	assert_true(panel.set_selected_locked(true), "any rarity can be manually locked")
	assert_true(locked_item.locked, "manual lock persists on EquipmentInstance")
	assert_true(panel.equip_selected(), "locked item can still be equipped")
	assert_true(locked_item.locked, "Equip preserves lock")
	assert_true(panel.unequip_selected(), "locked item can still be unequipped")
	assert_true(locked_item.locked, "Unequip preserves lock")
	panel.set_one_click_rarity_selected(EquipmentRarityScript.COMMON, true)
	panel.set_one_click_rarity_selected(EquipmentRarityScript.EPIC, true)
	assert_equal(
		panel.get_one_click_salvage_target_ids(),
		[open_item.instance_id],
		"manual rarity batch filters rarity then skips locked items",
	)
	assert_true(panel.one_click_salvage(), "unlocked matching item is salvaged")
	assert_true(inventory.has_item(locked_item.instance_id), "locked item remains owned")
	assert_false(inventory.has_item(open_item.instance_id), "unlocked item is salvaged")
	assert_contains(panel.get_operation_hint(), "实际分解 1 件", "feedback reports actual count")
	assert_contains(panel.get_operation_hint(), "锁定跳过 1 件", "feedback reports locked skip count")
	assert_true(panel.select_inventory_item(locked_item.instance_id), "locked survivor selects")
	assert_true(panel.set_selected_locked(false), "manual unlock succeeds")
	assert_false(locked_item.locked, "manual unlock persists")
	_free_fixture(fixture)


func _test_badges_filter_detail_and_read_only_refresh() -> void:
	var profiles := {
		"badge-strong": _profile(
			"strong_recommendation", 0.12, 0.10, 0.03,
			["output_up", "battle_power_up", "boss_build"]
		),
		"badge-build": _profile(
			"build_candidate", -0.03, 0.12, -0.06,
			["output_tradeoff", "skill_build", "legendary_rule_synergy"]
		),
		"badge-side": _profile("sidegrade", 0.01, 0.015, 0.0, []),
		"badge-down": _profile(
			"clear_downgrade", -0.09, -0.12, -0.02,
			["multi_core_down"]
		),
		"badge-invalid": {
			"evaluation_valid": false,
			"error": "undefined_percent_delta",
		},
		"badge-null": _profile(
			"strong_recommendation", null, null, null,
			["fills_empty_slot"]
		),
	}
	var fixture := _new_fixture(profiles)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var loadout = fixture["loadout"]
	for instance_id in profiles:
		assert_true(
			inventory.add_item(_item(instance_id, EquipmentRarityScript.COMMON)),
			"badge fixture enters Inventory: %s" % instance_id,
		)
	var inventory_before: Array = inventory.get_items()
	var loadout_before: Dictionary = loadout.get_items_by_slot()
	var character_before: Dictionary = fixture["character"].to_dictionary()
	var session_rng = CountingRNG.new()
	var combat_rng = CountingRNG.new()
	var loot_rng = CountingRNG.new()
	panel.open_panel()
	assert_contains(_entry_text(panel, "badge-strong"), "【强推】", "Strong badge maps from classifier")
	assert_contains(_entry_text(panel, "badge-build"), "【Build】", "Build badge maps from classifier")
	assert_contains(_entry_text(panel, "badge-side"), "【侧向】", "Sidegrade badge maps from classifier")
	assert_contains(_entry_text(panel, "badge-down"), "【降级】", "Downgrade badge maps from classifier")
	assert_contains(_entry_text(panel, "badge-invalid"), "【无法评估】", "invalid recommendation is explicit")

	assert_true(panel.select_inventory_item("badge-strong"), "Strong detail selects")
	var detail: String = panel.get_comparison_text()
	assert_contains(detail, "分类：强烈推荐", "detail displays classification")
	assert_contains(detail, "战斗力：+12.0%", "detail displays BP ratio as percent")
	assert_contains(detail, "通用输出：+10.0%", "detail displays output ratio as percent")
	assert_contains(detail, "生存：+3.0%", "detail displays EHP ratio as percent")
	assert_contains(detail, "通用输出提升", "first classifier reason renders")
	assert_contains(detail, "战斗力提升", "second classifier reason renders")
	assert_contains(detail, "Boss 向候选", "configured reason budget renders the third reason")
	assert_true(panel.select_inventory_item("badge-build"), "Legendary Rule reason detail selects")
	assert_contains(
		panel.get_comparison_text(),
		"Legendary Rule 联动",
		"Batch E renders the formal Legendary Rule evaluation reason",
	)

	assert_true(panel.select_inventory_item("badge-null"), "empty-slot sentinel detail selects")
	var null_detail: String = panel.get_comparison_text()
	assert_contains(null_detail, "战斗力：—", "null BP renders em dash")
	assert_contains(null_detail, "通用输出：—", "null output renders em dash")
	assert_contains(null_detail, "生存：—", "null EHP renders em dash")
	for forbidden in ["NaN", "Inf", "+999%"]:
		assert_false(null_detail.contains(forbidden), "null metrics never render %s" % forbidden)

	assert_true(panel.select_inventory_item("badge-down"), "downgrade detail selects")
	var downgrade_detail: String = panel.get_comparison_text()
	assert_contains(downgrade_detail, "明显降级", "downgrade wording is decision-only")
	assert_contains(downgrade_detail, "多项核心指标明显下降", "downgrade reason is descriptive")
	for destructive_wording in ["安全分解", "建议分解", "可以分解", "垃圾装备"]:
		assert_false(
			downgrade_detail.contains(destructive_wording),
			"downgrade UI excludes destructive wording: %s" % destructive_wording,
		)

	panel.set_attention_filter_enabled(true)
	assert_equal(
		panel.get_inventory_view_instance_ids(),
		["badge-null", "badge-build", "badge-strong"],
		"attention filter keeps only newest-first Strong and Build",
	)
	assert_equal(inventory.get_items(), inventory_before, "filter does not mutate Inventory")
	assert_equal(loadout.get_items_by_slot(), loadout_before, "recommendation refresh does not mutate Loadout")
	assert_equal(fixture["character"].to_dictionary(), character_before, "recommendation refresh does not mutate CharacterState")
	assert_equal(session_rng.call_count, 0, "recommendation UI consumes no Session RNG")
	assert_equal(combat_rng.call_count, 0, "recommendation UI consumes no Combat RNG")
	assert_equal(loot_rng.call_count, 0, "recommendation UI consumes no Loot RNG")
	panel.set_attention_filter_enabled(false)
	assert_equal(panel.get_inventory_view_instance_ids().size(), profiles.size(), "disabling filter restores all Inventory rows")
	_free_fixture(fixture)

	var empty_filter_fixture := _new_fixture({
		"only-sidegrade": _profile("sidegrade", 0.01, 0.0, 0.0, []),
	})
	var empty_panel = empty_filter_fixture["panel"]
	assert_true(empty_filter_fixture["inventory"].add_item(_item("only-sidegrade", EquipmentRarityScript.COMMON)), "empty-filter fixture enters Inventory")
	empty_panel.open_panel()
	empty_panel.set_attention_filter_enabled(true)
	assert_true(empty_panel.get_inventory_view_instance_ids().is_empty(), "attention filter can produce an empty visible list")
	assert_equal(empty_panel.get_selected_instance_id(), "", "hidden selected Inventory item is cleared")
	assert_contains((empty_panel.get_node("%InventoryEmptyLabel") as Label).text, "当前筛选下暂无值得关注装备", "filtered-empty state differs from true empty Inventory")
	_free_fixture(empty_filter_fixture)


func _test_formal_profession_and_loadout_invalidation() -> void:
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"mage",
	)
	var fixture := _new_fixture(null, character, null, true)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var manager = fixture["manager"]
	var current = _item("formal-current", EquipmentRarityScript.COMMON)
	var burn_candidate = EquipmentInstanceScript.new(
		"formal-burn-candidate",
		"weapon",
		11,
		EquipmentRarityScript.RARE,
		{"hp": 1.0, "atk": 1.0, "def": 1.0},
		[{
			"affix_id": "burn_damage",
			"tier_id": "t2",
			"value_kind": "ratio",
			"value": 0.10,
		}],
	)
	assert_true(inventory.add_items([current, burn_candidate]), "formal M9 items enter Inventory")
	assert_true(manager.equip("formal-current"), "formal baseline weapon equips")
	panel.open_panel()
	assert_contains(
		_entry_text(panel, "formal-burn-candidate"),
		"【Build】",
		"Mage formal burn source makes +10% burn a Build candidate",
	)
	var evaluation_calls_before := int(fixture["counting_evaluation"].call_count)
	panel.set_one_click_rarity_selected(EquipmentRarityScript.COMMON, false)
	panel.set_one_click_rarity_selected(EquipmentRarityScript.RARE, true)
	assert_true(character.switch_profession("warrior"), "formal profession switches to Warrior")
	panel.refresh_view()
	assert_contains(
		_entry_text(panel, "formal-burn-candidate"),
		"【侧向】",
		"Warrior refresh removes stale Mage burn recommendation",
	)
	assert_true(
		int(fixture["counting_evaluation"].call_count) > evaluation_calls_before,
		"profession refresh re-evaluates the Inventory candidate",
	)
	assert_false(panel.is_one_click_rarity_selected(EquipmentRarityScript.COMMON), "profession refresh preserves Common selector")
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.RARE), "profession refresh preserves Rare selector")

	assert_true(panel.select_inventory_item("formal-burn-candidate"), "formal candidate selects")
	assert_true(panel.equip_selected(), "formal candidate equips through EquipmentManager")
	var evaluation_map: Dictionary = panel.get("_evaluation_by_instance_id")
	var old_current_evaluation = evaluation_map.get("formal-current")
	assert_true(old_current_evaluation != null, "swapped-out current item is newly evaluated in Inventory")
	assert_equal(
		old_current_evaluation.current_equipment_instance_id,
		"formal-burn-candidate",
		"post-equip recommendation uses the new Loadout baseline",
	)
	assert_equal(
		String(fixture["loadout"].get_item(EquipmentSlotScript.WEAPON).instance_id),
		"formal-burn-candidate",
		"formal ownership reflects the player equip decision only",
	)
	fixture["character"].global_layer = 10
	assert_true(fixture["wallet"].apply_delta({"gold": 1000, "materials": {"equipment_essence": 50}}), "enhancement refresh fixture funds Wallet")
	assert_true(panel.select_loadout_slot(EquipmentSlotScript.WEAPON), "equipped weapon slot selects for enhancement")
	var before_enhancement_calls := int(fixture["counting_evaluation"].call_count)
	assert_true(panel.enhance_selected_slot(), "formal slot enhancement succeeds")
	assert_true(int(fixture["counting_evaluation"].call_count) > before_enhancement_calls, "enhancement invalidates and re-evaluates Inventory recommendations")
	assert_false(panel.is_one_click_rarity_selected(EquipmentRarityScript.COMMON), "enhancement refresh preserves Common selector")
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.RARE), "enhancement refresh preserves Rare selector")
	var before_unequip_calls := int(fixture["counting_evaluation"].call_count)
	assert_true(panel.unequip_selected(), "formal equipped weapon can be unequipped")
	assert_true(int(fixture["counting_evaluation"].call_count) > before_unequip_calls, "unequip invalidates and re-evaluates Inventory recommendations")
	assert_false(panel.is_one_click_rarity_selected(EquipmentRarityScript.COMMON), "unequip refresh preserves Common selector")
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.RARE), "unequip refresh preserves Rare selector")
	_free_fixture(fixture)


func _test_rarity_selector_defaults_lifetime_and_button_state() -> void:
	var fixture := _new_fixture({"selector-common": _profile("sidegrade", 0.0, 0.0, 0.0, [])})
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var recording = fixture["recording_salvage"]
	assert_true(inventory.add_item(_item("selector-common", EquipmentRarityScript.COMMON)), "selector fixture enters Inventory")
	panel.open_panel()
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.COMMON), "Common defaults selected")
	assert_false(panel.is_one_click_rarity_selected(EquipmentRarityScript.RARE), "Rare defaults unselected")
	assert_false(panel.is_one_click_rarity_selected(EquipmentRarityScript.EPIC), "Epic defaults unselected")
	assert_false(panel.is_one_click_rarity_selected(EquipmentRarityScript.LEGENDARY), "Legendary defaults unselected")
	for node_name in ["OneClickCommonToggle", "OneClickRareToggle", "OneClickEpicToggle", "OneClickLegendaryToggle", "OneClickSalvageButton"]:
		assert_true((panel.get_node("%%%s" % node_name) as Control).is_visible_in_tree(), "%s is persistently visible before click" % node_name)
	assert_false((panel.get_node("%OneClickSalvageButton") as Button).disabled, "selected Common with match enables one-click")
	fixture["character"].global_layer = 10
	assert_true(panel.request_safe_common_enabled(true), "Safe Common Auto Salvage can change independently")
	assert_true(fixture["auto_salvage_settings"].is_safe_common_enabled(), "formal Auto Salvage setting is enabled")
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.COMMON), "Auto Salvage toggle does not alter one-click Common selector")

	panel.set_one_click_rarity_selected(EquipmentRarityScript.COMMON, false)
	panel.set_one_click_rarity_selected(EquipmentRarityScript.EPIC, true)
	assert_true(fixture["auto_salvage_settings"].is_safe_common_enabled(), "one-click selector does not alter Safe Auto Salvage")
	assert_equal(recording.batch_calls, 0, "selector toggles never call salvage")
	assert_true((panel.get_node("%OneClickSalvageButton") as Button).disabled, "selected rarity with zero matches disables button")
	panel.close_panel()
	panel.open_panel()
	assert_false(panel.is_one_click_rarity_selected(EquipmentRarityScript.COMMON), "close/open retains Common runtime state")
	assert_true(panel.is_one_click_rarity_selected(EquipmentRarityScript.EPIC), "close/open retains Epic runtime state")
	panel.set_one_click_rarity_selected(EquipmentRarityScript.EPIC, false)
	assert_true((panel.get_node("%OneClickSalvageButton") as Button).disabled, "all rarities unselected disables one-click")
	assert_false(panel.one_click_salvage(), "disabled empty target does not issue request")
	assert_equal(recording.batch_calls, 0, "empty one-click target calls salvage_batch zero times")
	_free_fixture(fixture)


func _test_one_click_rarity_scope_and_confirmation_bypass() -> void:
	_assert_one_click_scope(
		[EquipmentRarityScript.COMMON], ["scope-common"], "Common-only"
	)
	_assert_one_click_scope(
		[EquipmentRarityScript.RARE], ["scope-rare"], "Rare-only"
	)
	_assert_one_click_scope(
		[EquipmentRarityScript.COMMON, EquipmentRarityScript.RARE],
		["scope-common", "scope-rare"],
		"Common plus Rare",
	)
	_assert_one_click_scope(
		[EquipmentRarityScript.EPIC], ["scope-epic"], "Epic-only"
	)
	_assert_one_click_scope(
		[EquipmentRarityScript.LEGENDARY], ["scope-legendary"], "Legendary-only"
	)
	_assert_one_click_scope(
		EquipmentRarityScript.all_values(),
		["scope-common", "scope-rare", "scope-epic", "scope-legendary"],
		"all rarities",
	)


func _assert_one_click_scope(selected_rarities: Array, expected_ids: Array, label: String) -> void:
	var profiles: Dictionary = {}
	for instance_id in ["scope-common", "scope-rare", "scope-epic", "scope-legendary", "scope-equipped"]:
		profiles[instance_id] = _profile("sidegrade", 0.0, 0.0, 0.0, [])
	var fixture := _new_fixture(profiles)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var manager = fixture["manager"]
	var recording = fixture["recording_salvage"]
	assert_true(inventory.add_items([
		_item("scope-common", EquipmentRarityScript.COMMON),
		_item("scope-rare", EquipmentRarityScript.RARE),
		_item("scope-epic", EquipmentRarityScript.EPIC),
		_item("scope-legendary", EquipmentRarityScript.LEGENDARY),
		_item("scope-equipped", EquipmentRarityScript.LEGENDARY),
	]), "%s fixtures enter Inventory" % label)
	assert_true(manager.equip("scope-equipped"), "%s Loadout item equips" % label)
	panel.open_panel()
	for rarity in EquipmentRarityScript.all_values():
		panel.set_one_click_rarity_selected(rarity, rarity in selected_rarities)
	assert_equal(panel.get_one_click_salvage_target_ids(), expected_ids, "%s target is complete Inventory × selected rarity" % label)
	var one_click_succeeded: bool = panel.one_click_salvage()
	assert_true(one_click_succeeded, "%s one-click executes immediately" % label)
	assert_equal(recording.batch_calls, 1, "%s calls salvage_batch exactly once" % label)
	assert_equal(recording.one_calls, 0, "%s never loops through salvage_one" % label)
	assert_equal(recording.batch_requests[0], expected_ids, "%s freezes exact target IDs" % label)
	assert_false(panel.has_pending_salvage_confirmation(), "%s never creates high-quality confirmation" % label)
	assert_true(fixture["loadout"].get_item(EquipmentSlotScript.WEAPON) != null, "%s never targets Loadout ownership" % label)
	assert_contains(panel.get_operation_hint(), "已分解 %d 件装备" % expected_ids.size(), "%s success shows count" % label)
	assert_contains(panel.get_operation_hint(), "装备精华 ×", "%s success shows Essence" % label)
	for rarity in EquipmentRarityScript.all_values():
		assert_equal(panel.is_one_click_rarity_selected(rarity), rarity in selected_rarities, "%s salvage keeps selector runtime state for %s" % [label, EquipmentRarityScript.to_id(rarity)])
	_free_fixture(fixture)


func _test_one_click_ignores_filter_and_recommendations() -> void:
	var profiles := {
		"hidden-side-common": _profile("sidegrade", 0.0, 0.0, 0.0, []),
		"strong-rare": _profile("strong_recommendation", 0.10, 0.10, 0.0, ["output_up"]),
		"build-epic": _profile("build_candidate", 0.0, 0.0, 0.0, ["skill_build"]),
		"down-legendary": _profile("clear_downgrade", -0.10, -0.10, 0.0, ["multi_core_down"]),
	}
	var fixture := _new_fixture(profiles)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var recording = fixture["recording_salvage"]
	assert_true(inventory.add_items([
		_item("hidden-side-common", EquipmentRarityScript.COMMON),
		_item("strong-rare", EquipmentRarityScript.RARE),
		_item("build-epic", EquipmentRarityScript.EPIC),
		_item("down-legendary", EquipmentRarityScript.LEGENDARY),
	]), "filter-independent one-click fixtures enter Inventory")
	panel.open_panel()
	panel.set_attention_filter_enabled(true)
	assert_equal(panel.get_inventory_view_instance_ids(), ["build-epic", "strong-rare"], "attention filter hides sidegrade and downgrade")
	for rarity in EquipmentRarityScript.all_values():
		panel.set_one_click_rarity_selected(rarity, true)
	var expected_ids := ["hidden-side-common", "strong-rare", "build-epic", "down-legendary"]
	assert_equal(panel.get_one_click_salvage_target_ids(), expected_ids, "hidden and every recommendation class remain one-click targets")
	assert_true(panel.one_click_salvage(), "filtered one-click executes")
	assert_equal(recording.batch_requests[0], expected_ids, "visible list never narrows destructive target")
	assert_equal(recording.batch_calls, 1, "filtered one-click remains one transaction")
	_free_fixture(fixture)


func _test_one_click_failure_feedback_is_single_request() -> void:
	for case in [
		{
			"name": "gameplay rejection",
			"result": EquipmentSalvageResultScript.new(
				EquipmentSalvageResultScript.STATUS_GAMEPLAY_REJECTION,
				"not_owned",
			),
			"expected": "分解未执行",
		},
		{
			"name": "technical failure",
			"result": EquipmentSalvageResultScript.new(
				EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
				"rollback_failed",
				"transaction",
				"Injected one-click failure",
			),
			"expected": "技术故障",
		},
	]:
		var profiles := {"failure-common": _profile("sidegrade", 0.0, 0.0, 0.0, [])}
		var fixture := _new_fixture(profiles, null, case["result"])
		var panel = fixture["panel"]
		var inventory = fixture["inventory"]
		var recording = fixture["recording_salvage"]
		assert_true(inventory.add_item(_item("failure-common", EquipmentRarityScript.COMMON)), "%s fixture enters Inventory" % case["name"])
		panel.open_panel()
		assert_false(panel.one_click_salvage(), "%s is not reported as success" % case["name"])
		assert_equal(recording.batch_calls, 1, "%s issues exactly one request" % case["name"])
		assert_equal(recording.one_calls, 0, "%s never falls back to salvage_one" % case["name"])
		assert_true(inventory.has_item("failure-common"), "%s preserves Inventory" % case["name"])
		var feedback: String = panel.get_operation_hint() + "\n" + panel.get_last_error()
		assert_contains(feedback, case["expected"], "%s has non-success feedback" % case["name"])
		assert_false(feedback.contains("已分解"), "%s never displays one-click success" % case["name"])
		assert_false(panel.has_pending_salvage_confirmation(), "%s never creates pending confirmation" % case["name"])
		_free_fixture(fixture)


func _new_fixture(
	scripted_profiles = null,
	character = null,
	forced_salvage_result = null,
	count_formal_evaluation: bool = false,
	parent: Node = null
) -> Dictionary:
	if character == null:
		character = CharacterStateScript.create_default(
			_configs["core_stats"],
			_configs["progression"],
			_configs["equipment_slots"],
			"warrior",
		)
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
	var feature_resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	var formal_salvage = EquipmentSalvageServiceScript.new({
		"inventory": inventory,
		"loadout": loadout,
		"wallet": wallet,
		"equipment_repository": _equipment_repository,
	})
	var recording_salvage = RecordingSalvageService.new(
		formal_salvage, forced_salvage_result
	)
	var enhancement_service = SlotEnhancementServiceScript.new({
		"equipment_repository": _equipment_repository,
		"feature_unlock_resolver": feature_resolver,
		"character_state": character,
		"slot_enhancement_state": enhancement_state,
		"wallet": wallet,
	})
	var auto_settings = AutoSalvageSettingsScript.new()
	var auto_policy = SafeCommonAutoSalvagePolicyScript.new(_equipment_repository)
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
	var formal_evaluation = EquipmentEvaluationServiceScript.new({
		"character_state": character,
		"equipment_comparison_service": comparison,
		"combat_math": combat_math,
		"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
		"feature_unlock_resolver": feature_resolver,
		"equipment_loadout": loadout,
		"affix_repository": _affix_repository,
		"equipment_evaluation": _configs["equipment_evaluation"],
	})
	var evaluation_service = formal_evaluation
	var classifier = EquipmentRecommendationClassifierScript.new(
		_configs["equipment_evaluation"]
	)
	if scripted_profiles != null:
		evaluation_service = ScriptedEvaluationService.new(scripted_profiles)
		classifier = ScriptedRecommendationClassifier.new()
	var counting_evaluation = null
	if count_formal_evaluation:
		counting_evaluation = CountingEvaluationService.new(evaluation_service)
		evaluation_service = counting_evaluation
	var auto_service = AutoSalvageServiceScript.new({
		"settings": auto_settings,
		"feature_unlock_resolver": feature_resolver,
		"character_state": character,
		"inventory": inventory,
		"loadout": loadout,
		"equipment_repository": _equipment_repository,
		"policy": auto_policy,
		"salvage_service": formal_salvage,
		"evaluation_service": evaluation_service,
		"recommendation_classifier": classifier,
	})
	var lock_service = EquipmentLockServiceScript.new({
		"inventory": inventory,
		"loadout": loadout,
	})
	var panel = (load(PANEL_SCENE_PATH) as PackedScene).instantiate()
	assert_true(panel.configure({
		"inventory": inventory,
		"loadout": loadout,
		"equipment_manager": manager,
		"equipment_repository": _equipment_repository,
		"affix_repository": _affix_repository,
		"comparison_service": comparison,
		"evaluation_service": evaluation_service,
		"recommendation_classifier": classifier,
		"session_controller": DisplaySession.new(),
		"salvage_service": recording_salvage,
		"equipment_lock_service": lock_service,
		"slot_enhancement_service": enhancement_service,
		"slot_enhancement_state": enhancement_state,
		"resource_wallet": wallet,
		"auto_salvage_settings": auto_settings,
		"auto_salvage_service": auto_service,
		"feature_unlock_resolver": feature_resolver,
		"character_state": character,
	}), "M9-03 panel fixture configures")
	if parent == null:
		parent = Engine.get_main_loop().root
	parent.add_child(panel)
	return {
		"panel": panel,
		"inventory": inventory,
		"loadout": loadout,
		"manager": manager,
		"wallet": wallet,
		"character": character,
		"enhancement_state": enhancement_state,
		"enhancement_service": enhancement_service,
		"formal_evaluation": formal_evaluation,
		"counting_evaluation": counting_evaluation,
		"recording_salvage": recording_salvage,
		"auto_salvage_settings": auto_settings,
	}


func _profile(
	classification: String,
	battle_power_delta,
	output_delta,
	ehp_delta,
	reasons: Array
) -> Dictionary:
	return {
		"evaluation_valid": true,
		"battle_power_delta_percent": battle_power_delta,
		"output_delta_percent": output_delta,
		"ehp_delta_percent": ehp_delta,
		"mock_classification": classification,
		"mock_reason_codes": reasons.duplicate(),
	}


func _item(instance_id: String, rarity: int):
	var affix_count: int = int({
		EquipmentRarityScript.COMMON: 0,
		EquipmentRarityScript.RARE: 1,
		EquipmentRarityScript.EPIC: 3,
		EquipmentRarityScript.LEGENDARY: 4,
	}.get(rarity, 0))
	var affixes: Array[Dictionary] = []
	var affix_ids := ["attack_percent", "hp_percent", "defense_percent", "crit_rate"]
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


func _entry_text(panel, instance_id: String) -> String:
	var item_list := panel.get_node("%InventoryList") as ItemList
	for item_index in range(item_list.item_count):
		if String(item_list.get_item_metadata(item_index)) == instance_id:
			return item_list.get_item_text(item_index)
	return ""


func _free_fixture(fixture: Dictionary) -> void:
	var panel = fixture.get("panel")
	if panel == null:
		return
	if panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
	panel.free()
