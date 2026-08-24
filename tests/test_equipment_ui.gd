extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const AutoSalvageServiceScript = preload("res://scripts/equipment/auto_salvage_service.gd")
const AutoSalvageSettingsScript = preload("res://scripts/equipment/auto_salvage_settings.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentEvaluationServiceScript = preload(
	"res://scripts/equipment/equipment_evaluation_service.gd"
)
const EquipmentRecommendationClassifierScript = preload(
	"res://scripts/equipment/equipment_recommendation_classifier.gd"
)
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const EquipmentSalvageServiceScript = preload(
	"res://scripts/equipment/equipment_salvage_service.gd"
)
const EquipmentSalvageResultScript = preload(
	"res://scripts/equipment/equipment_salvage_result.gd"
)
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SafeCommonAutoSalvagePolicyScript = preload(
	"res://scripts/equipment/safe_common_auto_salvage_policy.gd"
)
const SlotEnhancementServiceScript = preload(
	"res://scripts/equipment/slot_enhancement_service.gd"
)
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const PANEL_SCENE_PATH := "res://scenes/ui/equipment_panel.tscn"
const ORDINARY_AFFIX_IDS := [
	"attack_percent",
	"hp_percent",
	"defense_percent",
	"crit_rate",
	"crit_damage",
	"attack_speed_percent",
	"penetration_flat",
	"haste",
	"basic_attack_damage",
	"skill_damage",
	"boss_damage",
	"burn_damage",
	"full_hp_damage",
	"low_hp_damage",
	"crit_heal",
]

var _configs: Dictionary = {}
var _equipment_repository
var _affix_repository


class DisplaySession:
	extends RefCounted

	var state: Dictionary = {
		"phase": "idle",
		"is_paused": false,
		"battle_serial": 0,
	}
	var pause_calls: int = 0

	func get_state() -> Dictionary:
		return state.duplicate(true)


class AutoFeedbackSource:
	extends RefCounted

	var feedback: Dictionary = {}

	func get_last_auto_salvage_feedback() -> Dictionary:
		return feedback.duplicate(true)


class FixedSalvageService:
	extends RefCounted

	var result

	func _init(p_result) -> void:
		result = p_result

	func salvage_one(_instance_id: String):
		return result

	func salvage_batch(_instance_ids: Array):
		return result


class CountingSalvageService:
	extends RefCounted

	var delegate
	var one_calls: int = 0
	var batch_calls: int = 0
	var batch_requests: Array[Array] = []

	func _init(p_delegate) -> void:
		delegate = p_delegate

	func salvage_one(instance_id: String):
		one_calls += 1
		return delegate.salvage_one(instance_id)

	func salvage_batch(instance_ids: Array):
		batch_calls += 1
		batch_requests.append(instance_ids.duplicate())
		return delegate.salvage_batch(instance_ids)


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"resources",
		"reward_policy",
		"equipment",
		"equipment_slots",
		"affixes",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
		"equipment_evaluation",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	assert_true(_equipment_repository.is_valid(), "equipment UI Repository initializes")
	assert_true(_affix_repository.is_valid(), "equipment UI Affix Repository initializes")
	_test_overlay_structure_and_main_entry_do_not_pause()
	_test_active_battle_rule_uses_operation_feedback_only()
	_test_empty_state_newest_first_and_selection_stability()
	_test_noop_refresh_preserves_render_state()
	_test_details_render_every_ordinary_affix()
	_test_core_stat_comparison_shows_current_preview_and_delta()
	_test_equip_swap_and_unequip_use_domain_ownership()
	_test_next_encounter_hint_tracks_battle_serial()
	_test_active_battle_equip_only_changes_next_encounter()
	_test_rarity_colors_and_manual_salvage_ui()
	_test_batch_salvage_uses_formal_multi_selected_signal()
	_test_slot_enhancement_and_auto_salvage_ui()


func _test_active_battle_rule_uses_operation_feedback_only() -> void:
	var session = DisplaySession.new()
	var fixture := _new_panel_fixture(session)
	var panel = fixture["panel"]
	assert_true(
		panel.find_child("ActiveBattleHint", true, false) == null,
		"EquipmentPanel does not reserve a permanent active-battle hint row",
	)
	for phase in ["battle", "intermission", "revive", "idle", "settlement"]:
		session.state["phase"] = phase
		panel.refresh_view()
		assert_equal(panel.get_operation_hint(), "", "%s refresh does not create unsolicited feedback" % phase)
	_free_node(panel)


