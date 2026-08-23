extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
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
	]:
		_configs[config_id] = balance.get_config(config_id)
	_equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	_affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	assert_true(_equipment_repository.is_valid(), "equipment UI Repository initializes")
	assert_true(_affix_repository.is_valid(), "equipment UI Affix Repository initializes")
	_test_overlay_structure_and_main_entry_do_not_pause()
	_test_empty_state_newest_first_and_selection_stability()
	_test_noop_refresh_preserves_render_state()
	_test_details_render_every_ordinary_affix()
	_test_core_stat_comparison_shows_current_preview_and_delta()
	_test_equip_swap_and_unequip_use_domain_ownership()
	_test_next_encounter_hint_tracks_battle_serial()
	_test_active_battle_equip_only_changes_next_encounter()


func _test_overlay_structure_and_main_entry_do_not_pause() -> void:
	var main_scene: PackedScene = load(MAIN_SCENE_PATH)
	var main = main_scene.instantiate()
	_add_node(main)
	assert_true(main.is_runtime_ready(), "formal Main UI initializes headlessly")
	var panel = main.get("_equipment_panel")
	assert_true(panel is PanelContainer, "equipment UI is an independent overlay PanelContainer")
	assert_true(panel.get_parent() == main, "equipment overlay is attached directly to Main")
	assert_true(panel.get_node("%InventoryList") is ItemList, "overlay has an Inventory column")
	assert_true(panel.get_node("%EquipmentDetailText") is RichTextLabel, "overlay has a detail/comparison column")
	assert_true(panel.get_node("%LoadoutList") is ItemList, "overlay has a Loadout column")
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
	assert_equal(modal_body.custom_minimum_size, Vector2(1040, 600), "equipment body uses the playtest target size")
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
			_common_item("main-ui-weapon", "weapon", {"atk": 25.0})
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
	_free_node(main)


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
	assert_true((panel.get_node("%ActiveBattleHint") as Label).visible, "battle hint refreshes without a list rebuild")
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
	assert_true(loadout.get_item(EquipmentSlotScript.WEAPON) == old_item, "old weapon enters Loadout")
	assert_false(inventory.has_item("ui-swap-old"), "equipped item leaves Inventory ownership")
	assert_true(panel.select_inventory_item("ui-swap-new"), "replacement weapon is selected")
	assert_true(panel.equip_selected(), "UI swaps through EquipmentManager")
	assert_true(loadout.get_item(EquipmentSlotScript.WEAPON) == new_item, "replacement enters Loadout atomically")
	assert_true(inventory.has_item("ui-swap-old"), "replaced item returns to Inventory")
	assert_false(inventory.has_item("ui-swap-new"), "replacement has only Loadout ownership")
	assert_true(panel.select_loadout_slot(EquipmentSlotScript.WEAPON), "equipped slot can be selected")
	assert_true(panel.unequip_selected(), "UI unequips through EquipmentManager")
	assert_true(loadout.is_empty(), "unequip clears the Loadout slot")
	assert_true(inventory.has_item("ui-swap-new"), "unequipped item returns to Inventory")
	assert_equal(inventory.get_count(), 2, "equip/swap/unequip preserves total ownership")

	session.state["phase"] = "battle"
	assert_true(panel.select_inventory_item("ui-swap-new"), "battle-time item can be selected")
	assert_true(panel.equip_selected(), "normal/elite battle permits Loadout configuration")
	assert_contains(panel.get_operation_hint(), "下一场战斗", "battle-time operation makes snapshot timing explicit")
	assert_true((panel.get_node("%ActiveBattleHint") as Label).visible, "active battle notice is visible")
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
	assert_true((panel.get_node("%ActiveBattleHint") as Label).visible, "general active-battle rule remains visible")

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
				"session_controller": session,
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
		"slot_enhancement_state": slot_enhancement_state,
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
