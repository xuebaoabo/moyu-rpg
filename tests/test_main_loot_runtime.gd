extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatLogFormatterScript = preload("res://scripts/ui/combat_log_formatter.gd")
const CombatMathScript = preload("res://scripts/combat/combat_math.gd")
const EquipmentComparisonServiceScript = preload(
	"res://scripts/equipment/equipment_comparison_service.gd"
)
const EquipmentGeneratorScript = preload("res://scripts/equipment/equipment_generator.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentStatAggregatorScript = preload(
	"res://scripts/equipment/equipment_stat_aggregator.gd"
)
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload(
	"res://scripts/loot/loot_inventory_collector.gd"
)
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const ScriptedRNGScript = preload("res://tests/support/scripted_rng.gd")
const ScriptedSeedRNGScript = preload("res://tests/support/scripted_seed_rng.gd")
const SessionLootBridgeScript = preload("res://scripts/loot/session_loot_bridge.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"

var _configs: Dictionary = {}
var _main_scene: PackedScene
var _created_loot_rngs: Array = []


class FakeRuntimeSession:
	extends RefCounted

	var state: Dictionary = {
		"phase": "idle",
		"is_paused": false,
		"current_stage_number": 9,
		"highest_cleared_stage": 0,
		"highest_stable_normal_stage": 0,
		"boss_failure_stage": 0,
		"consecutive_boss_failures": 0,
		"progression_blocked_by_boss": false,
		"progression_complete": false,
		"selected_farming_stage_number": 0,
		"online_activity_mode": "progression",
		"pending_route": {},
		"phase_time_remaining": 0.0,
		"pending_challenge_stage": 0,
		"pending_breakthrough": {},
		"last_combat_result": {},
		"last_reward_settlement": {},
		"last_breakthrough_result": {},
		"technical_stop_reason": "",
		"session_event_sequence": 0,
	}
	var queued_events: Array[Dictionary] = []
	var session_events: Array[Dictionary] = []
	var advance_calls: int = 0
	var last_advance_delta: float = 0.0

	func queue_battle_finished(
		battle_serial: int, stage_number: int, outcome: String
	) -> void:
		queued_events.append(
			{
				"type": "battle_finished",
				"payload": {
					"battle_serial": battle_serial,
					"stage_number": stage_number,
					"outcome": outcome,
				},
			}
		)

	func advance(delta_seconds: float) -> void:
		advance_calls += 1
		last_advance_delta = delta_seconds
		for event_value in queued_events:
			var event := event_value.duplicate(true)
			event["sequence"] = session_events.size() + 1
			session_events.append(event)
		queued_events.clear()

	func start_auto_battle() -> bool:
		state["phase"] = "battle"
		return true

	func pause_auto_battle() -> bool:
		state["is_paused"] = true
		return true

	func resume_auto_battle() -> bool:
		state["is_paused"] = false
		return true

	func can_request_profession_change() -> bool:
		return true

	func request_profession_change(_profession_id: String) -> bool:
		return false

	func continue_challenge() -> bool:
		return false

	func request_farming_selection(_stage_number: int) -> Dictionary:
		return _routing_no_op()

	func request_go_farming() -> Dictionary:
		return _routing_no_op()

	func request_continue_progression() -> Dictionary:
		return _routing_no_op()

	func evaluate_breakthrough() -> Dictionary:
		return {}

	func request_breakthrough() -> Dictionary:
		return {}

	func get_state() -> Dictionary:
		return state.duplicate(true)

	func get_current_combat_state() -> Dictionary:
		return {}

	func drain_pending_combat_events() -> Array[Dictionary]:
		return []

	func get_session_events_since(sequence_exclusive: int) -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for event in session_events:
			if int(event["sequence"]) > sequence_exclusive:
				result.append(event.duplicate(true))
		return result

	func _routing_no_op() -> Dictionary:
		return {
			"accepted": true,
			"changed": false,
			"status": "no_op",
			"error": "",
			"pending_route_changed": false,
			"state": state.duplicate(true),
		}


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
		"loot",
		"resources",
		"professions",
		"stages",
		"combat_runtime",
		"session_runtime",
		"skills",
	]:
		_configs[config_id] = balance.get_config(config_id)
	_main_scene = load(MAIN_SCENE_PATH)
	_test_formal_main_owns_m3_06_runtime()
	_test_large_delta_processes_every_victory_once_in_order()
	_test_non_victories_do_not_allocate_loot_rng()
	_test_runtime_failure_is_visible_without_stopping_session()