func _test_overlay_structure_and_main_entry_do_not_pause() -> void:
	var main_scene: PackedScene = load(MAIN_SCENE_PATH)
	var main = main_scene.instantiate()
	var suffix := str(Time.get_ticks_usec())
	var persistence_paths := {
		"save_path": "res://.test_artifacts/equipment_ui_%s_save.json" % suffix,
		"backup_path": "res://.test_artifacts/equipment_ui_%s_save.bak" % suffix,
		"temporary_path": "res://.test_artifacts/equipment_ui_%s_save.tmp" % suffix,
		"backup_temporary_path": "res://.test_artifacts/equipment_ui_%s_save.bak.tmp" % suffix,
	}
	_cleanup_persistence_paths(persistence_paths)
	assert_true(
		main.configure_for_testing(persistence_paths),
		"formal Main UI accepts isolated persistence paths",
	)
	_add_node(main)
	assert_true(main.is_runtime_ready(), "formal Main UI initializes headlessly")
	assert_true(main.get("_equipment_evaluation_service").is_valid(), "Main owns the formal EquipmentEvaluationService")
	assert_true(main.get("_equipment_recommendation_classifier").is_valid(), "Main owns the formal EquipmentRecommendationClassifier")
	var panel = main.get("_equipment_panel")
	assert_true(panel is PanelContainer, "equipment UI is an independent overlay PanelContainer")
	assert_true(panel.get_parent() == main, "equipment overlay is attached directly to Main")
	assert_true(panel.get("_evaluation_service") == main.get("_equipment_evaluation_service"), "Main injects its EvaluationService into EquipmentPanel")
	assert_true(panel.get("_recommendation_classifier") == main.get("_equipment_recommendation_classifier"), "Main injects its classifier into EquipmentPanel")
	assert_true(panel.get_node("%InventoryList") is ItemList, "overlay has an Inventory column")
	assert_true(panel.get_node("%EquipmentDetailText") is RichTextLabel, "overlay has a detail/comparison column")
	assert_true(panel.get_node("%LoadoutList") is ItemList, "overlay has a Loadout column")
	var feedback_label := panel.get_node("%EquipmentFeedbackLabel") as Label
	assert_true(feedback_label != null, "equipment feedback uses one shared Header label")
	assert_true(
		feedback_label.get_parent().name == "Header",
		"shared feedback reuses the existing Header height",
	)
	assert_true(
		panel.find_child("FeedbackOverlay", true, false) == null,
		"equipment footer has no multi-label feedback overlay",
	)
	assert_true(
		panel.find_child("SalvageConfirmationIdentity", true, false) == null,
		"salvage confirmation has no absolute-position identity overlay",
	)
	assert_false(panel.visible, "equipment overlay starts closed")
	var session = main.get("_session_controller")
	var state_before: Dictionary = session.get_state()
	(main.get_node("%EquipmentButton") as Button).emit_signal("pressed")
	assert_true(panel.visible, "Main equipment entry opens the overlay")
	assert_equal(session.get_state(), state_before, "opening equipment UI does not pause or mutate Session")
	var modal_body := panel.get_node("%EquipmentModalBody") as PanelContainer
	var backdrop_style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	var body_style := modal_body.get_theme_stylebox("panel") as StyleBoxFlat
	assert_approx(panel.anchor_right, 1.0, "equipment modal backdrop reaches the viewport right edge")
	assert_approx(panel.anchor_bottom, 1.0, "equipment modal backdrop reaches the viewport bottom edge")
	assert_equal(panel.mouse_filter, Control.MOUSE_FILTER_STOP, "equipment backdrop blocks Main input")
	assert_true(backdrop_style != null, "equipment backdrop uses an explicit flat style")
	assert_approx(backdrop_style.bg_color.a, 0.42, "equipment backdrop remains translucent")
	assert_equal(modal_body.custom_minimum_size, Vector2(1180, 680), "M6 equipment body uses the playtest target size")
	assert_true(
		modal_body.custom_minimum_size.x < 1280.0
		and modal_body.custom_minimum_size.y < 720.0,
		"equipment body stays smaller than the formal viewport",
	)
	assert_true(body_style != null, "equipment body uses an explicit flat style")
	assert_approx(body_style.bg_color.a, 1.0, "equipment body is fully opaque")
	assert_true(modal_body.get_parent() is CenterContainer, "equipment body is owned by a centering container")
	assert_false(
		(modal_body.get_parent() as CenterContainer).use_top_left,
		"equipment body uses centered rather than top-left alignment",
	)
	(main.get_node("%EquipmentButton") as Button).emit_signal("pressed")
	assert_false(panel.visible, "Main equipment entry closes the overlay")
	assert_equal(session.get_state(), state_before, "closing equipment UI does not pause or mutate Session")
	var runtime_inventory = main.get("_equipment_inventory")
	assert_true(
		runtime_inventory.add_item(
			_quality_item("main-ui-weapon", EquipmentRarityScript.COMMON, 25.0)
		),
		"formal Main UI fixture receives one fixed equipment instance"
	)
	(main.get_node("%StartButton") as Button).emit_signal("pressed")
	var battle_snapshot: Dictionary = session.get_current_combat_state()
	var power_before := int((main.get_node("%BattlePowerValue") as Label).text)
	(main.get_node("%EquipmentButton") as Button).emit_signal("pressed")
	assert_true(panel.select_inventory_item("main-ui-weapon"), "formal Main panel selects runtime Inventory equipment")
	assert_true(panel.equip_selected(), "formal Main panel routes equip through EquipmentManager")
	assert_equal(session.get_current_combat_state(), battle_snapshot, "formal Main UI equip preserves active CombatState")
	assert_true(
		int((main.get_node("%BattlePowerValue") as Label).text) > power_before,
		"formal Main immediately refreshes current-configuration BattlePower"
	)
	assert_contains(panel.get_operation_hint(), "下一场战斗", "formal Main active-battle equip shows timing notice")
	assert_true(
		main.get("_resource_wallet").apply_delta(
			{"gold": 1000, "materials": {"equipment_essence": 20}}
		),
		"formal Main UI enhancement fixture funds the shared Wallet",
	)
	main.get("_character_state").global_layer = 10
	var combat_before_enhancement: Dictionary = session.get_current_combat_state()
	assert_true(panel.select_loadout_slot(EquipmentSlotScript.HELMET), "formal Main selects an empty enhancement slot")
	assert_true(panel.enhance_selected_slot(), "formal Main UI routes enhancement through SlotEnhancementService")
	assert_equal(session.get_current_combat_state(), combat_before_enhancement, "active-battle UI enhancement leaves current CombatState exact")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "formal Main enhancement reports next-encounter timing")
	assert_equal(
		(main.get_node("%EquipmentEssenceValue") as Label).text,
		str(main.get("_resource_wallet").get_material("equipment_essence")),
		"formal Main Equipment Essence display refreshes after enhancement",
	)
	assert_true(
		runtime_inventory.add_item(
			_quality_item("main-ui-salvage", EquipmentRarityScript.COMMON, 1.0)
		),
		"formal Main manual salvage fixture enters live Inventory",
	)
	panel.refresh_view()
	assert_true(panel.select_inventory_item("main-ui-salvage"), "formal Main manual salvage fixture selects")
	assert_true(panel.salvage_selected(), "formal Main manual salvage routes through production service")
	assert_false(runtime_inventory.has_item("main-ui-salvage"), "formal Main manual salvage removes its target")
	assert_equal(
		(main.get_node("%EquipmentEssenceValue") as Label).text,
		str(main.get("_resource_wallet").get_material("equipment_essence")),
		"formal Main Equipment Essence display refreshes after salvage",
	)
	var inventory_revision_before := int(panel.get("_inventory_render_revision"))
	var loadout_revision_before := int(panel.get("_loadout_render_revision"))
	var session_time_before := float(session.get_state()["session_time"])
	main._process(0.01)
	assert_true(
		float(session.get_state()["session_time"]) > session_time_before,
		"open equipment overlay does not stop active Session advancement"
	)
	assert_equal(
		int(panel.get("_inventory_render_revision")),
		inventory_revision_before,
		"ordinary Main frame does not rebuild unchanged InventoryList"
	)
	assert_equal(
		int(panel.get("_loadout_render_revision")),
		loadout_revision_before,
		"ordinary Main frame does not rebuild unchanged LoadoutList"
	)
	main.set("_persistence_enabled", false)
	_free_node(main)
	_cleanup_persistence_paths(persistence_paths)


func _test_empty_state_newest_first_and_selection_stability() -> void:
	var session = DisplaySession.new()
	var fixture := _new_panel_fixture(session)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	assert_true(panel.open_panel(), "configured equipment overlay opens")
	assert_false(session.state["is_paused"], "opening overlay does not change pause state")
	assert_equal(session.pause_calls, 0, "opening overlay calls no pause API")
	assert_true((panel.get_node("%InventoryEmptyLabel") as Label).visible, "empty Inventory has a clear empty state")
	assert_equal((panel.get_node("%LoadoutList") as ItemList).item_count, 8, "Loadout always renders the formal eight slots")
	for index in range(8):
		assert_contains(
			(panel.get_node("%LoadoutList") as ItemList).get_item_text(index),
			"空",
			"empty formal slot %d is visible" % index
		)

	var oldest = _common_item("ui-oldest", "weapon", {"atk": 1.0})
	var middle = _common_item("ui-middle", "helmet", {"hp": 2.0})
	var newest = _common_item("ui-newest", "ring", {"atk": 3.0})
	assert_true(inventory.add_items([oldest, middle]), "Inventory fixture preserves acquisition order")
	panel.refresh_view()
	assert_equal(panel.get_inventory_view_instance_ids(), ["ui-middle", "ui-oldest"], "UI presents a newest-first copy")
	assert_equal(_instance_ids(inventory.get_items()), ["ui-oldest", "ui-middle"], "UI sorting does not mutate domain order")
	assert_true(panel.select_inventory_item("ui-oldest"), "older item can be selected by stable instance ID")
	assert_contains(panel.get_detail_text(), "攻击 +1", "detail reads saved EquipmentInstance main_stats")
	assert_true(inventory.add_item(newest), "a newer Loot item enters the domain Inventory")
	panel.refresh_view()
	assert_equal(panel.get_inventory_view_instance_ids(), ["ui-newest", "ui-middle", "ui-oldest"], "refresh places new Loot first")
	assert_equal(panel.get_selected_instance_id(), "ui-oldest", "refresh preserves selection by instance ID")
	assert_equal(_instance_ids(inventory.get_items()), ["ui-oldest", "ui-middle", "ui-newest"], "refresh still preserves acquisition order")
	panel.close_panel()
	assert_false(panel.visible, "close action hides the independent overlay")
	assert_false(session.state["is_paused"], "closing overlay leaves pause state unchanged")
	_free_node(panel)


