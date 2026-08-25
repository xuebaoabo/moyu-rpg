extends "res://tests/support/test_suite.gd"

const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootResultScript = preload("res://scripts/loot/loot_result.gd")
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveServiceScript = preload("res://scripts/save/save_service.gd")

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"

var _main_scene: PackedScene
var _clock_unix: int = 0
var _path_serial: int = 0


class FailingSaveService:
	extends RefCounted

	func save_runtime(_runtime: Dictionary, _saved_at_unix: int = -1) -> Dictionary:
		return {
			"success": false,
			"status": SaveServiceScript.STATUS_FAILED,
			"error": SaveServiceScript.ERROR_FILE_WRITE_FAILED,
			"message": "injected persistence failure",
		}


func run() -> void:
	_main_scene = load(MAIN_SCENE_PATH)
	assert_true(_main_scene != null, "formal Main Scene loads for M7-02 integration")
	if _main_scene == null:
		return
	_test_no_save_new_game_and_normal_exit()
	_test_valid_startup_restore_and_round_trip()
	_test_backup_recovery_and_unusable_save_safety()
	_test_boss_fallback_progression_restores_safe_challenge_runtime()
	_test_active_battle_save_restarts_as_safe_idle()
	_test_operation_autosaves_noops_coalescing_and_retry()
	_test_victory_save_waits_for_complete_loot_pipeline()
	_test_periodic_fallback_save()


func _test_no_save_new_game_and_normal_exit() -> void:
	var paths := _new_paths("new_game_exit")
	_clock_unix = 1000
	var main = _new_production_main(paths)
	assert_true(main.is_runtime_ready(), "missing save starts a valid production new game")
	assert_equal(
		main.get_startup_save_status(),
		SaveServiceScript.STATUS_NEW_GAME,
		"missing primary has explicit new-game status",
	)
	assert_false(FileAccess.file_exists(paths["save_path"]), "startup does not immediately save new game")
	assert_equal(main.get_startup_saved_at_unix(), 0, "new game has no loaded Offline anchor")
	_free_main(main, true)
	assert_true(FileAccess.file_exists(paths["save_path"]), "normal exit writes the first save")
	var loaded := _load_paths(paths)
	assert_equal(loaded.get("status"), SaveServiceScript.STATUS_LOADED, "exit save is loadable")
	assert_equal(loaded.get("data", {}).get("saved_at_unix"), 1000, "exit save uses the current time")
	_cleanup(paths)


func _test_valid_startup_restore_and_round_trip() -> void:
	var paths := _new_paths("startup_round_trip")
	var source := SaveRuntimeFactoryScript.new().create(true, paths)
	assert_equal(source.get("error", "missing"), "", "populated startup fixture initializes")
	if not String(source.get("error", "")).is_empty():
		_cleanup(paths)
		return
	var source_save: Dictionary = source["service"].save_runtime(
		source["runtime"], 1700000000
	)
	assert_true(source_save.get("success", false), "populated Save writes before Main startup")
	var primary_before := _read_text(paths["save_path"])

	_clock_unix = 1700000000
	var main = _new_production_main(paths)
	assert_true(main.is_runtime_ready(), "production Main restores a valid Save")
	assert_equal(main.get_startup_save_status(), SaveServiceScript.STATUS_LOADED, "primary Load status is retained")
	assert_equal(main.get_startup_saved_at_unix(), 1700000000, "startup exposes the old saved_at anchor")
	assert_equal(_read_text(paths["save_path"]), primary_before, "startup Load does not rewrite or advance saved_at")

	var restored_build: Dictionary = main.get("_save_service").build_save_data(
		main.get("_save_runtime"), 1700000000
	)
	assert_true(restored_build.get("success", false), "restored production runtime can snapshot")
	_assert_json_equal(
		restored_build.get("data"),
		source_save.get("data"),
		"Character, progression, Wallet, Equipment, enhancement and settings all restore",
	)
	_assert_safe_startup_session(main, "valid Save")
	assert_false(
		bool(main.get("_session_controller").get_state()["progression_blocked_by_boss"]),
		"current next-uncleared Boss is not misread as fallback",
	)

	_clock_unix = 1700000100
	assert_true(main.call("_save_runtime_now", "round_trip"), "restored Main can save again")
	var first_round_trip := _load_paths(paths)
	assert_equal(first_round_trip.get("data", {}).get("saved_at_unix"), 1700000100, "first new Save advances anchor")
	var first_payload: Dictionary = first_round_trip.get("data", {}).duplicate(true)
	first_payload["saved_at_unix"] = 1700000000
	_assert_json_equal(first_payload, source_save.get("data"), "Save -> Main Load -> Save preserves all long-term facts")

	_free_main(main, false)
	_clock_unix = 1700000100
	var restarted = _new_production_main(paths)
	assert_true(restarted.is_runtime_ready(), "round-trip Save restarts successfully")
	assert_equal(restarted.get_startup_saved_at_unix(), 1700000100, "restart reads the last successful anchor")
	_assert_safe_startup_session(restarted, "round-trip restart")
	_clock_unix = 1700000200
	assert_true(restarted.call("_save_runtime_now", "round_trip_second"), "restarted runtime saves again")
	var second_round_trip := _load_paths(paths)
	var second_payload: Dictionary = second_round_trip.get("data", {}).duplicate(true)
	second_payload["saved_at_unix"] = 1700000000
	_assert_json_equal(second_payload, source_save.get("data"), "second encode remains contract-identical")
	_free_main(restarted, false)
	_cleanup(paths)