func _test_formal_main_owns_m3_06_runtime() -> void:
	var main = _main_scene.instantiate()
	var suffix := str(Time.get_ticks_usec())
	var persistence_paths := {
		"save_path": "res://.test_artifacts/main_loot_%s_save.json" % suffix,
		"backup_path": "res://.test_artifacts/main_loot_%s_save.bak" % suffix,
		"temporary_path": "res://.test_artifacts/main_loot_%s_save.tmp" % suffix,
		"backup_temporary_path": "res://.test_artifacts/main_loot_%s_save.bak.tmp" % suffix,
	}
	_cleanup_persistence_paths(persistence_paths)
	assert_true(
		main.configure_for_testing(persistence_paths),
		"formal Main accepts isolated persistence paths",
	)
	_add_main(main)
	assert_true(main.is_runtime_ready(), "formal Main initializes M3-06 runtime")
	assert_equal(main.get_initialization_error(), "", "formal M3-06 initialization has no error")
	for field_id in [
		"_equipment_repository",
		"_affix_repository",
		"_equipment_generator",
		"_equipment_inventory",
		"_equipment_loadout",
		"_equipment_manager",
		"_equipment_stat_aggregator",
		"_slot_enhancement_state",
		"_equipment_comparison_service",
		"_loot_repository",
		"_loot_generator",
		"_session_loot_bridge",
		"_loot_inventory_collector",
		"_root_loot_seed_stream",
		"_auto_salvage_settings",
		"_feature_unlock_resolver",
		"_equipment_salvage_service",
		"_safe_common_auto_salvage_policy",
		"_auto_salvage_service",
	]:
		assert_true(main.get(field_id) != null, "formal Main owns %s" % field_id)
	assert_true(
		main.get("_root_loot_seed_stream") != main.get("_session_rng"),
		"formal root Loot seed stream is a different object from Session RNG"
	)
	assert_true(
		bool(main.get("_equipment_comparison_service").is_valid()),
		"formal comparison service is valid"
	)
	assert_false(
		bool(main.get("_auto_salvage_settings").safe_common_enabled),
		"formal production Safe Common Auto Salvage defaults to disabled",
	)
	assert_true(
		bool(
			main.get("_auto_salvage_service").uses_runtime_dependencies(
				main.get("_auto_salvage_settings"),
				main.get("_feature_unlock_resolver"),
				main.get("_character_state"),
				main.get("_equipment_inventory"),
				main.get("_equipment_loadout"),
				main.get("_equipment_repository"),
				main.get("_safe_common_auto_salvage_policy"),
				main.get("_equipment_salvage_service"),
			)
		),
		"formal Main wires one coherent Auto Salvage runtime",
	)
	assert_true(
		bool(
			main.get("_equipment_stat_aggregator").uses_slot_enhancement_state(
				main.get("_slot_enhancement_state")
			)
		),
		"formal Main aggregator uses its single production enhancement state",
	)
	assert_true(
		bool(
			main.get("_equipment_comparison_service").uses_slot_enhancement_state(
				main.get("_slot_enhancement_state")
			)
		),
		"formal Main comparison uses the same production enhancement state",
	)
	assert_true(
		bool(main.get("_equipment_panel").is_configured()),
		"formal equipment overlay receives runtime dependencies"
	)
	assert_false(
		(main.get_node("%EquipmentButton") as Button).disabled,
		"formal Main exposes the equipment entry button"
	)
	assert_contains(
		(main.find_child("BattlePowerLabel", true, false) as Label).text,
		"当前配置",
		"Main labels BattlePower as the current configuration"
	)
	var instance_serial = main.get("_equipment_instance_serial")
	assert_equal(
		instance_serial.next_id(11, 2, 9, 1),
		"equipment-1",
		"production Equipment ID uses the independent long-term serial",
	)
	assert_equal(
		instance_serial.next_id(11, 2, 9, 1),
		"equipment-2",
		"repeated Session metadata cannot duplicate a production Equipment ID",
	)
	main.set("_persistence_enabled", false)
	_free_main(main)
	_cleanup_persistence_paths(persistence_paths)