func _test_noop_refresh_preserves_render_state() -> void:
	var session = DisplaySession.new()
	var fixture := _new_panel_fixture(session)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var loadout = fixture["loadout"]
	var items: Array = []
	for item_index in range(48):
		items.append(
			_common_item(
				"stable-%02d" % item_index,
				"weapon",
				{"atk": 1.0 + float(item_index) * 0.01}
			)
		)
	assert_true(inventory.add_items(items), "scroll fixture adds a long Inventory")
	assert_true(panel.open_panel(), "long Inventory panel opens")
	assert_true(panel.select_inventory_item("stable-20"), "long Inventory selects a stable instance ID")
	var inventory_list := panel.get_node("%InventoryList") as ItemList
	var scroll_bar := inventory_list.get_v_scroll_bar()
	var maximum_scroll := maxf(0.0, scroll_bar.max_value - scroll_bar.page)
	assert_true(maximum_scroll > 0.0, "long Inventory exposes a non-zero vertical scroll range")
	scroll_bar.value = maximum_scroll * 0.5
	var scroll_before := scroll_bar.value
	assert_true(scroll_before > 0.0, "scroll fixture starts away from the top")
	var inventory_revision := int(panel.get("_inventory_render_revision"))
	var loadout_revision := int(panel.get("_loadout_render_revision"))
	var domain_order_before := _instance_ids(inventory.get_items())

	for _refresh_index in range(8):
		panel.refresh_view()
	assert_equal(
		int(panel.get("_inventory_render_revision")),
		inventory_revision,
		"eight no-op refreshes do not rebuild InventoryList"
	)
	assert_equal(
		int(panel.get("_loadout_render_revision")),
		loadout_revision,
		"eight no-op refreshes do not rebuild LoadoutList"
	)
	assert_equal(panel.get_selected_instance_id(), "stable-20", "no-op refreshes preserve selected instance ID")
	assert_approx(scroll_bar.value, scroll_before, "no-op refreshes preserve Inventory scroll position")
	assert_equal(_instance_ids(inventory.get_items()), domain_order_before, "no-op refreshes preserve domain order")

	session.state["phase"] = "battle"
	panel.refresh_view()
	assert_equal(panel.get_operation_hint(), "", "battle refresh does not add a permanent hint")
	assert_equal(
		int(panel.get("_inventory_render_revision")),
		inventory_revision,
		"battle phase change does not rebuild InventoryList"
	)
	assert_equal(
		int(panel.get("_loadout_render_revision")),
		loadout_revision,
		"battle phase change does not rebuild LoadoutList"
	)

	var newest = _common_item("stable-new-loot", "helmet", {"hp": 5.0})
	assert_true(inventory.add_item(newest), "new Loot enters the unchanged domain Inventory")
	panel.refresh_view()
	inventory_revision += 1
	assert_equal(
		int(panel.get("_inventory_render_revision")),
		inventory_revision,
		"new Loot rebuilds InventoryList exactly once"
	)
	assert_equal(
		int(panel.get("_loadout_render_revision")),
		loadout_revision,
		"new Loot does not rebuild unchanged LoadoutList"
	)
	assert_equal(panel.get_inventory_view_instance_ids()[0], "stable-new-loot", "new Loot appears at the top")
	assert_equal(panel.get_selected_instance_id(), "stable-20", "new Loot preserves the existing selection")
	var expected_domain_order := domain_order_before.duplicate()
	expected_domain_order.append("stable-new-loot")
	assert_equal(_instance_ids(inventory.get_items()), expected_domain_order, "newest-first view leaves domain append order intact")
	panel.refresh_view()
	assert_equal(
		int(panel.get("_inventory_render_revision")),
		inventory_revision,
		"post-Loot no-op refresh performs no second rebuild"
	)

	assert_true(panel.equip_selected(), "selected item equips through EquipmentManager")
	inventory_revision += 1
	loadout_revision += 1
	assert_equal(int(panel.get("_inventory_render_revision")), inventory_revision, "equip refreshes InventoryList once")
	assert_equal(int(panel.get("_loadout_render_revision")), loadout_revision, "equip refreshes LoadoutList once")
	assert_equal(String(loadout.get_item(EquipmentSlotScript.WEAPON).instance_id), "stable-20", "equip refresh shows the selected weapon")

	assert_true(panel.select_inventory_item("stable-21"), "replacement item remains selectable")
	assert_true(panel.equip_selected(), "replacement swaps through EquipmentManager")
	inventory_revision += 1
	loadout_revision += 1
	assert_equal(int(panel.get("_inventory_render_revision")), inventory_revision, "swap refreshes InventoryList once")
	assert_equal(int(panel.get("_loadout_render_revision")), loadout_revision, "swap refreshes LoadoutList once")
	assert_equal(String(loadout.get_item(EquipmentSlotScript.WEAPON).instance_id), "stable-21", "swap refresh shows replacement weapon")

	assert_true(panel.select_loadout_slot(EquipmentSlotScript.WEAPON), "replacement Loadout slot selects")
	assert_true(panel.unequip_selected(), "replacement unequips through EquipmentManager")
	inventory_revision += 1
	loadout_revision += 1
	assert_equal(int(panel.get("_inventory_render_revision")), inventory_revision, "unequip refreshes InventoryList once")
	assert_equal(int(panel.get("_loadout_render_revision")), loadout_revision, "unequip refreshes LoadoutList once")
	assert_true(loadout.is_empty(), "unequip refresh leaves formal Loadout empty")
	_free_node(panel)


func _test_details_render_every_ordinary_affix() -> void:
	var fixture := _new_panel_fixture(DisplaySession.new())
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	for affix_id in ORDINARY_AFFIX_IDS:
		assert_true(
			inventory.add_item(_rare_item("ui-affix-%s" % affix_id, affix_id)),
			"ordinary Affix fixture %s enters Inventory" % affix_id
		)
	panel.open_panel()
	for affix_id in ORDINARY_AFFIX_IDS:
		assert_true(panel.select_inventory_item("ui-affix-%s" % affix_id), "UI selects ordinary Affix %s" % affix_id)
		var definition: Dictionary = _affix_repository.get_affix(affix_id)
		var detail: String = panel.get_detail_text()
		assert_contains(detail, "[稀有]", "detail renders formal rarity for %s" % affix_id)
		assert_contains(detail, "Item Lv.1", "detail renders ItemLevel for %s" % affix_id)
		assert_contains(detail, String(definition["display_name_zh"]), "detail renders official name for %s" % affix_id)
		if String(definition["value_kind"]) == "flat":
			assert_contains(detail, "+", "flat detail renders a signed value for %s" % affix_id)
		else:
			assert_contains(detail, "%", "ratio detail renders a percentage for %s" % affix_id)
		assert_contains(panel.get_comparison_text(), "当前配置战斗力", "inventory detail includes formal comparison for %s" % affix_id)
	assert_contains(
		(panel.find_child("BattlePowerNote", true, false) as Label).text,
		"部分构筑词条不计入战斗力",
		"comparison UI explains BattlePower limitations"
	)
	_free_node(panel)


func _test_core_stat_comparison_shows_current_preview_and_delta() -> void:
	var fixture := _new_panel_fixture(DisplaySession.new())
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	assert_true(
		inventory.add_item(
			_common_item("ui-core-comparison", "weapon", {"atk": 12.5})
		),
		"core comparison fixture enters Inventory"
	)
	panel.open_panel()
	assert_true(
		panel.select_inventory_item("ui-core-comparison"),
		"core comparison fixture selects"
	)
	var comparison_text: String = panel.get_comparison_text()
	for display_name in [
		"生命",
		"攻击",
		"防御",
		"攻速",
		"暴击率",
		"暴击伤害",
		"穿透",
		"技能急速",
	]:
		var comparison_line := _line_starting_with(
			comparison_text, "%s " % display_name
		)
		assert_false(
			comparison_line.is_empty(),
			"core comparison renders %s" % display_name
		)
		assert_contains(
			comparison_line,
			" → ",
			"%s shows current to preview values" % display_name
		)
		assert_contains(
			comparison_line,
			"（",
			"%s shows a parenthesized delta" % display_name
		)
	assert_contains(
		_line_starting_with(comparison_text, "攻击 "),
		"（+",
		"increased ATK shows a positive delta"
	)
	_free_node(panel)