func _test_backup_recovery_and_unusable_save_safety() -> void:
	var paths := _new_paths("backup_recovery")
	var source := SaveRuntimeFactoryScript.new().create(true, paths)
	assert_equal(source.get("error", "missing"), "", "backup fixture initializes")
	if not String(source.get("error", "")).is_empty():
		_cleanup(paths)
		return
	assert_true(source["service"].save_runtime(source["runtime"], 2000).get("success", false), "first backup fixture Save succeeds")
	assert_true(source["runtime"]["wallet"].add_gold(1), "backup fixture mutates before second Save")
	assert_true(source["service"].save_runtime(source["runtime"], 2001).get("success", false), "second Save creates backup")
	_write_text(paths["save_path"], "{corrupt-primary")
	_clock_unix = 2000
	var recovered = _new_production_main(paths)
	assert_true(recovered.is_runtime_ready(), "Main starts from valid backup when primary is corrupt")
	assert_equal(
		recovered.get_startup_save_status(),
		SaveServiceScript.STATUS_RECOVERED_FROM_BACKUP,
		"Main retains recovered-from-backup status",
	)
	assert_true(recovered.was_startup_recovered_from_backup(), "backup recovery flag reaches Main")
	assert_equal(recovered.get_startup_saved_at_unix(), 2000, "backup anchor is restored unchanged")
	assert_equal(int(recovered.get("_resource_wallet").get_gold()), 5000, "backup long-term Wallet state restores")
	assert_equal(_read_text(paths["save_path"]), "{corrupt-primary", "backup startup does not rewrite corrupt primary")
	_free_main(recovered, false)

	_write_text(paths["backup_path"], "{corrupt-backup")
	var primary_before := _read_text(paths["save_path"])
	var backup_before := _read_text(paths["backup_path"])
	var failed = _new_production_main(paths)
	assert_false(failed.is_runtime_ready(), "corrupt primary and backup enter safe initialization failure")
	assert_contains(failed.get_initialization_error(), "已保留原文件", "double corruption reports preservation")
	_free_main(failed, true)
	assert_equal(_read_text(paths["save_path"]), primary_before, "failed startup never overwrites primary")
	assert_equal(_read_text(paths["backup_path"]), backup_before, "failed startup never overwrites backup")
	_cleanup(paths)

	var unsupported_paths := _new_paths("unsupported")
	var unsupported_source := SaveRuntimeFactoryScript.new().create(true, unsupported_paths)
	var document: Dictionary = unsupported_source["service"].build_save_data(
		unsupported_source["runtime"], 2200
	)["data"]
	document["save_version"] = 4
	_write_text(unsupported_paths["save_path"], JSON.stringify(document))
	var unsupported_before := _read_text(unsupported_paths["save_path"])
	var unsupported_main = _new_production_main(unsupported_paths)
	assert_false(unsupported_main.is_runtime_ready(), "unsupported version without backup stops startup")
	assert_contains(unsupported_main.get_initialization_error(), "unsupported_version", "unsupported version remains explicit")
	_free_main(unsupported_main, true)
	assert_equal(_read_text(unsupported_paths["save_path"]), unsupported_before, "unsupported Save is not silently replaced")
	_cleanup(unsupported_paths)


