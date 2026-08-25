extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CollectionStateScript = preload("res://scripts/collection/collection_state.gd")
const CombatLogFormatterScript = preload(
	"res://scripts/ui/combat_log_formatter.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload(
	"res://scripts/equipment/equipment_loadout.gd"
)
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const LootInventoryCollectorScript = preload("res://scripts/loot/loot_inventory_collector.gd")
const EquipmentSalvageServiceScript = preload("res://scripts/equipment/equipment_salvage_service.gd")
const AutoSalvageSettingsScript = preload("res://scripts/equipment/auto_salvage_settings.gd")
const AutoSalvageServiceScript = preload("res://scripts/equipment/auto_salvage_service.gd")
const AutoSalvageResultScript = preload("res://scripts/equipment/auto_salvage_result.gd")
const FeatureUnlockResolverScript = preload("res://scripts/cultivation/feature_unlock_resolver.gd")
const SafeCommonAutoSalvagePolicyScript = preload("res://scripts/equipment/safe_common_auto_salvage_policy.gd")
const SlotEnhancementStateScript = preload("res://scripts/equipment/slot_enhancement_state.gd")
const SlotEnhancementServiceScript = preload("res://scripts/equipment/slot_enhancement_service.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)

const DEBUG_PANEL_SCENE_PATH := "res://scenes/ui/debug_panel.tscn"
const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"

var _configs: Dictionary = {}
var _debug_panel_scene: PackedScene
var _main_scene: PackedScene


class FakeLiveSession:
	extends RefCounted

	var character_state
	var state: Dictionary = {
		"phase": "idle",
		"is_paused": true,
		"current_stage_number": 1,
		"highest_cleared_stage": 0,
		"highest_stable_normal_stage": 0,
		"boss_failure_stage": 0,
		"consecutive_boss_failures": 0,
		"progression_blocked_by_boss": false,
		"progression_complete": false,
		"phase_time_remaining": 0.0,
		"pending_challenge_stage": 0,
		"last_combat_result": {},
		"technical_stop_reason": "",
	}
	var combat_state: Dictionary = {}
	var advance_calls: int = 0
	var debug_stage_set_calls: int = 0
	var session_seed_set_calls: int = 0
	var live_seed_consumption_count: int = 0
	var _live_session_rng = GameRNGScript.new(0)

	func advance(_delta_seconds: float) -> void:
		advance_calls += 1

	func start_auto_battle() -> bool:
		return false

	func pause_auto_battle() -> bool:
		return false

	func resume_auto_battle() -> bool:
		return false

	func continue_challenge() -> bool:
		return false

	func evaluate_breakthrough() -> Dictionary:
		return {}

	func request_breakthrough() -> Dictionary:
		return {}

	func can_request_profession_change() -> bool:
		return String(state.get("phase", "")) != "technical_stop"

	func request_profession_change(profession_id: String) -> bool:
		if character_state == null or not can_request_profession_change():
			return false
		return bool(character_state.switch_profession(profession_id))

	func get_state() -> Dictionary:
		return state.duplicate(true)

	func get_current_combat_state() -> Dictionary:
		return combat_state.duplicate(true)

	func drain_pending_combat_events() -> Array[Dictionary]:
		return []

	func get_session_events_since(_sequence_exclusive: int) -> Array[Dictionary]:
		return []

	func has_active_battle() -> bool:
		return (
			String(state.get("phase", "")) == "battle"
			and not combat_state.is_empty()
		)

	func can_debug_mutate_progression() -> bool:
		return (
			not has_active_battle()
			and String(state.get("phase", "")) in ["idle", "intermission", "revive"]
		)

	func debug_set_stage(stage_number: int) -> bool:
		if has_active_battle() or String(state.get("phase", "")) == "battle":
			return false
		state["current_stage_number"] = stage_number
		state["pending_challenge_stage"] = 0
		debug_stage_set_calls += 1
		return true

	func debug_set_session_seed(seed_value: int) -> bool:
		_live_session_rng = GameRNGScript.new(seed_value)
		session_seed_set_calls += 1
		live_seed_consumption_count = 0
		return true

	func next_live_battle_seed() -> int:
		live_seed_consumption_count += 1
		return int(_live_session_rng.next_seed())


class FailingDebugEquipmentService:
	extends RefCounted

	func is_valid() -> bool:
		return true

	func generate_to_inventory(
		_template_id: String, _item_level: int, _rarity: int, _seed_value: int
	):
		return null

	func get_last_error() -> String:
		return "Injected visible Debug equipment failure"


class TechnicalFailureAutoSalvageService:
	extends RefCounted

	func request_safe_common_enabled(_enabled: bool):
		return null

	func process_newly_collected(instance_ids: Array):
		return AutoSalvageResultScript.new(
			{
				"status": AutoSalvageResultScript.STATUS_TECHNICAL_FAILURE,
				"error": "injected_debug_fixture_failure",
				"error_source": "test",
				"diagnostic": "Injected Debug Auto Salvage technical failure",
				"active": true,
				"requested_instance_ids": instance_ids,
			}
		)


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for config_id in [
		"core_stats",
		"progression",
		"equipment",
		"equipment_slots",
		"affixes",
		"professions",
		"reward_policy",
		"resources",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_debug_panel_scene = load(DEBUG_PANEL_SCENE_PATH)
	_main_scene = load(MAIN_SCENE_PATH)
	_test_debug_gate_prevents_release_entry_instantiation()
	_test_debug_gate_creates_toggle_and_panel_only_when_enabled()
	_test_debug_character_controls_and_final_stats_are_isolated()
	_test_live_m5_progression_controls_and_safety_boundary()
	_test_stage_boundary_and_batch_buttons_preserve_live_state()
	_test_debug_equipment_failure_is_visible()
	_test_m6_live_fixtures_use_formal_state()
	_test_m6_auto_salvage_fixture_technical_failure_is_visible()
	_test_formal_main_debug_equipment_generation_smoke()


func _test_debug_gate_prevents_release_entry_instantiation() -> void:
	var fixture := _new_main(false)
	var main = fixture["main"]
	assert_true(main.is_runtime_ready(), "release-gate Main still initializes normal runtime")
	assert_true(
		main.find_child("DebugPanel", true, false) == null,
		"disabled Debug gate instantiates no panel",
	)
	assert_true(
		main.find_child("DebugPanelToggle", true, false) == null,
		"disabled Debug gate provides no Debug button",
	)
	_free_node(main)

	var character = _new_character()
	var fake = FakeLiveSession.new()
	fake.character_state = character
	var panel = _new_panel(false, character, fake)
	assert_false(panel.is_debug_enabled(), "non-debug panel controller keeps gate closed")
	assert_false(panel.is_runtime_ready(), "non-debug panel initializes no Debug services")
	assert_false(panel.is_debug_equipment_available(), "non-debug panel exposes no equipment tool")
	assert_false(panel.visible, "non-debug panel is never visible")
	assert_true(panel.run_simulations(1).is_empty(), "non-debug panel cannot invoke simulation")
	assert_false(
		panel.generate_debug_equipment(
			{
				"template_id": "weapon",
				"item_level": 1,
				"rarity": EquipmentRarityScript.COMMON,
				"seed": 1,
			}
		),
		"non-debug panel cannot generate equipment"
	)
	_free_node(panel)


func _test_debug_gate_creates_toggle_and_panel_only_when_enabled() -> void:
	var fixture := _new_main(true)
	var main = fixture["main"]
	var panel = main.find_child("DebugPanel", true, false)
	var toggle = main.find_child("DebugPanelToggle", true, false)
	assert_true(panel != null, "enabled Debug gate dynamically instantiates panel")
	assert_true(toggle is Button, "enabled Debug gate dynamically creates button")
	assert_true(panel.is_debug_enabled(), "dynamic panel receives explicit Debug gate")
	assert_true(panel.is_runtime_ready(), "dynamic panel initializes formal Debug services")
	assert_false(panel.visible, "Debug panel starts closed")
	(toggle as Button).emit_signal("pressed")
	assert_true(panel.visible, "Debug toggle opens panel")
	var modal_body := panel.get_node("%DebugModalBody") as PanelContainer
	var backdrop_style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	var body_style := modal_body.get_theme_stylebox("panel") as StyleBoxFlat
	var scroll := panel.get_node("%Scroll") as ScrollContainer
	assert_equal(panel.size, Vector2(1280, 720), "Debug modal backdrop covers the formal viewport")
	assert_equal(panel.mouse_filter, Control.MOUSE_FILTER_STOP, "Debug backdrop blocks Main input")
	assert_true(backdrop_style != null, "Debug backdrop uses an explicit flat style")
	assert_approx(backdrop_style.bg_color.a, 0.42, "Debug backdrop remains translucent")
	assert_equal(modal_body.custom_minimum_size, Vector2(960, 620), "Debug body uses the playtest target size")
	assert_equal(modal_body.size, Vector2(960, 620), "Debug body stays smaller than the viewport")
	assert_true(body_style != null, "Debug body uses an explicit flat style")
	assert_approx(body_style.bg_color.a, 1.0, "Debug body is fully opaque")
	assert_true(modal_body.get_parent() is CenterContainer, "Debug body is owned by a centering container")
	assert_false(
		(modal_body.get_parent() as CenterContainer).use_top_left,
		"Debug body uses centered rather than top-left alignment",
	)
	assert_true(
		scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page,
		"Debug long content remains vertically scrollable",
	)
	var close_button = panel.get_node("%CloseButton") as Button
	close_button.emit_signal("pressed")
	assert_false(panel.visible, "panel close signal returns control to Main")
	_free_node(main)


func _test_debug_character_controls_and_final_stats_are_isolated() -> void:
	var live_character = _new_character()
	live_character.set_active_profession_progress(8, 123)
	live_character.current_exp = 456
	live_character.cultivation = 789
	var fake = FakeLiveSession.new()
	fake.character_state = live_character
	var panel = _new_panel(true, live_character, fake)
	var live_before: Dictionary = live_character.to_dictionary()
	assert_true(
		panel.rebuild_debug_character(
			{
				"level": 20,
				"global_layer": 10,
				"profession_id": "mage",
				"profession_level": 12,
				"current_exp": 999,
				"cultivation": 888,
			}
		),
		"panel rebuilds an isolated canonical test character",
	)
	var debug_snapshot: Dictionary = panel.get_debug_character_snapshot()
	assert_equal(debug_snapshot["level"], 20, "Debug panel applies test Level")
	assert_equal(debug_snapshot["global_layer"], 10, "Debug panel applies authoritative global layer")
	assert_equal(debug_snapshot["major_realm"], "body_refinement", "Debug panel derives realm")
	assert_equal(debug_snapshot["minor_layer"], 1, "Debug panel derives minor layer")
	assert_equal(debug_snapshot["profession_id"], "mage", "Debug panel applies test profession")
	assert_equal(debug_snapshot["profession_level"], 12, "Debug panel applies profession level")
	assert_equal(debug_snapshot["current_exp"], 999, "Debug panel applies isolated Exp")
	assert_equal(debug_snapshot["cultivation"], 888, "Debug panel applies isolated cultivation")
	assert_equal(live_character.to_dictionary(), live_before, "test character rebuild leaves live exact")
	assert_contains(
		(panel.get_node("%DerivedRealmValue") as Label).text,
		"炼体境",
		"Debug UI displays derived configured realm name",
	)
	var stats: Dictionary = panel.get_final_stats()
	assert_true(float(stats.get("hp", 0.0)) > 0.0, "panel exposes full final HP")
	assert_true(float(stats.get("atk", 0.0)) > 0.0, "panel exposes full final ATK")
	assert_true(stats.has("profession_parameters"), "panel exposes full profession parameters")
	assert_contains(
		(panel.get_node("%FinalStatsText") as RichTextLabel).text,
		"skill_damage_multiplier",
		"Debug UI prints complete StatCalculator output",
	)
	(panel.get_node("%ExpAmountSpin") as SpinBox).value = 100
	(panel.get_node("%AddExpButton") as Button).emit_signal("pressed")
	assert_equal(
		panel.get_debug_character_snapshot()["current_exp"],
		1099,
		"Add Exp button updates only the test character",
	)
	(panel.get_node("%CultivationAmountSpin") as SpinBox).value = 112
	(panel.get_node("%AddCultivationButton") as Button).emit_signal("pressed")
	assert_equal(
		panel.get_debug_character_snapshot()["cultivation"],
		1000,
		"Add cultivation button updates only the test character",
	)
	_free_node(panel)


func _test_live_m5_progression_controls_and_safety_boundary() -> void:
	var live_character = _new_character()
	live_character.set_active_profession_progress(8, 321)
	live_character.equipped_items["weapon"] = {"debug_preserved": true}
	var fake = FakeLiveSession.new()
	fake.character_state = live_character
	var panel = _new_panel(true, live_character, fake)
	var wallet = panel.get("_resource_wallet")
	assert_true(wallet.add_gold(77), "M5 Debug fixture owns preservable Gold")
	var foundation_before: Dictionary = live_character.foundation_snapshot()
	var profession_before: Dictionary = live_character.get_profession_progress("warrior")
	var equipment_before: Dictionary = live_character.equipped_items.duplicate(true)
	var targets := {
		"body_refinement_core": 2,
		"qi_gathering_core": 3,
		"foundation_establishment_core": 4,
	}
	assert_true(
		panel.apply_live_m5_state(
			{
				"level": 100,
				"global_layer": 10,
				"current_exp": 456,
				"cultivation": 1250000,
			},
			targets,
		),
		"idle Debug applies one validated live M5 state",
	)
	assert_equal(live_character.global_layer, 10, "Debug applies authoritative global layer")
	assert_equal(live_character.major_realm, "body_refinement", "Debug derives realm through shared Builder resolver")
	assert_equal(live_character.minor_layer, 1, "Debug derives minor layer through shared Builder resolver")
	assert_equal(live_character.level, 100, "Debug applies Lv.100")
	assert_equal(live_character.current_exp, 456, "Debug applies exact current EXP")
	assert_equal(live_character.cultivation, 1250000, "Debug applies exact Cultivation")
	var expected_wallet_materials := targets.duplicate(true)
	expected_wallet_materials["equipment_essence"] = 0
	assert_equal(wallet.materials_snapshot(), expected_wallet_materials, "Debug applies Core targets while preserving Equipment Essence")
	assert_equal(wallet.get_gold(), 77, "Debug material delta preserves Gold")
	assert_equal(live_character.foundation_snapshot(), foundation_before, "Debug M5 mutation preserves foundation")
	assert_equal(live_character.get_profession_progress("warrior"), profession_before, "Debug M5 mutation preserves profession progress")
	assert_equal(live_character.equipped_items, equipment_before, "Debug M5 mutation preserves equipment ownership")
	assert_equal(panel.get_live_material_targets(), targets, "Debug Core controls synchronize from formal Wallet snapshot")
	assert_contains((panel.get_node("%LiveM5StateValue") as Label).text, "炼体境", "Debug live status uses shared configured realm display")
	assert_equal(fake.live_seed_consumption_count, 0, "safe Debug M5 mutation consumes no Session RNG")

	(panel.get_node("%LevelSpin") as SpinBox).value = 1
	(panel.get_node("%SetLevelMaximumButton") as Button).emit_signal("pressed")
	assert_equal(int((panel.get_node("%LevelSpin") as SpinBox).value), 100, "Debug provides an explicit Lv.100 shortcut")

	fake.state["phase"] = "battle"
	fake.combat_state = _sample_combat_state()
	var character_before_active: Dictionary = live_character.to_dictionary()
	var wallet_before_active: Dictionary = wallet.to_dictionary()
	var combat_before_active: Dictionary = fake.combat_state.duplicate(true)
	assert_false(
		panel.apply_live_m5_state(
			{
				"level": 1,
				"global_layer": 1,
				"current_exp": 0,
				"cultivation": 0,
			},
			{
				"body_refinement_core": 0,
				"qi_gathering_core": 0,
				"foundation_establishment_core": 0,
			},
		),
		"active battle rejects live M5 Debug mutation",
	)
	assert_equal(live_character.to_dictionary(), character_before_active, "active rejection preserves Character exactly")
	assert_equal(wallet.to_dictionary(), wallet_before_active, "active rejection preserves Wallet exactly")
	assert_equal(fake.combat_state, combat_before_active, "active rejection preserves CombatState exactly")
	assert_equal(fake.live_seed_consumption_count, 0, "rejected Debug M5 mutation consumes no Session RNG")
	assert_contains((panel.get_node("%DebugStatusLabel") as Label).text, "unsafe_session_state", "Debug rejection remains diagnostic")
	for safe_phase in ["intermission", "revive"]:
		fake.state["phase"] = safe_phase
		fake.combat_state = {}
		assert_true(
			panel.apply_live_m5_state(
				{
					"level": 100,
					"global_layer": 10,
					"current_exp": 456,
					"cultivation": 1250000,
				},
				targets,
			),
			"%s without active CombatState is a safe Debug boundary" % safe_phase,
		)
		assert_equal(fake.state["phase"], safe_phase, "Debug mutation preserves %s Session phase" % safe_phase)
	var debug_source := FileAccess.get_file_as_string(
		"res://scripts/debug/debug_progression_service.gd"
	)
	for forbidden_rng_dependency in ["GameRNG", "LootGenerator", "next_float", "next_seed"]:
		assert_false(debug_source.contains(forbidden_rng_dependency), "Debug M5 service remains isolated from %s" % forbidden_rng_dependency)
	_free_node(panel)


func _test_stage_boundary_and_batch_buttons_preserve_live_state() -> void:
	var live_character = _new_character()
	var fake = FakeLiveSession.new()
	fake.character_state = live_character
	fake.state["pending_challenge_stage"] = 10
	var panel = _new_panel(true, live_character, fake)
	assert_true(panel.request_debug_stage(7), "idle Debug Set Stage accepts configured Stage")
	assert_equal(panel.get_debug_stage_number(), 7, "batch simulation target follows live override")
	assert_equal(fake.state["current_stage_number"], 7, "Debug Panel uses live Session Stage API")
	assert_equal(fake.state["pending_challenge_stage"], 0, "successful live override clears pending challenge")
	assert_equal(fake.debug_stage_set_calls, 1, "Debug Panel forwards one successful Stage override")
	assert_false(panel.request_debug_stage(999), "unknown Stage rejects")

	fake.state["phase"] = "battle"
	fake.combat_state = _sample_combat_state()
	var live_character_before: Dictionary = live_character.to_dictionary()
	var live_state_before: Dictionary = fake.state.duplicate(true)
	var live_combat_before: Dictionary = fake.combat_state.duplicate(true)
	assert_false(panel.request_debug_stage(8), "active battle rejects Debug Set Stage")
	assert_equal(panel.get_debug_stage_number(), 7, "rejected Set Stage preserves debug target")
	assert_equal(fake.state, live_state_before, "rejected Set Stage preserves live Session")
	assert_equal(fake.combat_state, live_combat_before, "rejected Set Stage preserves encounter snapshot")

	# Keep the 1000-run UI fixture fast while still using the formal Engine path.
	fake.state["phase"] = "idle"
	fake.combat_state = {}
	assert_true(panel.request_debug_stage(1), "idle boundary accepts fast formal batch Stage")
	var batch_live_state_before: Dictionary = fake.state.duplicate(true)
	var batch_live_combat_before: Dictionary = fake.combat_state.duplicate(true)
	var expected_live_rng = GameRNGScript.new(556677)
	var expected_live_battle_seed := int(expected_live_rng.next_seed())
	assert_true(panel.set_debug_session_seed(556677), "panel sets fixed live Session seed")
	assert_equal(fake.session_seed_set_calls, 1, "Session seed is forwarded through the live API")
	assert_equal(panel.get_debug_session_seed(), 556677, "Debug seed display reads stored input")
	assert_equal(panel.get_debug_session_seed(), 556677, "repeated Debug seed display is stable")
	assert_equal(fake.live_seed_consumption_count, 0, "Debug seed display consumes no live RNG")
	(panel.get_node("%RunSingleButton") as Button).emit_signal("pressed")
	assert_equal(panel.get_last_batch_result()["completed_battles"], 1, "single battle button completes")
	(panel.get_node("%RunHundredButton") as Button).emit_signal("pressed")
	var first: Dictionary = panel.get_last_batch_result()
	var second: Dictionary = panel.run_simulations(100)
	assert_equal(second, first, "panel fixed seed repeats exact 100-battle result")
	assert_equal(first["completed_battles"], 100, "panel 100 simulation path completes")
	(panel.get_node("%RunThousandButton") as Button).emit_signal("pressed")
	var thousand: Dictionary = panel.get_last_batch_result()
	assert_equal(thousand["completed_battles"], 1000, "panel 1000 simulation path completes")
	assert_equal(panel.get_debug_session_seed(), 556677, "displaying results does not advance stored seed")
	assert_equal(fake.live_seed_consumption_count, 0, "Batch simulation consumes no live Session seed")
	assert_equal(
		fake.next_live_battle_seed(),
		expected_live_battle_seed,
		"Batch and live Session use isolated RNG instances",
	)
	assert_equal(live_character.to_dictionary(), live_character_before, "panel batch leaves live character exact")
	assert_equal(fake.state, batch_live_state_before, "panel batch leaves live Session exact")
	assert_equal(fake.combat_state, batch_live_combat_before, "panel batch leaves live CombatState exact")
	assert_contains(
		(panel.get_node("%BatchResultText") as RichTextLabel).text,
		"完成：1000",
		"panel displays 1000-battle summary",
	)
	_free_node(panel)


func _test_formal_main_debug_equipment_generation_smoke() -> void:
	var main = _main_scene.instantiate()
	_add_node(main)
	assert_true(main.is_runtime_ready(), "formal Main initializes for Debug Equipment smoke")
	var panel = main.find_child("DebugPanel", true, false)
	assert_true(panel != null, "debug build instantiates the formal Debug Panel")
	if panel == null:
		_free_node(main)
		return
	assert_true(panel.is_debug_equipment_available(), "formal Main wires live equipment dependencies")
	assert_true(panel.is_debug_m6_available(), "formal Main wires shared M6 live state and service dependencies")
	assert_true(
		panel.apply_live_m5_state(
			{
				"level": 100,
				"global_layer": 9,
				"current_exp": 0,
				"cultivation": 1250000,
			},
			{
				"body_refinement_core": 1,
				"qi_gathering_core": 0,
				"foundation_establishment_core": 0,
			},
		),
		"formal Debug wiring constructs an eligible major breakthrough state",
	)
	assert_equal(main.get("_character_state").global_layer, 9, "formal Debug updates live Character through its boundary")
	assert_equal(main.get("_resource_wallet").get_material("body_refinement_core"), 1, "formal Debug updates the shared Wallet")
	assert_equal((main.get_node("%BreakthroughMaterialsValue") as Label).text, "炼体核心：1 / 1", "Debug signal refreshes formal data-driven material UI")
	assert_false((main.get_node("%BreakthroughButton") as Button).disabled, "Debug-built eligible state enables formal Session breakthrough action")
	var template_option := panel.get_node("%EquipmentTemplateOption") as OptionButton
	var rarity_option := panel.get_node("%EquipmentRarityOption") as OptionButton
	var item_level_spin := panel.get_node("%EquipmentItemLevelSpin") as SpinBox
	var seed_edit := panel.get_node("%EquipmentSeedEdit") as LineEdit
	assert_equal(template_option.item_count, 8, "Debug Template selector uses all formal Repository templates")
	assert_equal(rarity_option.item_count, 4, "Debug Rarity selector uses all formal qualities")
	assert_equal(int(item_level_spin.min_value), 1, "Debug ItemLevel minimum comes from formal tier data")
	assert_equal(int(item_level_spin.max_value), 54, "Debug ItemLevel maximum comes from formal tier data")
	item_level_spin.value = 41
	seed_edit.text = "13579"
	for item_index in range(rarity_option.item_count):
		if int(rarity_option.get_item_metadata(item_index)) == EquipmentRarityScript.LEGENDARY:
			rarity_option.select(item_index)
			break
	var inventory = main.get("_equipment_inventory")
	var inventory_count_before := int(inventory.get_count())
	(panel.get_node("%GenerateEquipmentButton") as Button).emit_signal("pressed")
	assert_equal(inventory.get_count(), inventory_count_before + 1, "Debug UI button writes one live Inventory item")
	var generated: Dictionary = panel.get_last_generated_equipment_snapshot()
	assert_false(String(generated.get("instance_id", "")).is_empty(), "Debug UI reports a non-empty instance_id")
	assert_equal(generated.get("item_level"), 41, "Debug UI forwards ItemLevel")
	assert_equal(generated.get("rarity"), "legendary", "Debug UI forwards formal Rarity")
	var result_text := (panel.get_node("%EquipmentGenerationResult") as RichTextLabel).text
	assert_contains(result_text, String(generated.get("instance_id", "")), "Debug result displays instance_id")
	assert_contains(result_text, "main_stats", "Debug result displays generated main_stats")
	assert_contains(result_text, "Affix 数量：4", "Debug result displays generated Affix count")

	var equipment_panel = main.get("_equipment_panel")
	assert_true(equipment_panel.open_panel(), "formal EquipmentPanel opens after Debug generation")
	equipment_panel.refresh_view()
	assert_true(
		equipment_panel.get_inventory_view_instance_ids().has(
			String(generated.get("instance_id", ""))
		),
		"formal EquipmentPanel sees the generated live Inventory item"
	)
	assert_true(
		main.get("_equipment_manager").equip(String(generated.get("instance_id", ""))),
		"generated UI item equips through the formal EquipmentManager"
	)
	assert_true(
		main.get("_equipment_loadout").has_instance_id(
			String(generated.get("instance_id", ""))
		),
		"formal Loadout owns the equipped Debug item"
	)
	assert_true(panel.set_debug_feature_unlocked(true), "formal Main Debug fixture unlocks through shared CharacterState")
	assert_true(panel.request_debug_auto_salvage(true), "formal Main Debug fixture enables through shared AutoSalvageService")
	var essence_before := int(main.get("_resource_wallet").get_material("equipment_essence"))
	(panel.get_node("%M6SafeCommonButton") as Button).emit_signal("pressed")
	var auto_fixture: Dictionary = panel.get_last_auto_salvage_fixture_result()
	assert_equal(auto_fixture.get("outcome"), "salvaged", "formal Debug UI button executes production Auto Salvage")
	assert_equal(main.get("_resource_wallet").get_material("equipment_essence"), essence_before + 1, "formal Debug UI fixture grants the Common production yield")
	assert_false(main.get("_equipment_inventory").has_item(String(auto_fixture.get("instance_id", ""))), "formal Debug UI safe candidate leaves Inventory")
	_free_node(main)


func _test_m6_live_fixtures_use_formal_state() -> void:
	var character = _new_character()
	var legacy_before: Dictionary = character.slot_enhancement_levels.duplicate(true)
	var fake = FakeLiveSession.new()
	fake.character_state = character
	var panel = _new_panel(true, character, fake)
	assert_true(panel.is_debug_m6_available(), "Debug Panel receives complete formal M6 live dependencies")
	var initial: Dictionary = panel.get_debug_m6_snapshot()
	assert_equal((initial.get("slot_levels", {}) as Dictionary).size(), 8, "Debug snapshot exposes all eight formal slots")
	assert_true(panel.set_debug_equipment_essence(321), "Debug sets Equipment Essence through formal Wallet delta")
	assert_equal(panel.get_debug_m6_snapshot()["equipment_essence"], 321, "Debug snapshot reads shared Wallet Essence")
	var slots := [
		EquipmentSlotScript.WEAPON,
		EquipmentSlotScript.HELMET,
		EquipmentSlotScript.CHEST,
		EquipmentSlotScript.GLOVES,
	]
	var levels := [9, 10, 49, 50]
	for index in range(slots.size()):
		assert_true(panel.set_debug_slot_level(slots[index], levels[index]), "Debug sets valuable +%d fixture" % levels[index])
		assert_equal(
			int((panel.get_debug_m6_snapshot()["slot_levels"] as Dictionary)[EquipmentSlotScript.to_id(slots[index])]),
			levels[index],
			"Debug level writes the formal SlotEnhancementState",
		)
	assert_equal(character.slot_enhancement_levels, legacy_before, "Debug M6 never reads or synchronizes CharacterState legacy enhancement")
	assert_true(panel.set_debug_feature_unlocked(false), "Debug builds formal locked global_layer fixture")
	assert_equal(character.global_layer, 9, "locked fixture derives global_layer below formal requirement")
	assert_false(panel.request_debug_auto_salvage(true), "locked Debug toggle still uses production feature gate")
	assert_false(panel.get_debug_m6_snapshot()["safe_common_enabled"], "locked gateway preserves formal setting")
	var inventory = panel.get("_equipment_inventory")
	var wallet = panel.get("_resource_wallet")
	var combat_before: Dictionary = fake.combat_state.duplicate(true)
	var locked_essence_before := int(wallet.get_material("equipment_essence"))
	assert_true(panel.execute_debug_auto_salvage_fixture(true), "locked Debug fixture executes the formal Auto Salvage no-op")
	var locked: Dictionary = panel.get_last_auto_salvage_fixture_result()
	assert_equal(locked.get("outcome"), "gate_not_met", "locked fixture reports the feature gate")
	assert_equal((locked.get("auto_salvage_result", {}) as Dictionary).get("skip_reason"), "feature_locked", "locked fixture retains the production skip reason")
	assert_true(inventory.has_item(String(locked.get("instance_id", ""))), "locked fixture candidate remains in Inventory")
	assert_equal(wallet.get_material("equipment_essence"), locked_essence_before, "locked fixture grants no Essence")
	assert_contains((panel.get_node("%DebugStatusLabel") as Label).text, "gate_not_met", "locked fixture result is visible in Debug UI")
	assert_true(panel.set_debug_feature_unlocked(true), "Debug builds formal unlocked global_layer fixture")
	assert_equal(character.global_layer, 10, "unlocked fixture uses formal resolver requirement")
	var disabled_essence_before := int(wallet.get_material("equipment_essence"))
	assert_true(panel.execute_debug_auto_salvage_fixture(true), "disabled Debug fixture executes the formal Auto Salvage no-op")
	var disabled: Dictionary = panel.get_last_auto_salvage_fixture_result()
	assert_equal(disabled.get("outcome"), "gate_not_met", "disabled fixture reports the setting gate")
	assert_equal((disabled.get("auto_salvage_result", {}) as Dictionary).get("skip_reason"), "safe_common_disabled", "disabled fixture retains the production skip reason")
	assert_true(inventory.has_item(String(disabled.get("instance_id", ""))), "disabled fixture candidate remains in Inventory")
	assert_equal(wallet.get_material("equipment_essence"), disabled_essence_before, "disabled fixture grants no Essence")
	assert_true(panel.request_debug_auto_salvage(true), "Debug toggles Safe Common through production gateway")
	assert_true(panel.get_debug_m6_snapshot()["safe_common_enabled"], "Debug snapshot reads formal setting")
	var safe_essence_before := int(wallet.get_material("equipment_essence"))
	assert_true(panel.execute_debug_auto_salvage_fixture(true), "safe fixture hands only the new instance_id to formal AutoSalvageService")
	var auto_safe: Dictionary = panel.get_last_auto_salvage_fixture_result()
	assert_equal(auto_safe.get("outcome"), "salvaged", "safe fixture reports salvaged")
	assert_equal(auto_safe.get("essence_delta"), 1, "safe Common receives the formal +1 yield")
	assert_false(inventory.has_item(String(auto_safe.get("instance_id", ""))), "safe candidate disappears through formal salvage")
	assert_equal(wallet.get_material("equipment_essence"), safe_essence_before + 1, "safe fixture mutates the shared Wallet only through formal salvage")
	assert_equal((auto_safe.get("auto_salvage_result", {}) as Dictionary).get("requested_instance_ids"), [auto_safe.get("instance_id")], "Debug handoff contains exactly the newly created candidate")
	assert_contains((panel.get_node("%DebugStatusLabel") as Label).text, "salvaged", "safe fixture result is visible in Debug UI")
	var keep_essence_before := int(wallet.get_material("equipment_essence"))
	assert_true(panel.execute_debug_auto_salvage_fixture(false), "keep fixture runs through formal AutoSalvageService")
	var auto_keep: Dictionary = panel.get_last_auto_salvage_fixture_result()
	assert_equal(auto_keep.get("outcome"), "kept", "higher raw main stat fixture reports kept")
	assert_true(inventory.has_item(String(auto_keep.get("instance_id", ""))), "keep candidate remains in Inventory")
	assert_equal(wallet.get_material("equipment_essence"), keep_essence_before, "keep fixture grants no Essence")
	assert_true(float((auto_keep.get("item_snapshot", {}) as Dictionary).get("main_stats", {}).get("atk", 0.0)) > 100.0, "keep fixture has one strictly higher raw main stat")
	assert_contains((panel.get_node("%DebugStatusLabel") as Label).text, "kept", "keep fixture result is visible in Debug UI")
	assert_true(panel.create_debug_common_fixture(true), "Debug constructs a deterministic safe Common fixture")
	var safe: Dictionary = panel.get_last_generated_equipment_snapshot()
	assert_equal(safe.get("rarity"), "common", "safe fixture is formal Common equipment")
	assert_true(panel.create_debug_common_fixture(false), "Debug constructs a deterministic must-keep Common fixture")
	var keep: Dictionary = panel.get_last_generated_equipment_snapshot()
	assert_equal(keep.get("rarity"), "common", "keep fixture is formal Common equipment")
	assert_true(float((keep["main_stats"] as Dictionary)["atk"]) > float((safe["main_stats"] as Dictionary)["atk"]), "must-keep fixture has a higher raw main stat")
	assert_equal(fake.live_seed_consumption_count, 0, "all M6 Debug fixtures consume zero live Session RNG")
	assert_equal(fake.combat_state, combat_before, "all M6 Debug Auto Salvage fixtures preserve CombatState")
	assert_contains((panel.get_node("%M6StateText") as RichTextLabel).text, "+50", "Debug UI displays valuable cap fixture")
	_free_node(panel)


func _test_m6_auto_salvage_fixture_technical_failure_is_visible() -> void:
	var character = _new_character()
	var fake = FakeLiveSession.new()
	fake.character_state = character
	var panel = _new_panel(
		true,
		character,
		fake,
		null,
		TechnicalFailureAutoSalvageService.new(),
	)
	assert_true(panel.is_debug_m6_available(), "technical fixture keeps complete M6 Debug wiring")
	assert_false(panel.execute_debug_auto_salvage_fixture(true), "technical Auto Salvage result is not reported as success")
	var result: Dictionary = panel.get_last_auto_salvage_fixture_result()
	assert_equal(result.get("outcome"), "technical_failure", "technical fixture has a stable outcome")
	assert_true(bool(result.get("item_retained", false)), "technical fixture retains its candidate")
	assert_equal(result.get("essence_delta"), 0, "technical fixture grants no Essence")
	assert_contains((panel.get_node("%DebugStatusLabel") as Label).text, "technical_failure", "technical failure is visible in Debug status")
	assert_contains((panel.get_node("%EquipmentGenerationResult") as RichTextLabel).text, "technical_failure", "technical failure is visible in Debug fixture result")
	assert_equal(fake.live_seed_consumption_count, 0, "technical fixture consumes no live Session RNG")
	_free_node(panel)


func _test_debug_equipment_failure_is_visible() -> void:
	var character = _new_character()
	var fake = FakeLiveSession.new()
	fake.character_state = character
	var panel = _new_panel(
		true, character, fake, FailingDebugEquipmentService.new()
	)
	assert_true(panel.is_debug_equipment_available(), "failing service remains an available Debug tool")
	assert_false(
		panel.generate_debug_equipment(
			{
				"template_id": "weapon",
				"item_level": 1,
				"rarity": EquipmentRarityScript.COMMON,
				"seed": 123,
			}
		),
		"Debug Panel reports an injected generation failure",
	)
	assert_contains(
		(panel.get_node("%EquipmentGenerationResult") as RichTextLabel).text,
		"Injected visible Debug equipment failure",
		"Debug Panel renders the service error",
	)
	assert_true(
		panel.get_last_generated_equipment_snapshot().is_empty(),
		"failed Debug generation exposes no stale result snapshot",
	)
	_free_node(panel)


func _new_main(debug_enabled: bool) -> Dictionary:
	var character = _new_character()
	var fake = FakeLiveSession.new()
	fake.character_state = character
	var reward_runtime := RewardRuntimeFactoryScript.create(_configs)
	var main = _main_scene.instantiate()
	assert_true(
		main.configure_for_testing(
			{
				"debug_tools_enabled": debug_enabled,
				"character_state": character,
				"session_controller": fake,
				"stage_repository": StageRepositoryScript.new(_configs["stages"]),
				"core_stats": _configs["core_stats"],
				"progression": _configs["progression"],
				"reward_policy": _configs["reward_policy"],
				"resources": _configs["resources"],
				"equipment_slots": _configs["equipment_slots"],
				"professions": _configs["professions"],
				"stages": _configs["stages"],
				"combat_runtime": _configs["combat_runtime"],
				"session_runtime": _configs["session_runtime"],
				"skills": _configs["skills"],
				"log_formatter": CombatLogFormatterScript.new(_configs["skills"]),
				"resource_wallet": reward_runtime["wallet"],
				"character_progression_service": reward_runtime["progression_service"],
				"battle_reward_resolver": reward_runtime["resolver"],
				"battle_reward_settlement_service": reward_runtime["settlement_service"],
				"breakthrough_service": reward_runtime["breakthrough_service"],
			},
		),
		"gate fixture configures Main before Ready",
	)
	_add_node(main)
	return {"main": main, "character": character, "session": fake}


func _new_panel(
	debug_enabled: bool,
	live_character,
	live_session,
	debug_equipment_service = null,
	auto_salvage_service_override = null,
):
	var equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var equipment_generator = EquipmentGeneratorScript.new(
		equipment_repository, affix_repository
	)
	var equipment_inventory = EquipmentInventoryScript.new()
	var equipment_loadout = EquipmentLoadoutScript.new()
	var collection_state = CollectionStateScript.new(
		affix_repository.get_legendary_rule_ids()
	)
	var loot_inventory_collector = LootInventoryCollectorScript.new(
		{
			"inventory": equipment_inventory,
			"loadout": equipment_loadout,
			"equipment_repository": equipment_repository,
			"collection_state": collection_state,
		}
	)
	var resource_wallet = ResourceWalletScript.new(_configs["resources"])
	var equipment_manager = EquipmentManagerScript.new(
		{
			"inventory": equipment_inventory,
			"loadout": equipment_loadout,
			"equipment_repository": equipment_repository,
		}
	)
	var slot_enhancement_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	var feature_resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	var slot_enhancement_service = SlotEnhancementServiceScript.new(
		{
			"equipment_repository": equipment_repository,
			"feature_unlock_resolver": feature_resolver,
			"character_state": live_character,
			"slot_enhancement_state": slot_enhancement_state,
			"wallet": resource_wallet,
		}
	)
	var auto_settings = AutoSalvageSettingsScript.new()
	var salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": equipment_inventory,
			"loadout": equipment_loadout,
			"wallet": resource_wallet,
			"equipment_repository": equipment_repository,
		}
	)
	var auto_service: Variant = AutoSalvageServiceScript.new(
		{
			"settings": auto_settings,
			"feature_unlock_resolver": feature_resolver,
			"character_state": live_character,
			"inventory": equipment_inventory,
			"loadout": equipment_loadout,
			"equipment_repository": equipment_repository,
			"policy": SafeCommonAutoSalvagePolicyScript.new(equipment_repository),
			"salvage_service": salvage_service,
		}
	)
	if auto_salvage_service_override != null:
		auto_service = auto_salvage_service_override
	var panel = _debug_panel_scene.instantiate()
	var dependencies := {
		"debug_enabled": debug_enabled,
		"live_character_state": live_character,
		"live_session_controller": live_session,
		"stage_repository": StageRepositoryScript.new(_configs["stages"]),
		"core_stats": _configs["core_stats"],
		"progression": _configs["progression"],
		"resources": _configs["resources"],
		"equipment_slots": _configs["equipment_slots"],
		"affixes": _configs["affixes"],
		"professions": _configs["professions"],
		"stages": _configs["stages"],
		"combat_runtime": _configs["combat_runtime"],
		"skills": _configs["skills"],
		"equipment_repository": equipment_repository,
		"affix_repository": affix_repository,
		"equipment_generator": equipment_generator,
		"loot_inventory_collector": loot_inventory_collector,
		"equipment_inventory": equipment_inventory,
		"equipment_loadout": equipment_loadout,
		"equipment_manager": equipment_manager,
		"resource_wallet": resource_wallet,
		"slot_enhancement_state": slot_enhancement_state,
		"slot_enhancement_service": slot_enhancement_service,
		"feature_unlock_resolver": feature_resolver,
		"auto_salvage_settings": auto_settings,
		"auto_salvage_service": auto_service,
	}
	if debug_equipment_service != null:
		dependencies["debug_equipment_service"] = debug_equipment_service
	assert_true(
		panel.configure(dependencies),
		"panel fixture configures before Ready",
	)
	_add_node(panel)
	return panel


func _new_character():
	return CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)


func _sample_combat_state() -> Dictionary:
	return {
		"simulation_time": 1.0,
		"battle_status": "running",
		"player": {
			"profession_id": "warrior",
			"max_hp": 120.0,
			"current_hp": 100.0,
		},
		"enemy": {
			"stage_number": 1,
			"enemy_type_id": "normal",
			"max_hp": 25.0,
			"current_hp": 20.0,
		},
		"skill": {"id": "warrior_heavy_slash"},
	}


func _add_node(node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(node)
	node.set_process(false)


func _free_node(node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()