func _test_equip_swap_and_unequip_use_domain_ownership() -> void:
	var session = DisplaySession.new()
	var fixture := _new_panel_fixture(session)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var loadout = fixture["loadout"]
	var old_item = _common_item("ui-swap-old", "weapon", {"atk": 1.0})
	var new_item = _common_item("ui-swap-new", "weapon", {"atk": 8.0})
	assert_true(inventory.add_items([old_item, new_item]), "swap fixtures enter Inventory")
	panel.open_panel()
	assert_true(panel.select_inventory_item("ui-swap-old"), "old weapon is selected")
	assert_true(panel.equip_selected(), "UI equips through EquipmentManager")
	assert_equal(panel.get_operation_hint(), "", "ordinary non-battle equip emits no low-value feedback")
	assert_true(loadout.get_item(EquipmentSlotScript.WEAPON) == old_item, "old weapon enters Loadout")
	assert_false(inventory.has_item("ui-swap-old"), "equipped item leaves Inventory ownership")
	assert_true(panel.select_inventory_item("ui-swap-new"), "replacement weapon is selected")
	assert_true(panel.equip_selected(), "UI swaps through EquipmentManager")
	assert_equal(panel.get_operation_hint(), "", "ordinary non-battle swap emits no low-value feedback")
	assert_true(loadout.get_item(EquipmentSlotScript.WEAPON) == new_item, "replacement enters Loadout atomically")
	assert_true(inventory.has_item("ui-swap-old"), "replaced item returns to Inventory")
	assert_false(inventory.has_item("ui-swap-new"), "replacement has only Loadout ownership")
	assert_true(panel.select_loadout_slot(EquipmentSlotScript.WEAPON), "equipped slot can be selected")
	assert_true(panel.unequip_selected(), "UI unequips through EquipmentManager")
	assert_equal(panel.get_operation_hint(), "", "ordinary non-battle unequip emits no low-value feedback")
	assert_true(loadout.is_empty(), "unequip clears the Loadout slot")
	assert_true(inventory.has_item("ui-swap-new"), "unequipped item returns to Inventory")
	assert_equal(inventory.get_count(), 2, "equip/swap/unequip preserves total ownership")

	session.state["phase"] = "battle"
	assert_true(panel.select_inventory_item("ui-swap-new"), "battle-time item can be selected")
	assert_true(panel.equip_selected(), "normal/elite battle permits Loadout configuration")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "battle-time operation makes snapshot timing explicit")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "active battle notice is operation-scoped")
	_free_node(panel)


func _test_next_encounter_hint_tracks_battle_serial() -> void:
	var session = DisplaySession.new()
	session.state["phase"] = "battle"
	session.state["battle_serial"] = 7
	var fixture := _new_panel_fixture(session)
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	assert_true(
		inventory.add_items(
			[
				_common_item("hint-first", "weapon", {"atk": 1.0}),
				_common_item("hint-second", "weapon", {"atk": 2.0}),
			]
		),
		"hint lifecycle fixtures enter Inventory"
	)
	panel.open_panel()
	assert_true(panel.select_inventory_item("hint-first"), "first hint item selects")
	assert_true(panel.equip_selected(), "first active-battle equip succeeds")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "first active-battle equip creates pending hint")
	assert_true(panel.select_inventory_item("hint-second"), "same-battle replacement selects")
	assert_true(panel.equip_selected(), "same-battle replacement succeeds")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "multiple changes in one battle share the pending hint")

	session.state["phase"] = "intermission"
	panel.refresh_view()
	assert_contains(
		panel.get_operation_hint(),
		"下一场战斗",
		"ending the old battle does not clear the hint before a new encounter starts"
	)
	session.state["phase"] = "battle"
	session.state["battle_serial"] = 8
	panel.refresh_view()
	assert_equal(panel.get_operation_hint(), "", "next battle serial clears the applied operation hint")
	assert_equal(panel.get_operation_hint(), "", "no permanent rule remains after applied feedback expires")

	assert_true(panel.select_loadout_slot(EquipmentSlotScript.WEAPON), "new battle equipped slot selects")
	assert_true(panel.unequip_selected(), "new battle unequip creates a new pending lifecycle")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "new-battle unequip recreates pending hint")
	session.state["battle_serial"] = 9
	panel.refresh_view()
	assert_equal(panel.get_operation_hint(), "", "following encounter clears the recreated hint")
	_free_node(panel)


func _test_active_battle_equip_only_changes_next_encounter() -> void:
	var equipped_character = _new_safe_character()
	var control_character = _new_safe_character()
	var equipped_loadout = EquipmentLoadoutScript.new()
	var control_loadout = EquipmentLoadoutScript.new()
	var equipped_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	var control_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	var equipped_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository, _affix_repository, equipped_state
	)
	var control_aggregator = EquipmentStatAggregatorScript.new(
		_equipment_repository, _affix_repository, control_state
	)
	var equipped_session = _new_session(
		equipped_character,
		equipped_loadout,
		equipped_aggregator,
		[91001, 91002],
		equipped_state,
	)
	var control_session = _new_session(
		control_character,
		control_loadout,
		control_aggregator,
		[91001, 91002],
		control_state,
	)
	assert_true(equipped_session.start_auto_battle(), "UI equipment Battle A starts")
	assert_true(control_session.start_auto_battle(), "control Battle A starts")
	var battle_a_snapshot: Dictionary = equipped_session.get_current_combat_state()
	var battle_a_seed := int(equipped_session.get_state()["last_battle_seed"])
	assert_equal(battle_a_snapshot, control_session.get_current_combat_state(), "both Battle A snapshots start equal")

	var inventory = EquipmentInventoryScript.new()
	var candidate = _common_item("ui-next-battle", "weapon", {"atk": 25.0})
	assert_true(inventory.add_item(candidate), "next-encounter weapon enters Inventory")
	var panel_fixture := _new_panel_fixture(
		equipped_session,
		equipped_character,
		inventory,
		equipped_loadout,
		equipped_aggregator,
		equipped_state,
	)
	var panel = panel_fixture["panel"]
	panel.open_panel()
	assert_true(panel.select_inventory_item("ui-next-battle"), "active-battle candidate is selected")
	assert_true(panel.equip_selected(), "active-battle UI request updates only Loadout")
	assert_equal(equipped_session.get_current_combat_state(), battle_a_snapshot, "UI equip leaves current CombatState byte-for-byte unchanged")
	assert_equal(equipped_session.get_state()["last_battle_seed"], battle_a_seed, "UI equip leaves current battle seed unchanged")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "active-battle UI confirms next-encounter effect")

	_finish_battle(equipped_session, "UI-equipped Battle A")
	_finish_battle(control_session, "control Battle A")
	assert_equal(
		equipped_session.get_state()["last_combat_result"],
		control_session.get_state()["last_combat_result"],
		"UI equip cannot change the active battle result"
	)
	_start_next_encounter(equipped_session, "UI-equipped Battle B")
	_start_next_encounter(control_session, "control Battle B")
	panel.refresh_view()
	assert_equal(panel.get_operation_hint(), "", "Battle B start clears the next-encounter operation hint")
	var equipped_b: Dictionary = equipped_session.get_current_combat_state()
	var control_b: Dictionary = control_session.get_current_combat_state()
	assert_true(
		float(equipped_b["player"]["atk"]) > float(control_b["player"]["atk"]),
		"next encounter snapshots the UI-equipped weapon"
	)
	var expected: Dictionary = StatCalculatorScript.calculate(
		equipped_character,
		_configs["core_stats"],
		_configs["professions"],
		equipped_aggregator.aggregate(equipped_loadout)
	)
	assert_approx(
		float(equipped_b["player"]["atk"]),
		float(expected["atk"]),
		"next encounter uses the formal equipment aggregation path"
	)
	_free_node(panel)