func _test_boss_fallback_progression_restores_safe_challenge_runtime() -> void:
	var paths := _new_paths("boss_fallback_restore")
	var source := SaveRuntimeFactoryScript.new().create(false, paths)
	assert_equal(source.get("error", "missing"), "", "Boss fallback fixture initializes")
	if not String(source.get("error", "")).is_empty():
		_cleanup(paths)
		return
	var source_state = source["runtime"]["session_state"]
	source_state.current_stage_number = 8
	source_state.highest_cleared_stage = 9
	source_state.highest_stable_normal_stage = 8
	source_state.online_activity_mode = "farming"
	source_state.progression_blocked_by_boss = true
	source_state.boss_failure_stage = 10
	source_state.consecutive_boss_failures = 3
	source_state.phase = "battle"
	source_state.is_paused = false
	source_state.session_time = 321.0
	source_state.battle_serial = 7
	source_state.last_battle_seed = 12345
	source_state.pending_challenge_stage = 0
	source_state.last_combat_result = {"outcome": "defeat"}
	source_state.append_event("boss_fallback_applied", {"stage_number": 8})
	assert_true(
		source["service"].save_runtime(source["runtime"], 3500).get("success", false),
		"real Boss fallback progression saves through Save v2",
	)

	_clock_unix = 3500
	var restarted = _new_production_main(paths)
	assert_true(restarted.is_runtime_ready(), "Boss fallback Save restarts in production Main")
	var controller = restarted.get("_session_controller")
	var state: Dictionary = controller.get_state()
	assert_equal(String(state["phase"]), "idle", "Boss fallback Load starts idle")
	assert_true(bool(state["is_paused"]), "Boss fallback Load starts paused")
	assert_equal(int(state["current_stage_number"]), 8, "Load remains on the stable normal Stage")
	assert_equal(int(state["highest_cleared_stage"]), 9, "Load preserves highest cleared progression")
	assert_equal(int(state["highest_stable_normal_stage"]), 8, "Load preserves stable normal progression")
	assert_true(bool(state["progression_blocked_by_boss"]), "Load derives the Boss fallback runtime flag")
	assert_equal(int(state["consecutive_boss_failures"]), 0, "Load does not restore Boss failure count")
	assert_equal(int(state["boss_failure_stage"]), 0, "Load does not restore Boss failure Stage")
	assert_equal(int(state["pending_challenge_stage"]), 0, "Load does not restore pending challenge")
	assert_false(controller.has_active_battle(), "Boss fallback Load has no active CombatEngine")
	assert_equal(controller.get_current_combat_state(), {}, "Boss fallback Load has no CombatState")
	assert_equal(float(state["session_time"]), 0.0, "Boss fallback Load resets Session timer")
	assert_equal(int(state["battle_serial"]), 0, "Boss fallback Load resets battle serial")
	assert_equal(int(state["last_battle_seed"]), 0, "Boss fallback Load resets Session RNG fact")
	assert_equal(int(state["session_event_sequence"]), 0, "Boss fallback Load restores no old Session events")
	assert_equal(state["last_combat_result"], {}, "Boss fallback Load restores no old result")

	assert_true(controller.continue_challenge(), "derived Boss fallback allows continue challenge")
	var challenged_state: Dictionary = controller.get_state()
	var challenge_target := int(challenged_state["pending_challenge_stage"])
	assert_equal(challenge_target, 10, "challenge target is highest_cleared_stage + 1")
	assert_equal(
		String(restarted.get("_stage_repository").get_stage(challenge_target)["enemy_type_id"]),
		"boss",
		"continue challenge target is the formal next Boss",
	)
	_free_main(restarted, false)
	_cleanup(paths)