func _test_large_delta_processes_every_victory_once_in_order() -> void:
	_created_loot_rngs.clear()
	var fake = FakeRuntimeSession.new()
	fake.queue_battle_finished(1, 9, "victory")
	fake.queue_battle_finished(2, 9, "victory")
	var fixture := _new_main_fixture(fake, [7001, 7002])
	var main = fixture["main"]
	var inventory = fixture["inventory"]
	var root_rng = fixture["root_rng"]
	var bridge = fixture["bridge"]
	var panel = main.get("_equipment_panel")
	assert_true(panel.open_panel(), "open EquipmentPanel observes same-frame Loot refresh")
	var inventory_revision_before := int(panel.get("_inventory_render_revision"))
	var loadout_revision_before := int(panel.get("_loadout_render_revision"))
	main._process(60.0)
	assert_equal(fake.advance_calls, 1, "one large frame advances Session exactly once")
	assert_approx(fake.last_advance_delta, 60.0, "Main forwards the large delta unchanged")
	assert_equal(root_rng.call_count, 2, "two victories allocate exactly two root Loot seeds")
	assert_equal(_created_loot_rngs.size(), 2, "each victory gets its own per-victory Loot RNG object")
	assert_true(_created_loot_rngs[0] != _created_loot_rngs[1], "per-victory Loot RNG objects are isolated")
	assert_equal(inventory.get_count(), 4, "two elite victories collect all four generated drops")
	assert_equal(
		_instance_ids(inventory.get_items()),
		[
			"runtime-1-1-9-0",
			"runtime-1-1-9-1",
			"runtime-2-2-9-0",
			"runtime-2-2-9-1",
		],
		"Inventory preserves Session event and drop order"
	)
	assert_equal(
		panel.get_inventory_view_instance_ids(),
		[
			"runtime-2-2-9-1",
			"runtime-2-2-9-0",
			"runtime-1-1-9-1",
			"runtime-1-1-9-0",
		],
		"collector completes before the open EquipmentPanel refreshes newest-first"
	)
	assert_equal(
		int(panel.get("_inventory_render_revision")),
		inventory_revision_before + 1,
		"same-frame multi-victory Loot rebuilds InventoryList once"
	)
	assert_equal(
		int(panel.get("_loadout_render_revision")),
		loadout_revision_before,
		"same-frame Loot does not rebuild unchanged LoadoutList"
	)
	assert_equal(bridge.get_session_event_cursor(), 2, "bridge cursor reaches the newest Session event")
	assert_equal(bridge.get_pending_result_count(), 0, "collector drains bridge results in the same frame")
	assert_equal(main.get_runtime_error(), "", "successful large-delta collection reports no runtime error")

	var first_snapshot := _item_snapshots(inventory.get_items())
	main._process(0.0)
	assert_equal(root_rng.call_count, 2, "cursor replay consumes no additional root Loot seed")
	assert_equal(inventory.get_count(), 4, "cursor replay creates no duplicate equipment")
	assert_equal(_item_snapshots(inventory.get_items()), first_snapshot, "idempotent replay preserves fixed drop attributes")
	assert_equal(
		int(panel.get("_inventory_render_revision")),
		inventory_revision_before + 1,
		"idempotent Main frame does not rebuild InventoryList again"
	)
	assert_equal(
		int(panel.get("_loadout_render_revision")),
		loadout_revision_before,
		"idempotent Main frame does not rebuild LoadoutList"
	)
	_free_main(main)


func _test_non_victories_do_not_allocate_loot_rng() -> void:
	_created_loot_rngs.clear()
	var fake = FakeRuntimeSession.new()
	fake.queue_battle_finished(1, 9, "defeat")
	fake.queue_battle_finished(2, 9, "timeout")
	var fixture := _new_main_fixture(fake, [7101])
	var main = fixture["main"]
	main._process(30.0)
	assert_equal(fixture["root_rng"].call_count, 0, "defeat and timeout allocate no root Loot seed")
	assert_equal(_created_loot_rngs.size(), 0, "defeat and timeout create no per-victory Loot RNG")
	assert_true(fixture["inventory"].is_empty(), "defeat and timeout add no equipment")
	assert_equal(fixture["bridge"].get_session_event_cursor(), 2, "non-victory events still advance the idempotency cursor")
	assert_equal(main.get_runtime_error(), "", "valid non-victory events are not runtime errors")
	_free_main(main)


func _test_runtime_failure_is_visible_without_stopping_session() -> void:
	_created_loot_rngs.clear()
	var fake = FakeRuntimeSession.new()
	fake.state["phase"] = "battle"
	fake.queue_battle_finished(1, 999, "victory")
	var fixture := _new_main_fixture(fake, [7201])
	var main = fixture["main"]
	main._process(1.0)
	assert_contains(main.get_runtime_error(), "Stage 999", "loot failure is retained as visible diagnosis")
	assert_true((main.get_node("%RuntimeError") as Label).visible, "runtime failure label is visible")
	assert_contains((main.get_node("%RuntimeError") as Label).text, "Stage 999", "runtime failure label includes the cause")
	assert_equal(fake.state["phase"], "battle", "loot failure does not force Session technical stop")
	assert_equal(fixture["root_rng"].call_count, 0, "preflight failure allocates no root Loot seed")
	assert_true(fixture["inventory"].is_empty(), "failed LootResult cannot partially enter Inventory")
	_free_main(main)