func _test_rarity_colors_and_manual_salvage_ui() -> void:
	var fixture := _new_panel_fixture(DisplaySession.new())
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var wallet = fixture["wallet"]
	var counting_salvage = CountingSalvageService.new(fixture["salvage_service"])
	panel.set("_salvage_service", counting_salvage)
	var items := [
		_quality_item("ui-common-salvage", EquipmentRarityScript.COMMON, 1.0),
		_quality_item("ui-rare-salvage", EquipmentRarityScript.RARE, 2.0),
		_quality_item("ui-rare-direct", EquipmentRarityScript.RARE, 2.5),
		_quality_item("ui-epic-salvage", EquipmentRarityScript.EPIC, 3.0),
		_quality_item("ui-legendary-salvage", EquipmentRarityScript.LEGENDARY, 4.0),
		_quality_item("ui-legendary-direct", EquipmentRarityScript.LEGENDARY, 4.5),
	]
	assert_true(inventory.add_items(items), "four rarity UI fixtures enter Inventory")
	assert_true(inventory.add_item(_quality_item("ui-equipped-rare", EquipmentRarityScript.RARE, 5.0)), "Loadout color fixture enters Inventory")
	assert_true(fixture["manager"].equip("ui-equipped-rare"), "Loadout color fixture equips through EquipmentManager")
	panel.open_panel()
	var inventory_list := panel.get_node("%InventoryList") as ItemList
	for rarity in EquipmentRarityScript.all_values():
		var quality: Dictionary = _equipment_repository.get_quality(rarity)
		var expected_color := Color.from_string(String(quality["display_color"]), Color.WHITE)
		var found := false
		for item_index in range(inventory_list.item_count):
			var item = inventory.get_item(String(inventory_list.get_item_metadata(item_index)))
			if item != null and int(item.rarity) == rarity:
				found = true
				assert_contains(
					inventory_list.get_item_text(item_index),
					"[%s]" % String(quality["display_name_zh"]),
					"rarity identity keeps its textual label",
				)
				assert_equal(
					inventory_list.get_item_custom_fg_color(item_index),
					expected_color,
					"Inventory name color comes from Repository display_color",
				)
				break
		assert_true(found, "formal rarity appears in Inventory UI")
	var loadout_list := panel.get_node("%LoadoutList") as ItemList
	var weapon_index := int(panel.get("_loadout_render_index_by_slot")[EquipmentSlotScript.WEAPON])
	assert_contains(loadout_list.get_item_text(weapon_index), "[稀有]", "Loadout identity keeps textual rarity")
	assert_equal(
		loadout_list.get_item_custom_fg_color(weapon_index),
		Color.from_string("#4DA3FF", Color.WHITE),
		"Loadout equipment identity reads Repository rarity color",
	)
	assert_true(panel.select_inventory_item("ui-epic-salvage"), "Epic detail selects")
	assert_contains(panel.get_detail_text(), "#B56CFF", "detail identity embeds data-driven Epic display_color")
	assert_contains(panel.get_detail_text(), "[史诗]", "detail keeps Epic text identity")
	assert_false(panel.get_comparison_text().contains("[color"), "rarity color never enters comparison delta text")
	assert_contains(panel.get_salvage_preview_text(), "装备精华 × 12", "manual preview reads formal Epic yield")
	assert_contains(
		(panel.get_node("%SalvageOneButton") as Button).text,
		"+12 精华",
		"manual salvage yield is compactly included in the action button",
	)

	assert_true(panel.select_inventory_item("ui-common-salvage"), "Common salvage selects")
	assert_true(panel.salvage_selected(), "Common single salvage needs no confirmation")
	assert_equal(counting_salvage.one_calls, 1, "single UI calls salvage_one exactly once")
	assert_equal(counting_salvage.batch_calls, 0, "single UI does not call salvage_batch")
	assert_false(inventory.has_item("ui-common-salvage"), "single salvage removes only selected Common")
	assert_equal(wallet.get_material("equipment_essence"), 1, "single Common salvage grants formal yield")
	assert_true(panel.select_inventory_item("ui-rare-direct"), "Rare single salvage selects")
	assert_true(panel.salvage_selected(), "Rare single salvage needs no high-quality confirmation")
	assert_false(panel.has_pending_salvage_confirmation(), "Rare single salvage creates no confirmation")
	assert_equal(wallet.get_material("equipment_essence"), 4, "single Rare grants formal +3")

	assert_true(panel.select_inventory_item("ui-epic-salvage"), "Epic salvage selects")
	var inventory_before_cancel: Array = inventory.get_items()
	var wallet_before_cancel: Dictionary = wallet.to_dictionary()
	assert_true(panel.salvage_selected(), "Epic salvage opens confirmation instead of rejecting domain request")
	assert_true(panel.has_pending_salvage_confirmation(), "Epic single salvage requires UI confirmation")
	assert_contains(panel.get_salvage_confirmation_identity_text(), "[史诗] 武器", "high-quality confirmation keeps a stable plain-text identity")
	assert_contains(panel.get_salvage_confirmation_identity_text(), "分解后无法恢复", "single confirmation warning shares the dialog body")
	assert_false(panel.get_salvage_confirmation_identity_text().contains("[color"), "confirmation body does not depend on RichText positioning")
	panel.cancel_pending_salvage()
	assert_equal(inventory.get_items(), inventory_before_cancel, "cancelled Epic confirmation preserves Inventory")
	assert_equal(wallet.to_dictionary(), wallet_before_cancel, "cancelled Epic confirmation preserves Wallet")
	assert_true(panel.salvage_selected(), "Epic confirmation can be requested again")
	assert_true(panel.confirm_pending_salvage(), "confirmed Epic routes through salvage_one")
	assert_equal(wallet.get_material("equipment_essence"), 16, "confirmed Epic grants formal +12")
	assert_true(panel.select_inventory_item("ui-legendary-direct"), "Legendary single salvage selects")
	assert_true(panel.salvage_selected(), "Legendary single salvage opens confirmation")
	assert_true(panel.has_pending_salvage_confirmation(), "Legendary single requires UI confirmation")
	assert_contains(panel.get_salvage_confirmation_identity_text(), "[传奇] 武器", "Legendary confirmation uses a stable plain-text identity")
	assert_true(panel.confirm_pending_salvage(), "confirmed Legendary routes through salvage_one")
	assert_equal(wallet.get_material("equipment_essence"), 66, "confirmed Legendary grants formal +50")

	assert_true(
		panel.set_batch_salvage_selection(["ui-rare-salvage", "ui-legendary-salvage"]),
		"batch UI accepts stable Inventory instance IDs",
	)
	var batch_inventory_before: Array = inventory.get_items()
	var batch_wallet_before: Dictionary = wallet.to_dictionary()
	assert_true(panel.salvage_batch_selected(), "Rare plus Legendary batch opens one whole-batch confirmation")
	assert_true(panel.has_pending_salvage_confirmation(), "Legendary in batch requires confirmation")
	assert_contains(panel.get_salvage_confirmation_identity_text(), "以下高品质装备将被分解", "batch confirmation identifies its high-quality list")
	assert_contains(panel.get_salvage_confirmation_identity_text(), "[传奇] 武器", "batch confirmation includes the high-quality equipment identity")
	assert_contains(panel.get_salvage_confirmation_identity_text(), "分解后无法恢复", "batch warning remains in the same flow layout")
	panel.cancel_pending_salvage()
	assert_equal(inventory.get_items(), batch_inventory_before, "cancelled batch confirmation preserves ordered Inventory")
	assert_equal(wallet.to_dictionary(), batch_wallet_before, "cancelled batch confirmation preserves Wallet")
	assert_true(panel.salvage_batch_selected(), "batch confirmation can be requested again")
	assert_true(panel.confirm_pending_salvage(), "confirmed batch routes through salvage_batch")
	assert_equal(counting_salvage.batch_calls, 1, "batch UI calls salvage_batch exactly once")
	assert_equal(wallet.get_material("equipment_essence"), 119, "Rare + Legendary batch grants exact +3 +50")
	assert_true(inventory.is_empty(), "confirmed manual salvage leaves no unrelated fixture behind")
	assert_contains(panel.get_operation_hint(), "分解成功：2 件", "manual batch success has Chinese count feedback")
	_free_node(panel)

	var rejection_fixture := _new_panel_fixture(DisplaySession.new())
	var rejection_panel = rejection_fixture["panel"]
	assert_true(rejection_fixture["inventory"].add_item(_quality_item("ui-rejection", EquipmentRarityScript.COMMON, 1.0)), "rejection UI fixture enters Inventory")
	rejection_panel.set(
		"_salvage_service",
		FixedSalvageService.new(
			EquipmentSalvageResultScript.new(
				EquipmentSalvageResultScript.STATUS_GAMEPLAY_REJECTION,
				"not_owned",
			)
		),
	)
	rejection_panel.open_panel()
	assert_true(rejection_panel.select_inventory_item("ui-rejection"), "rejection UI fixture selects")
	assert_false(rejection_panel.salvage_selected(), "salvage gameplay rejection is not reported as success")
	assert_contains(rejection_panel.get_operation_hint(), "不属于当前背包", "gameplay rejection receives Chinese feedback")
	assert_true(rejection_fixture["inventory"].has_item("ui-rejection"), "gameplay rejection preserves item")
	rejection_panel.set(
		"_salvage_service",
		FixedSalvageService.new(
			EquipmentSalvageResultScript.new(
				EquipmentSalvageResultScript.STATUS_TECHNICAL_FAILURE,
				"final_state_mismatch",
				"transaction",
				"Injected diagnostic",
			)
		),
	)
	assert_false(rejection_panel.salvage_selected(), "salvage technical failure is not reported as success")
	assert_contains(rejection_panel.get_last_error(), "技术故障", "technical failure receives player-facing Chinese context")
	assert_contains(rejection_panel.get_last_error(), "Injected diagnostic", "technical feedback retains diagnostic detail")
	_free_node(rejection_panel)