func _test_active_battle_save_restarts_as_safe_idle() -> void:
	var paths := _new_paths("active_battle")
	_clock_unix = 3000
	var active_main = _new_production_main(paths)
	var controller = active_main.get("_session_controller")
	assert_true(controller.start_auto_battle(), "active-battle fixture starts combat")
	assert_true(controller.has_active_battle(), "source Main has an active CombatEngine")
	assert_true(controller.request_profession_change("mage"), "active normal battle commits a long-term profession change")
	active_main.call("_observe_session_save_events")
	assert_true(active_main.is_save_dirty(), "active-battle long-term change marks Save dirty")
	active_main.call("_flush_deferred_save")
	assert_false(active_main.is_save_dirty(), "active-battle Save succeeds")
	var active_saved := _load_paths(paths)
	assert_equal(active_saved.get("data", {}).get("character", {}).get("profession_id"), "mage", "active-battle Save contains the committed profession")
	assert_equal(String(controller.get_state()["phase"]), "battle", "saving does not interrupt the live battle")

	var restarted = _new_production_main(paths)
	assert_true(restarted.is_runtime_ready(), "active-battle Save loads in a new Main")
	assert_equal(String(restarted.get("_character_state").profession_id), "mage", "restart restores long-term active profession")
	_assert_safe_startup_session(restarted, "active-battle Save")
	_free_main(active_main, false)
	_free_main(restarted, false)
	_cleanup(paths)