func _new_main_fixture(fake: FakeRuntimeSession, root_seeds: Array) -> Dictionary:
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior"
	)
	var equipment_repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var loadout = EquipmentLoadoutScript.new()
	var inventory = EquipmentInventoryScript.new()
	var slot_enhancement_state = SlotEnhancementStateScript.new(
		_configs["equipment_slots"]
	)
	var aggregator = EquipmentStatAggregatorScript.new(
		equipment_repository, affix_repository, slot_enhancement_state
	)
	var equipment_generator = EquipmentGeneratorScript.new(
		equipment_repository, affix_repository
	)
	var equipment_manager = EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": equipment_repository,
		}
	)
	var combat_math = CombatMathScript.new(_configs["core_stats"])
	var comparison_service = EquipmentComparisonServiceScript.new(
		{
			"character_state": character,
			"equipment_loadout": loadout,
			"equipment_repository": equipment_repository,
			"affix_repository": affix_repository,
			"equipment_stat_aggregator": aggregator,
			"slot_enhancement_state": slot_enhancement_state,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_math": combat_math,
		}
	)
	var root_rng = ScriptedSeedRNGScript.new(root_seeds)
	var stage_repository = StageRepositoryScript.new(_configs["stages"])
	var loot_repository = LootRepositoryScript.new(_configs["loot"])
	var loot_generator = LootGeneratorScript.new(
		{
			"loot_repository": loot_repository,
			"equipment_repository": equipment_repository,
			"equipment_generator": equipment_generator,
			"stage_repository": stage_repository,
			"root_loot_seed_stream": root_rng,
			"loot_rng_factory": Callable(self, "_create_common_loot_rng"),
			"instance_id_factory": Callable(self, "_stable_instance_id"),
		}
	)
	var bridge = SessionLootBridgeScript.new(
		{"session_controller": fake, "loot_generator": loot_generator}
	)
	var collector = LootInventoryCollectorScript.new(
		{
			"session_loot_bridge": bridge,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": equipment_repository,
		}
	)
	var main = _main_scene.instantiate()
	assert_true(
		main.configure_for_testing(
			{
				"character_state": character,
				"session_controller": fake,
				"stage_repository": stage_repository,
				"core_stats": _configs["core_stats"],
				"progression": _configs["progression"],
				"equipment": _configs["equipment"],
				"equipment_slots": _configs["equipment_slots"],
				"affixes": _configs["affixes"],
				"loot": _configs["loot"],
				"professions": _configs["professions"],
				"stages": _configs["stages"],
				"combat_runtime": _configs["combat_runtime"],
				"session_runtime": _configs["session_runtime"],
				"skills": _configs["skills"],
				"log_formatter": CombatLogFormatterScript.new(_configs["skills"]),
				"combat_math": combat_math,
				"equipment_repository": equipment_repository,
				"affix_repository": affix_repository,
				"equipment_loadout": loadout,
				"equipment_stat_aggregator": aggregator,
				"slot_enhancement_state": slot_enhancement_state,
				"equipment_generator": equipment_generator,
				"equipment_inventory": inventory,
				"equipment_manager": equipment_manager,
				"equipment_comparison_service": comparison_service,
				"session_rng": ScriptedSeedRNGScript.new([8001]),
				"root_loot_seed_stream": root_rng,
				"loot_repository": loot_repository,
				"loot_generator": loot_generator,
				"session_loot_bridge": bridge,
				"loot_inventory_collector": collector,
				"debug_tools_enabled": false,
			}
		),
		"M3-06 Main fixture configures before Ready"
	)
	_add_main(main)
	assert_true(main.is_runtime_ready(), "M3-06 Main fixture initializes")
	assert_equal(main.get_initialization_error(), "", "M3-06 Main fixture reports no initialization error")
	return {
		"main": main,
		"inventory": inventory,
		"loadout": loadout,
		"root_rng": root_rng,
		"bridge": bridge,
	}


func _create_common_loot_rng(seed_value: int):
	var rng = ScriptedRNGScript.new(
		[0.0, 0.0, 0.10, 0.25, 0.25, 0.10], seed_value
	)
	_created_loot_rngs.append(rng)
	return rng


func _stable_instance_id(
	source_sequence: int, battle_serial: int, stage_number: int, drop_index: int
) -> String:
	return "runtime-%d-%d-%d-%d" % [
		source_sequence, battle_serial, stage_number, drop_index
	]


func _instance_ids(items: Array) -> Array[String]:
	var result: Array[String] = []
	for item in items:
		result.append(String(item.instance_id))
	return result


func _item_snapshots(items: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in items:
		result.append(item.to_dictionary())
	return result


func _add_main(main) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(main)
	main.set_process(false)


func _free_main(main) -> void:
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()


func _cleanup_persistence_paths(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		for candidate in [path, path + ".replace_old"]:
			if FileAccess.file_exists(candidate):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