func _test_batch_salvage_uses_formal_multi_selected_signal() -> void:
	var fixture := _new_panel_fixture(DisplaySession.new())
	var panel = fixture["panel"]
	var inventory = fixture["inventory"]
	var counting_salvage = CountingSalvageService.new(fixture["salvage_service"])
	panel.set("_salvage_service", counting_salvage)
	assert_true(
		inventory.add_items(
			[
				_quality_item("signal-common", EquipmentRarityScript.COMMON, 1.0),
				_quality_item("signal-rare", EquipmentRarityScript.RARE, 2.0),
			]
		),
		"formal multi-selected fixture enters Inventory",
	)
	panel.open_panel()
	var inventory_list := panel.get_node("%InventoryList") as ItemList
	var batch_toggle := panel.get_node("%BatchSalvageModeToggle") as CheckButton
	var batch_button := panel.get_node("%BatchSalvageButton") as Button
	batch_toggle.set_pressed_no_signal(true)
	batch_toggle.emit_signal("toggled", true)
	assert_equal(
		inventory_list.select_mode,
		ItemList.SELECT_MULTI,
		"batch toggle switches the formal ItemList to SELECT_MULTI",
	)
	_emit_inventory_multi_selected(panel, "signal-common", true)
	_emit_inventory_multi_selected(panel, "signal-rare", true)
	_assert_batch_selection_matches_control(
		panel,
		inventory_list,
		["signal-common", "signal-rare"],
		"two formal multi_selected additions",
	)
	assert_false(batch_button.disabled, "two valid formal selections enable batch salvage")

	_emit_inventory_multi_selected(panel, "signal-rare", false)
	_assert_batch_selection_matches_control(
		panel,
		inventory_list,
		["signal-common"],
		"formal multi_selected deselection removes the stale id",
	)
	assert_false(batch_button.disabled, "one remaining valid selection keeps batch enabled")
	_emit_inventory_multi_selected(panel, "signal-common", false)
	_assert_batch_selection_matches_control(
		panel,
		inventory_list,
		[],
		"all formal selections removed",
	)
	assert_true(batch_button.disabled, "zero formal selections disable batch salvage")

	_emit_inventory_multi_selected(panel, "signal-common", true)
	_emit_inventory_multi_selected(panel, "signal-rare", true)
	_emit_inventory_multi_selected(panel, "signal-rare", false)
	batch_button.emit_signal("pressed")
	assert_equal(counting_salvage.batch_calls, 1, "Common formal selection calls salvage_batch once")
	assert_equal(
		counting_salvage.batch_requests[0],
		["signal-common"],
		"deselected equipment never enters the final salvage_batch request",
	)
	assert_false(inventory.has_item("signal-common"), "selected Common is salvaged")
	assert_true(inventory.has_item("signal-rare"), "deselected Rare remains in Inventory")

	batch_toggle.set_pressed_no_signal(false)
	batch_toggle.emit_signal("toggled", false)
	assert_equal(
		inventory_list.select_mode,
		ItemList.SELECT_SINGLE,
		"leaving batch mode restores SELECT_SINGLE",
	)
	assert_true((panel.get("_batch_selected_ids") as Array).is_empty(), "leaving batch mode clears batch ids")
	var rare_index := _inventory_index_for_id(inventory_list, "signal-rare")
	inventory_list.select(rare_index)
	inventory_list.emit_signal("item_selected", rare_index)
	assert_equal(panel.get_selected_instance_id(), "signal-rare", "single selection still uses item_selected after batch mode")
	assert_true(panel.equip_selected(), "Equip behavior remains available after leaving batch mode")
	_free_node(panel)

	var refresh_fixture := _new_panel_fixture(DisplaySession.new())
	var refresh_panel = refresh_fixture["panel"]
	var refresh_inventory = refresh_fixture["inventory"]
	assert_true(
		refresh_inventory.add_items(
			[
				_quality_item("refresh-common", EquipmentRarityScript.COMMON, 1.0),
				_quality_item("refresh-rare", EquipmentRarityScript.RARE, 2.0),
			]
		),
		"refresh filtering fixture enters Inventory",
	)
	refresh_panel.open_panel()
	(refresh_panel.get_node("%BatchSalvageModeToggle") as CheckButton).emit_signal(
		"toggled", true
	)
	_emit_inventory_multi_selected(refresh_panel, "refresh-common", true)
	_emit_inventory_multi_selected(refresh_panel, "refresh-rare", true)
	assert_true(
		refresh_fixture["manager"].equip("refresh-rare"),
		"formal Equip removes a selected target from Inventory",
	)
	refresh_panel.refresh_view()
	_assert_batch_selection_matches_control(
		refresh_panel,
		refresh_panel.get_node("%InventoryList") as ItemList,
		["refresh-common"],
		"formal Inventory refresh filters a disappeared target",
	)
	assert_false(
		(refresh_panel.get_node("%BatchSalvageButton") as Button).disabled,
		"one surviving selection remains actionable after refresh",
	)
	_free_node(refresh_panel)

	var ordinary_fixture := _new_panel_fixture(DisplaySession.new())
	var ordinary_panel = ordinary_fixture["panel"]
	var ordinary_inventory = ordinary_fixture["inventory"]
	var ordinary_counting = CountingSalvageService.new(
		ordinary_fixture["salvage_service"]
	)
	ordinary_panel.set("_salvage_service", ordinary_counting)
	assert_true(
		ordinary_inventory.add_items(
			[
				_quality_item("ordinary-common", EquipmentRarityScript.COMMON, 1.0),
				_quality_item("ordinary-rare", EquipmentRarityScript.RARE, 2.0),
			]
		),
		"Common and Rare formal batch fixture enters Inventory",
	)
	ordinary_panel.open_panel()
	(ordinary_panel.get_node("%BatchSalvageModeToggle") as CheckButton).emit_signal(
		"toggled", true
	)
	_emit_inventory_multi_selected(ordinary_panel, "ordinary-common", true)
	_emit_inventory_multi_selected(ordinary_panel, "ordinary-rare", true)
	(ordinary_panel.get_node("%BatchSalvageButton") as Button).emit_signal("pressed")
	assert_false(ordinary_panel.has_pending_salvage_confirmation(), "Common and Rare batch needs no high-quality confirmation")
	assert_equal(ordinary_counting.batch_calls, 1, "Common and Rare formal batch calls salvage_batch exactly once")
	_free_node(ordinary_panel)

	var high_fixture := _new_panel_fixture(DisplaySession.new())
	var high_panel = high_fixture["panel"]
	var high_inventory = high_fixture["inventory"]
	var high_wallet = high_fixture["wallet"]
	var high_counting = CountingSalvageService.new(high_fixture["salvage_service"])
	high_panel.set("_salvage_service", high_counting)
	assert_true(
		high_inventory.add_items(
			[
				_quality_item("signal-epic", EquipmentRarityScript.EPIC, 3.0),
				_quality_item("signal-legendary", EquipmentRarityScript.LEGENDARY, 4.0),
			]
		),
		"Epic and Legendary formal batch fixture enters Inventory",
	)
	high_panel.open_panel()
	(high_panel.get_node("%BatchSalvageModeToggle") as CheckButton).emit_signal(
		"toggled", true
	)
	_emit_inventory_multi_selected(high_panel, "signal-epic", true)
	_emit_inventory_multi_selected(high_panel, "signal-legendary", true)
	var inventory_before_cancel: Array = high_inventory.get_items()
	var wallet_before_cancel: Dictionary = high_wallet.to_dictionary()
	(high_panel.get_node("%BatchSalvageButton") as Button).emit_signal("pressed")
	assert_true(high_panel.has_pending_salvage_confirmation(), "Epic and Legendary formal batch opens confirmation")
	assert_equal(high_counting.batch_calls, 0, "high-quality formal batch does not mutate before confirmation")
	high_panel.cancel_pending_salvage()
	assert_equal(high_inventory.get_items(), inventory_before_cancel, "cancel confirmation preserves exact Inventory")
	assert_equal(high_wallet.to_dictionary(), wallet_before_cancel, "cancel confirmation preserves exact Wallet")
	assert_equal(high_counting.batch_calls, 0, "cancel confirmation causes zero salvage mutation")
	(high_panel.get_node("%BatchSalvageButton") as Button).emit_signal("pressed")
	assert_true(high_panel.confirm_pending_salvage(), "confirmed high-quality formal batch commits")
	assert_equal(high_counting.batch_calls, 1, "confirmed Epic and Legendary batch calls salvage_batch exactly once")
	_free_node(high_panel)