func _test_operation_autosaves_noops_coalescing_and_retry() -> void:
	var paths := _new_paths("operation_triggers")
	_clock_unix = 4000
	var main = _new_production_main(paths)
	var character = main.get("_character_state")
	var wallet = main.get("_resource_wallet")
	var inventory = main.get("_equipment_inventory")
	var generator = main.get("_equipment_generator")
	var repository = main.get("_equipment_repository")
	var serial = main.get("_equipment_instance_serial")
	assert_true(character.apply_layer_breakthrough(10, "body_refinement", 1), "operation fixture unlocks M6 features")
	assert_true(wallet.add_gold(100000), "operation fixture adds Gold")
	assert_true(wallet.add_material("equipment_essence", 10000), "operation fixture adds Equipment Essence")
	var weapon = generator.generate(serial.next_id(), repository.get_template("weapon"), 5, EquipmentRarityScript.COMMON, GameRNGScript.new(4101))
	var helmet = generator.generate(serial.next_id(), repository.get_template("helmet"), 5, EquipmentRarityScript.COMMON, GameRNGScript.new(4102))
	assert_true(inventory.add_items([weapon, helmet]), "operation fixture owns two Equipment instances")
	assert_true(main.call("_save_runtime_now", "fixture"), "operation fixture establishes an initial Save")

	var panel = main.get("_equipment_panel")
	assert_true(panel.open_panel(), "operation fixture opens EquipmentPanel")
	panel.set("_selected_kind", "inventory")
	panel.set("_selected_instance_id", String(weapon.instance_id))
	_clock_unix = 4001
	assert_true(panel.equip_selected(), "Equip succeeds through EquipmentPanel")
	panel.set("_selected_kind", "loadout")
	panel.set("_selected_slot", EquipmentSlotScript.WEAPON)
	assert_true(panel.unequip_selected(), "Unequip succeeds in the same deferred batch")
	assert_true(main.is_save_dirty(), "Equip/Unequip success marks one deferred Save")
	main.call("_flush_deferred_save")
	var coalesced := _load_paths(paths)
	assert_equal(coalesced.get("data", {}).get("saved_at_unix"), 4001, "coalesced Equipment operations save once")
	var backup_document: Dictionary = main.get("_save_service").decode_and_validate(
		_read_text(paths["backup_path"])
	)
	assert_equal(backup_document.get("data", {}).get("saved_at_unix"), 4000, "same-frame Equip/Unequip did not create an intermediate checkpoint")

	panel.set("_selected_kind", "inventory")
	panel.set("_selected_instance_id", String(helmet.instance_id))
	_clock_unix = 4002
	assert_true(panel.salvage_selected(), "Manual Salvage succeeds through formal service")
	main.call("_flush_deferred_save")
	var salvaged: Dictionary = _load_paths(paths)["data"]
	assert_false((salvaged["equipment"]["inventory_instance_ids"] as Array).has(String(helmet.instance_id)), "Manual Salvage autosave removes ownership")
	assert_equal(int(salvaged["wallet"]["materials"]["equipment_essence"]), 10001, "Manual Salvage autosave includes Essence")

	panel.set("_selected_slot", EquipmentSlotScript.WEAPON)
	_clock_unix = 4003
	assert_true(panel.enhance_selected_slot(), "Slot Enhancement succeeds through formal service")
	main.call("_flush_deferred_save")
	assert_equal(int(_load_paths(paths)["data"]["equipment"]["slot_enhancement_levels"]["weapon"]), 1, "Enhancement success autosaves new slot level")

	_clock_unix = 4004
	assert_true(panel.request_safe_common_enabled(true), "AutoSalvageSettings change succeeds")
	main.call("_flush_deferred_save")
	assert_true(bool(_load_paths(paths)["data"]["gameplay_settings"]["safe_common_enabled"]), "Settings change autosaves")
	assert_true(panel.request_safe_common_enabled(true), "same AutoSalvageSettings request is accepted as a no-op")
	assert_false(main.is_save_dirty(), "successful settings no-op does not mark Save dirty")
	main.call("_flush_deferred_save")
	assert_equal(_load_paths(paths)["data"]["saved_at_unix"], 4004, "settings no-op creates no autosave")

	_clock_unix = 4005
	var mage_index := _profession_option_index(main, "mage")
	main.call("_on_profession_selected", mage_index)
	main.call("_flush_deferred_save")
	assert_equal(_load_paths(paths)["data"]["character"]["profession_id"], "mage", "profession success autosaves")
	main.call("_on_profession_selected", mage_index)
	assert_false(main.is_save_dirty(), "same-profession no-op creates no autosave")

	character.level = 100
	character.current_exp = 0
	character.cultivation = 25000
	_clock_unix = 4006
	var breakthrough_response: Dictionary = main.get("_session_controller").request_breakthrough()
	assert_true(breakthrough_response.get("accepted", false), "eligible idle Breakthrough commits")
	main.call("_observe_session_save_events")
	main.call("_flush_deferred_save")
	assert_equal(int(_load_paths(paths)["data"]["character"]["global_layer"]), 11, "Breakthrough commit autosaves")
	var rejected_response: Dictionary = main.get("_session_controller").request_breakthrough()
	assert_false(rejected_response.get("accepted", true), "ineligible Breakthrough is rejected")
	main.call("_observe_session_save_events")
	assert_false(main.is_save_dirty(), "rejected Breakthrough creates no autosave")

	var strong_helmet = generator.generate(serial.next_id(), repository.get_template("helmet"), 54, EquipmentRarityScript.COMMON, GameRNGScript.new(4103))
	var weak_helmet = generator.generate(serial.next_id(), repository.get_template("helmet"), 1, EquipmentRarityScript.COMMON, GameRNGScript.new(4104))
	assert_true(inventory.add_items([strong_helmet]), "auto-salvage fixture adds strong equipped helmet")
	assert_true(main.get("_equipment_manager").equip(String(strong_helmet.instance_id)), "auto-salvage fixture equips comparison item")
	var loot_result = LootResultScript.new(99, 99, 1, "normal", 99, [weak_helmet])
	assert_true(main.get("_loot_inventory_collector").apply_results([loot_result]), "collector registers a formal newly-collected candidate")
	_clock_unix = 4007
	main.call("_process_auto_salvage_runtime")
	assert_false(inventory.has_item(String(weak_helmet.instance_id)), "Safe Auto Salvage actually removes dominated Common")
	assert_true(main.is_save_dirty(), "actual Auto Salvage mutation marks Save dirty")
	main.call("_flush_deferred_save")
	assert_false((_load_paths(paths)["data"]["equipment"]["inventory_instance_ids"] as Array).has(String(weak_helmet.instance_id)), "Auto Salvage autosave records final ownership")

	var gold_before_failure := int(wallet.get_gold())
	assert_true(wallet.add_gold(7), "gameplay state commits before injected Save failure")
	var real_save_service = main.get("_save_service")
	main.set("_save_service", FailingSaveService.new())
	main.call("_mark_save_dirty")
	main.call("_flush_deferred_save")
	assert_equal(int(wallet.get_gold()), gold_before_failure + 7, "Save failure never rolls back committed gameplay")
	assert_true(main.is_save_dirty(), "Save failure retains dirty state for retry")
	assert_contains(main.get_persistence_error(), "file_write_failed", "Save failure records explicit persistence error")
	main.set("_save_service", real_save_service)
	_clock_unix = 4008
	main.call("_mark_save_dirty")
	main.call("_flush_deferred_save")
	assert_false(main.is_save_dirty(), "later successful Save clears dirty state")
	assert_equal(main.get_persistence_error(), "", "successful retry clears persistence error")
	assert_equal(int(_load_paths(paths)["data"]["wallet"]["gold"]), gold_before_failure + 7, "retry persists the already committed gameplay state")
	_free_main(main, false)
	_cleanup(paths)


func _test_victory_save_waits_for_complete_loot_pipeline() -> void:
	var paths := _new_paths("victory_pipeline")
	_clock_unix = 5000
	var main = _new_production_main(paths)
	var character = main.get("_character_state")
	var inventory = main.get("_equipment_inventory")
	var manager = main.get("_equipment_manager")
	var generator = main.get("_equipment_generator")
	var repository = main.get("_equipment_repository")
	var serial = main.get("_equipment_instance_serial")
	assert_true(character.apply_layer_breakthrough(10, "body_refinement", 1), "victory fixture unlocks Auto Salvage")
	character.foundation_atk = 1000000.0
	character.foundation_hp = 1000000.0
	assert_true(main.get("_auto_salvage_service").request_safe_common_enabled(true).is_success(), "victory fixture enables Safe Auto Salvage")
	for slot in EquipmentSlotScript.all_values():
		var template_id := EquipmentSlotScript.to_id(slot)
		var item = generator.generate(serial.next_id(), repository.get_template(template_id), 54, EquipmentRarityScript.COMMON, GameRNGScript.new(5000 + slot))
		assert_true(inventory.add_items([item]), "victory fixture adds strong %s" % template_id)
		assert_true(manager.equip(String(item.instance_id)), "victory fixture equips strong %s" % template_id)
	assert_true(main.get("_session_controller").restore_progression_snapshot({
		"highest_cleared_stage": 8,
		"highest_stable_normal_stage": 8,
		"progression_complete": false,
		"selected_farming_stage_number": 0,
		"online_activity_mode": "progression",
	}), "victory fixture restores legal Stage 9 progression")
	var gold_before := int(main.get("_resource_wallet").get_gold())
	assert_true(main.get("_session_controller").start_auto_battle(), "victory fixture starts Elite encounter")
	main.call("_process", 0.1)
	var state: Dictionary = main.get("_session_controller").get_state()
	assert_true(bool(state["last_reward_settlement"].get("success", false)), "victory Reward commits")
	assert_equal(int(state["highest_cleared_stage"]), 9, "victory progression commits")
	assert_true(not main.get_last_auto_salvage_feedback().is_empty(), "Loot collection reaches Auto Salvage before autosave")
	assert_true(main.is_save_dirty(), "complete victory pipeline schedules one deferred Save")
	assert_false(FileAccess.file_exists(paths["save_path"]), "victory does not save between Reward and Loot")
	main.call("_flush_deferred_save")
	var saved: Dictionary = _load_paths(paths)["data"]
	assert_true(int(saved["wallet"]["gold"]) > gold_before, "victory Save includes Reward Wallet changes")
	assert_equal(int(saved["progression"]["highest_cleared_stage"]), 9, "victory Save includes Stage progression")
	var live_build: Dictionary = main.get("_save_service").build_save_data(main.get("_save_runtime"), 5000)
	_assert_json_equal(saved, live_build.get("data"), "victory Save matches live state after Loot and Auto Salvage")
	_free_main(main, false)
	_cleanup(paths)