func _test_slot_enhancement_and_auto_salvage_ui() -> void:
	var session = DisplaySession.new()
	var fixture := _new_panel_fixture(session)
	var panel = fixture["panel"]
	var character = fixture["character"]
	var wallet = fixture["wallet"]
	var state = fixture["slot_enhancement_state"]
	var service = fixture["slot_enhancement_service"]
	character.global_layer = 10
	assert_true(
		wallet.apply_delta(
			{"gold": 1000000, "materials": {"equipment_essence": 100000}}
		),
		"enhancement UI fixture funds formal Wallet",
	)
	panel.open_panel()
	assert_equal((panel.get_node("%LoadoutList") as ItemList).item_count, 8, "all eight enhancement slot entries render")
	for item_index in range(8):
		assert_contains(
			(panel.get_node("%LoadoutList") as ItemList).get_item_text(item_index),
			"+0",
			"every formal slot row displays its current enhancement level",
		)
	assert_true(panel.select_loadout_slot(EquipmentSlotScript.WEAPON), "empty weapon slot selects as enhancement target")
	var evaluation: Dictionary = service.evaluate(EquipmentSlotScript.WEAPON).to_dictionary()
	assert_contains(panel.get_enhancement_text(), "当前 +0", "empty slot shows formal current level")
	assert_contains(panel.get_enhancement_text(), "×%.3f" % float(evaluation["current_multiplier"]), "UI multiplier matches Evaluation")
	assert_contains(panel.get_enhancement_text(), "金币 %d" % int(evaluation["gold_cost"]), "UI Gold cost matches Evaluation")
	assert_contains(panel.get_enhancement_text(), "装备精华 %d" % int(evaluation["equipment_essence_cost"]), "UI Essence cost matches Evaluation")
	var wallet_before: Dictionary = wallet.to_dictionary()
	assert_true(panel.enhance_selected_slot(), "empty slot enhancement calls formal service")
	assert_equal(state.get_level(EquipmentSlotScript.WEAPON), 1, "formal SlotEnhancementState advances")
	assert_equal(wallet.get_gold(), int(wallet_before["gold"]) - int(evaluation["gold_cost"]), "formal service spends exact Gold")
	assert_equal(wallet.get_material("equipment_essence"), int(wallet_before["materials"]["equipment_essence"]) - int(evaluation["equipment_essence_cost"]), "formal service spends exact Essence")

	session.state["phase"] = "battle"
	assert_true(panel.select_loadout_slot(EquipmentSlotScript.HELMET), "second empty slot selects during active battle")
	assert_true(panel.enhance_selected_slot(), "active battle allows long-lived slot enhancement")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "active-battle enhancement clearly defers combat effect")

	var historical = _quality_item("ui-historical-common", EquipmentRarityScript.COMMON, 1.0)
	assert_true(fixture["inventory"].add_item(historical), "historical Common enters before toggle")
	character.global_layer = 1
	panel.refresh_view()
	assert_true((panel.get_node("%SafeCommonAutoSalvageToggle") as CheckButton).disabled, "locked auto salvage toggle cannot open")
	assert_true((panel.get_node("%AutoSalvageUnlockLabel") as Label).visible, "locked UI shows its concise requirement")
	assert_contains((panel.get_node("%AutoSalvageUnlockLabel") as Label).text, "炼体境", "locked UI requirement comes from formal resolver data")
	assert_false(panel.request_safe_common_enabled(true), "locked setting request is gameplay rejection")
	assert_false(fixture["auto_salvage_settings"].is_safe_common_enabled(), "locked setting leaves Settings unchanged")
	character.global_layer = 10
	panel.refresh_view()
	assert_true(panel.request_safe_common_enabled(true), "炼体一层 enables setting through formal gateway")
	assert_true(fixture["auto_salvage_settings"].is_safe_common_enabled(), "gateway updates formal Settings")
	assert_true(fixture["inventory"].has_item("ui-historical-common"), "enabling toggle never scans historical Inventory")
	assert_false((panel.get_node("%AutoSalvageUnlockLabel") as Label).visible, "unlocked auto salvage needs no permanent status text")
	var feedback_source = AutoFeedbackSource.new()
	panel.set("_auto_salvage_feedback_source", feedback_source)
	feedback_source.feedback = {
		"entries": [
			{"decision": "salvaged", "item_retained": false},
			{"decision": "salvaged", "item_retained": false},
		],
		"total_essence": 2,
	}
	panel.refresh_view()
	assert_contains(panel.get_auto_salvage_feedback_text(), "自动分解 2 件", "latest auto salvage success count is visible")
	assert_contains(panel.get_auto_salvage_feedback_text(), "装备精华 × 2", "latest auto salvage Essence is visible")
	feedback_source.feedback = {
		"entries": [
			{"decision": "salvage_failed", "item_retained": true},
		],
		"total_essence": 0,
		"technical_failure": true,
	}
	panel.refresh_view()
	assert_equal(panel.get_auto_salvage_feedback_text(), "", "zero actual auto salvage produces no empty-state feedback")
	assert_equal((panel.get_node("%EquipmentFeedbackLabel") as Label).text, "", "zero auto salvage leaves the shared Header feedback empty")

	var cap_snapshot: Dictionary = state.levels_snapshot()
	cap_snapshot["weapon"] = 50
	assert_true(state._restore_levels(cap_snapshot), "cap UI fixture uses controlled formal state restore")
	assert_true(panel.select_loadout_slot(EquipmentSlotScript.WEAPON), "capped slot reselects")
	assert_contains(panel.get_enhancement_text(), "上限", "cap UI is explicit")
	assert_true((panel.get_node("%EnhanceButton") as Button).disabled, "cap disables enhance action")
	_free_node(panel)

	var blockers_fixture := _new_panel_fixture(DisplaySession.new())
	var blockers_panel = blockers_fixture["panel"]
	blockers_panel.open_panel()
	assert_true(blockers_panel.select_loadout_slot(EquipmentSlotScript.RING), "locked empty slot selects")
	assert_contains(blockers_panel.get_enhancement_text(), "未解锁", "slot enhancement locked state is explicit")
	assert_true((blockers_panel.get_node("%EnhanceButton") as Button).disabled, "locked enhancement action is disabled")
	blockers_fixture["character"].global_layer = 10
	blockers_panel.refresh_view()
	assert_contains(blockers_panel.get_enhancement_text(), "金币 100（现有 0，不足）", "insufficient Gold state follows Evaluation")
	assert_contains(blockers_panel.get_enhancement_text(), "装备精华 2（现有 0，不足）", "insufficient Essence state follows Evaluation")
	assert_true((blockers_panel.get_node("%EnhanceButton") as Button).disabled, "insufficient resources disable enhancement")
	_free_node(blockers_panel)


func _new_panel_fixture(
	session,
	character = null,
	inventory = null,
	loadout = null,
	aggregator = null,
	slot_enhancement_state = null
) -> Dictionary:
	if character == null:
		character = CharacterStateScript.create_default(
			_configs["core_stats"],
			_configs["progression"],
			_configs["equipment_slots"],
			"warrior"
		)
	if inventory == null:
		inventory = EquipmentInventoryScript.new()
	if loadout == null:
		loadout = EquipmentLoadoutScript.new()
	if slot_enhancement_state == null:
		slot_enhancement_state = SlotEnhancementStateScript.new(
			_configs["equipment_slots"]
		)
	if aggregator == null:
		aggregator = EquipmentStatAggregatorScript.new(
			_equipment_repository,
			_affix_repository,
			slot_enhancement_state,
		)
	var manager = EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": _equipment_repository,
		}
	)
	var wallet = ResourceWalletScript.new(_configs["resources"])
	var feature_resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	var salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"wallet": wallet,
			"equipment_repository": _equipment_repository,
		}
	)
	var enhancement_service = SlotEnhancementServiceScript.new(
		{
			"equipment_repository": _equipment_repository,
			"feature_unlock_resolver": feature_resolver,
			"character_state": character,
			"slot_enhancement_state": slot_enhancement_state,
			"wallet": wallet,
		}
	)
	var auto_settings = AutoSalvageSettingsScript.new()
	var auto_policy = SafeCommonAutoSalvagePolicyScript.new(_equipment_repository)
	var auto_service = AutoSalvageServiceScript.new(
		{
			"settings": auto_settings,
			"feature_unlock_resolver": feature_resolver,
			"character_state": character,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": _equipment_repository,
			"policy": auto_policy,
			"salvage_service": salvage_service,
		}
	)
	var comparison_service = EquipmentComparisonServiceScript.new(
		{
			"character_state": character,
			"equipment_loadout": loadout,
			"equipment_repository": _equipment_repository,
			"affix_repository": _affix_repository,
			"equipment_stat_aggregator": aggregator,
			"slot_enhancement_state": slot_enhancement_state,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_math": CombatMathScript.new(_configs["core_stats"]),
		}
	)
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var evaluation_service = EquipmentEvaluationServiceScript.new(
		{
			"character_state": character,
			"equipment_comparison_service": comparison_service,
			"combat_math": combat_math,
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"equipment_evaluation": _configs["equipment_evaluation"],
		}
	)
	var recommendation_classifier = EquipmentRecommendationClassifierScript.new(
		_configs["equipment_evaluation"]
	)
	var panel_scene: PackedScene = load(PANEL_SCENE_PATH)
	var panel = panel_scene.instantiate()
	assert_true(
		panel.configure(
			{
				"inventory": inventory,
				"loadout": loadout,
				"equipment_manager": manager,
				"equipment_repository": _equipment_repository,
				"affix_repository": _affix_repository,
				"comparison_service": comparison_service,
				"evaluation_service": evaluation_service,
				"recommendation_classifier": recommendation_classifier,
				"session_controller": session,
				"salvage_service": salvage_service,
				"slot_enhancement_service": enhancement_service,
				"slot_enhancement_state": slot_enhancement_state,
				"resource_wallet": wallet,
				"auto_salvage_settings": auto_settings,
				"auto_salvage_service": auto_service,
				"feature_unlock_resolver": feature_resolver,
				"character_state": character,
			}
		),
		"equipment panel fixture configures before Ready"
	)
	_add_node(panel)
	assert_true(panel.is_configured(), "equipment panel fixture initializes")
	return {
		"panel": panel,
		"inventory": inventory,
		"loadout": loadout,
		"manager": manager,
		"comparison_service": comparison_service,
		"evaluation_service": evaluation_service,
		"recommendation_classifier": recommendation_classifier,
		"slot_enhancement_state": slot_enhancement_state,
		"slot_enhancement_service": enhancement_service,
		"salvage_service": salvage_service,
		"wallet": wallet,
		"character": character,
		"auto_salvage_settings": auto_settings,
	}


func _new_session(
	character,
	loadout,
	aggregator,
	seed_values: Array,
	slot_enhancement_state
):
	return BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"session_rng": ScriptedSeedRNGScript.new(seed_values),
			"reward_settlement_service": RewardRuntimeFactoryScript.create_settlement_service(
				_configs
			),
			"equipment_loadout": loadout,
			"equipment_stat_aggregator": aggregator,
			"slot_enhancement_state": slot_enhancement_state,
		}
	)


func _new_safe_character():
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior"
	)
	character.foundation_hp = 100000.0
	character.foundation_atk = 10.0
	character.foundation_def = 100000.0
	return character


func _common_item(instance_id: String, template_id: String, main_stats: Dictionary):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		EquipmentRarityScript.COMMON,
		main_stats,
		[]
	)


func _rare_item(instance_id: String, affix_id: String):
	var definition: Dictionary = _affix_repository.get_affix(affix_id)
	var value_range: Dictionary = _affix_repository.get_value_range(affix_id, "t1")
	var affixes: Array[Dictionary] = [
		{
			"affix_id": affix_id,
			"tier_id": "t1",
			"value_kind": String(definition["value_kind"]),
			"value": float(value_range["minimum"]),
		}
	]
	return EquipmentInstanceScript.new(
		instance_id,
		"weapon",
		1,
		EquipmentRarityScript.RARE,
		{},
		affixes
	)


func _quality_item(instance_id: String, rarity: int, value: float):
	return EquipmentInstanceScript.new(
		instance_id,
		"weapon",
		1,
		rarity,
		{"hp": value, "atk": value, "def": value},
		[],
	)


func _emit_inventory_multi_selected(
	panel, instance_id: String, selected: bool
) -> void:
	var inventory_list := panel.get_node("%InventoryList") as ItemList
	var item_index := _inventory_index_for_id(inventory_list, instance_id)
	assert_true(item_index >= 0, "formal ItemList contains '%s'" % instance_id)
	if item_index < 0:
		return
	if selected:
		inventory_list.select(item_index, false)
	else:
		inventory_list.deselect(item_index)
	inventory_list.emit_signal("multi_selected", item_index, selected)


func _assert_batch_selection_matches_control(
	panel, inventory_list: ItemList, expected_ids: Array, label: String
) -> void:
	var control_ids: Array[String] = []
	for item_index in inventory_list.get_selected_items():
		control_ids.append(String(inventory_list.get_item_metadata(item_index)))
	var batch_ids: Array = (panel.get("_batch_selected_ids") as Array).duplicate()
	var sorted_expected: Array = expected_ids.duplicate()
	control_ids.sort()
	batch_ids.sort()
	sorted_expected.sort()
	assert_equal(control_ids, sorted_expected, "%s keeps the ItemList selection exact" % label)
	assert_equal(batch_ids, sorted_expected, "%s keeps _batch_selected_ids exact" % label)


func _inventory_index_for_id(inventory_list: ItemList, instance_id: String) -> int:
	for item_index in range(inventory_list.item_count):
		if String(inventory_list.get_item_metadata(item_index)) == instance_id:
			return item_index
	return -1


func _finish_battle(controller, label: String) -> void:
	var steps := 0
	while String(controller.get_state()["phase"]) == "battle" and steps < 10000:
		controller.advance(0.02)
		steps += 1
	assert_true(steps < 10000, "%s finishes within guard" % label)
	assert_equal(controller.get_state()["phase"], "intermission", "%s ends in victory" % label)


func _start_next_encounter(controller, label: String) -> void:
	controller.advance(
		float(controller.get_state()["phase_time_remaining"]) + 0.001
	)
	assert_equal(controller.get_state()["phase"], "battle", "%s starts at encounter boundary" % label)


func _instance_ids(items: Array) -> Array[String]:
	var result: Array[String] = []
	for item in items:
		result.append(String(item.instance_id))
	return result


func _line_starting_with(text: String, prefix: String) -> String:
	for line in text.split("\n"):
		if String(line).begins_with(prefix):
			return String(line)
	return ""


func _add_node(node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(node)
	if node.has_method("set_process"):
		node.set_process(false)


func _free_node(node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _cleanup_persistence_paths(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		for candidate in [path, path + ".replace_old"]:
			if FileAccess.file_exists(candidate):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