func _test_periodic_fallback_save() -> void:
	var paths := _new_paths("periodic")
	_clock_unix = 6000
	var main = _new_production_main(paths, 10.0)
	main.call("_process", 9.0)
	assert_false(FileAccess.file_exists(paths["save_path"]), "periodic fallback waits for configured interval")
	main.call("_process", 1.0)
	assert_true(FileAccess.file_exists(paths["save_path"]), "periodic fallback saves at interval")
	assert_equal(main.get_last_save_result().get("trigger"), "periodic", "periodic Save reports its trigger")
	assert_equal(_load_paths(paths)["data"]["saved_at_unix"], 6000, "periodic Save uses current time")
	_free_main(main, false)
	_cleanup(paths)


func _assert_safe_startup_session(main, label: String) -> void:
	var controller = main.get("_session_controller")
	var state: Dictionary = controller.get_state()
	assert_equal(String(state["phase"]), "idle", "%s starts idle" % label)
	assert_true(bool(state["is_paused"]), "%s starts paused" % label)
	assert_false(controller.has_active_battle(), "%s has no active CombatEngine" % label)
	assert_equal(controller.get_current_combat_state(), {}, "%s has no CombatState/HP/CD" % label)
	assert_equal(int(state["consecutive_boss_failures"]), 0, "%s clears Boss streak" % label)
	assert_equal(int(state["pending_challenge_stage"]), 0, "%s clears pending challenge" % label)
	assert_equal(state["pending_breakthrough"], {}, "%s clears pending breakthrough" % label)
	assert_equal(state["last_combat_result"], {}, "%s clears last battle result" % label)
	assert_equal(float(state["session_time"]), 0.0, "%s resets Session timer" % label)
	assert_equal(int(state["battle_serial"]), 0, "%s resets battle serial" % label)


func _new_production_main(paths: Dictionary, interval: float = 3600.0):
	var main = _main_scene.instantiate()
	var overrides := paths.duplicate(true)
	overrides["debug_tools_enabled"] = false
	overrides["periodic_save_interval_seconds"] = interval
	overrides["unix_time_provider"] = Callable(self, "_current_test_unix")
	assert_true(main.configure_for_testing(overrides), "production Main accepts isolated persistence paths")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(main)
	main.set_process(false)
	return main


func _free_main(main, save_on_exit: bool) -> void:
	if not save_on_exit:
		main.set("_persistence_enabled", false)
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()


func _current_test_unix() -> int:
	return _clock_unix


func _assert_json_equal(actual: Variant, expected: Variant, message: String) -> void:
	assert_equal(JSON.stringify(actual), JSON.stringify(expected), message)


func _profession_option_index(main, profession_id: String) -> int:
	var option: OptionButton = main.get_node("%ProfessionOption")
	for index in range(option.item_count):
		if String(option.get_item_metadata(index)) == profession_id:
			return index
	return -1


func _new_paths(label: String) -> Dictionary:
	_path_serial += 1
	var suffix := "%s_%d_%d" % [label, Time.get_ticks_usec(), _path_serial]
	var paths := {
		"save_path": "res://.test_artifacts/m7_02_%s_save.json" % suffix,
		"backup_path": "res://.test_artifacts/m7_02_%s_save.bak" % suffix,
		"temporary_path": "res://.test_artifacts/m7_02_%s_save.tmp" % suffix,
		"backup_temporary_path": "res://.test_artifacts/m7_02_%s_save.bak.tmp" % suffix,
	}
	_cleanup(paths)
	return paths


func _load_paths(paths: Dictionary) -> Dictionary:
	var environment := SaveRuntimeFactoryScript.new().create(false, paths)
	assert_equal(environment.get("error", "missing"), "", "Save reader fixture initializes")
	if not String(environment.get("error", "")).is_empty():
		return {}
	return environment["service"].load_data()


func _write_text(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_true(file != null, "test can write '%s'" % path)
	if file == null:
		return
	file.store_string(value)
	file.close()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	assert_true(file != null, "test can read '%s'" % path)
	if file == null:
		return ""
	var value := file.get_as_text()
	file.close()
	return value


func _cleanup(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		_remove(path)
		_remove(path + ".replace_old")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
