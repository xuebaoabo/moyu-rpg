extends "res://tests/support/test_suite.gd"

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const MainControllerScript = preload("res://scripts/main/main_controller.gd")
const M11BatchBRuntimeFactoryScript = preload(
	"res://tests/support/m11_batch_b_runtime_factory.gd"
)


func run() -> void:
	_test_online_ten_second_settlement_boundaries()
	await _test_production_main_cave_and_equipment_wiring()


func _test_online_ten_second_settlement_boundaries() -> void:
	var boundary_probe := SettlementProbe.new()
	var boundary_main = _new_online_clock(boundary_probe)
	boundary_main.call("_process_cultivation_time", 9.99)
	assert_equal(boundary_probe.elapsed_calls, [], "9.99 seconds does not settle early")
	boundary_main.call("_process_cultivation_time", 0.01)
	assert_equal(boundary_probe.elapsed_calls, [10.0], "10-second boundary settles once")
	boundary_main.call("_process_cultivation_time", 10.0)
	assert_equal(
		boundary_probe.elapsed_calls,
		[10.0, 10.0],
		"20-second boundary settles the next interval",
	)
	boundary_main.free()

	var large_probe := SettlementProbe.new()
	var large_main = _new_online_clock(large_probe)
	large_main.call("_process_cultivation_time", 1234.56)
	assert_equal(
		large_probe.elapsed_calls,
		[1230.0],
		"large delta submits all complete intervals once",
	)
	assert_approx(
		float(large_main.get("_online_cultivation_elapsed")),
		4.56,
		"large delta retains only the incomplete interval",
	)
	large_main.free()

	var cadence_totals: Array[float] = []
	for fps in [10, 30, 60]:
		var cadence_probe := SettlementProbe.new()
		var cadence_main = _new_online_clock(cadence_probe)
		for _frame in range(fps * 60):
			cadence_main.call("_process_cultivation_time", 1.0 / float(fps))
		var total := 0.0
		for elapsed in cadence_probe.elapsed_calls:
			total += elapsed
		cadence_totals.append(total)
		assert_equal(
			cadence_probe.elapsed_calls.size(),
			6,
			"%d FPS settles six ten-second batches" % fps,
		)
		assert_approx(
			float(cadence_main.get("_online_cultivation_elapsed")),
			0.0,
			"%d FPS leaves no completed elapsed pending" % fps,
		)
		cadence_main.free()
	assert_equal(
		cadence_totals,
		[60.0, 60.0, 60.0],
		"10/30/60 presentation cadence settles identical elapsed",
	)

	var bulk := M11BatchBRuntimeFactoryScript.new().create()
	var stepped := M11BatchBRuntimeFactoryScript.new().create()
	assert_true(
		bulk["time"].settle_elapsed(1230.0).get("success", false),
		"bulk completed elapsed settles",
	)
	for _interval in range(123):
		assert_true(
			stepped["time"].settle_elapsed(10.0).get("success", false),
			"stepped ten-second elapsed settles",
		)
	_assert_equivalent_settlement(bulk, stepped)


func _new_online_clock(probe: SettlementProbe):
	var main = MainControllerScript.new()
	main.set("_cultivation_time_settlement_service", probe)
	return main


func _assert_equivalent_settlement(bulk: Dictionary, stepped: Dictionary) -> void:
	assert_equal(
		bulk["character"].cultivation,
		stepped["character"].cultivation,
		"large elapsed and sequential batches grant equal cultivation",
	)
	assert_equal(
		bulk["wallet"].to_dictionary(),
		stepped["wallet"].to_dictionary(),
		"large elapsed and sequential batches grant equal harvests",
	)
	var bulk_cultivation: Dictionary = bulk["cultivation"].to_dictionary()
	var stepped_cultivation: Dictionary = stepped["cultivation"].to_dictionary()
	var bulk_progress := float(bulk_cultivation["garden_plots"][0]["progress_seconds"])
	var stepped_progress := float(
		stepped_cultivation["garden_plots"][0]["progress_seconds"]
	)
	bulk_cultivation["garden_plots"][0]["progress_seconds"] = 0.0
	stepped_cultivation["garden_plots"][0]["progress_seconds"] = 0.0
	assert_equal(
		bulk_cultivation,
		stepped_cultivation,
		"large elapsed and sequential batches preserve equal cultivation facts",
	)
	assert_approx(
		bulk_progress,
		stepped_progress,
		"large elapsed and sequential batches preserve equal garden progress",
	)
	var bulk_remainders: Dictionary = bulk["time"].runtime_remainder_snapshot()
	var stepped_remainders: Dictionary = stepped["time"].runtime_remainder_snapshot()
	assert_approx(
		float(bulk_remainders["cultivation"]),
		float(stepped_remainders["cultivation"]),
		"large elapsed and sequential batches preserve cultivation remainder",
	)
	assert_approx(
		float(bulk_remainders["insight_by_technique"]["body_tempering_art"]),
		float(stepped_remainders["insight_by_technique"]["body_tempering_art"]),
		"large elapsed and sequential batches preserve insight remainder",
	)


func _test_production_main_cave_and_equipment_wiring() -> void:
	var main_scene: PackedScene = load(MAIN_SCENE_PATH)
	assert_true(main_scene != null, "Batch E production Main scene loads")
	if main_scene == null:
		return
	var main = main_scene.instantiate()
	var suffix := str(Time.get_ticks_usec())
	var paths := {
		"save_path": "res://.test_artifacts/m11_batch_e_%s_save.json" % suffix,
		"backup_path": "res://.test_artifacts/m11_batch_e_%s_save.bak" % suffix,
		"temporary_path": "res://.test_artifacts/m11_batch_e_%s_save.tmp" % suffix,
		"backup_temporary_path": "res://.test_artifacts/m11_batch_e_%s_save.bak.tmp" % suffix,
	}
	_cleanup_paths(paths)
	assert_true(
		main.configure_for_testing(paths),
		"Batch E Main accepts isolated persistence paths",
	)
	main.anchor_left = 0.0
	main.anchor_top = 0.0
	main.anchor_right = 0.0
	main.anchor_bottom = 0.0
	main.position = Vector2.ZERO
	main.size = Vector2(1280.0, 720.0)
	_add_node(main)
	await _settle_frames()
	assert_true(main.is_runtime_ready(), "Batch E production Main initializes")
	if not main.is_runtime_ready():
		_free_node(main)
		_cleanup_paths(paths)
		return

	var cave = main.get("_cave_panel")
	assert_true(cave != null and cave.is_configured(), "Main owns configured CavePanel")
	assert_false(cave.visible, "Cave starts closed")
	assert_false(
		(main.get_node("%CaveButton") as Button).disabled,
		"persistent Cave entry is usable",
	)
	assert_contains(
		(main.get_node("%CultivationSummaryLine1") as Label).text,
		"每10秒",
		"Main persistent summary displays ten-second gains",
	)
	assert_contains(
		(main.get_node("%CultivationSummaryLine1") as Label).text,
		"参悟",
		"Main persistent summary displays study progress",
	)
	assert_contains(
		(main.get_node("%CultivationSummaryLine2") as Label).text,
		"聚灵阵",
		"Main persistent summary displays array level",
	)
	assert_contains(
		(main.get_node("%CultivationSummaryLine2") as Label).text,
		"药园",
		"Main persistent summary displays garden harvest progress",
	)
	assert_contains(
		(main.get_node("%OfficeCultivationValue") as Label).text,
		"每10秒",
		"Office mode also retains the persistent cultivation summary",
	)
	var main_progress := main.get_node(
		"%CultivationSettlementProgressBar"
	) as ProgressBar
	var main_progress_label := main.get_node(
		"%CultivationSettlementProgressLabel"
	) as Label
	var cave_progress := cave.get_node("%OnlineSettlementProgressBar") as ProgressBar
	var cave_progress_label := cave.get_node(
		"%OnlineSettlementProgressLabel"
	) as Label
	assert_approx(main_progress.value, 0.0, "Main settlement progress starts empty")
	assert_approx(cave_progress.value, 0.0, "Cave settlement progress starts in sync")
	main.call("_process_cultivation_time", 4.25)
	assert_approx(main_progress.value, 4.25, "Main progress continuously follows pending elapsed")
	assert_approx(cave_progress.value, 4.25, "Cave progress shares Main pending elapsed")
	assert_contains(main_progress_label.text, "4.3 / 10.0", "Main progress label exposes the current cycle")
	assert_contains(cave_progress_label.text, "4.3 / 10.0", "Cave progress label exposes the same cycle")
	main.set("_online_cultivation_elapsed", 0.0)
	main.call("_refresh_online_cultivation_progress")

	var session = main.get("_session_controller")
	var session_before: Dictionary = session.get_state()
	(main.get_node("%CaveButton") as Button).emit_signal("pressed")
	await _settle_frames()
	assert_true(cave.visible, "Main Cave entry opens the formal overlay")
	assert_contains(
		(cave.get_node("%CultivationOverviewLabel") as Label).text,
		"每10秒收益",
		"Cave cultivation page displays ten-second cultivation and insight gains",
	)
	assert_equal(
		session.get_state(), session_before,
		"opening Cave does not pause or mutate Session",
	)
	assert_equal(cave.get_tab_count(), 3, "Cave has exactly three formal pages")
	assert_equal(
		cave.get_control_counts(),
		{
			"techniques": 8,
			"roots": 5,
			"inheritance_slots": 2,
			"plots": 3,
			"recipes": 4,
			"pills": 4,
		},
		"Cave renders the exact Batch E gameplay surface",
	)
	_assert_inside_viewport(main, main.get_node("%CultivationSummaryPanel"), "Main cultivation summary")
	_assert_inside_viewport(main, main.get_node("%CaveButton"), "Main Cave button")
	_assert_inside_viewport(main, cave.get_node("%CaveModalBody"), "Cave modal body")
	var main_margin := main.get_node("MainMargin") as MarginContainer
	print(
		"Batch E 1280x720 metrics: MainMinimum=%s CavePosition=%s CaveSize=%s"
		% [
			str(main_margin.get_combined_minimum_size()),
			str((cave.get_node("%CaveModalBody") as Control).global_position),
			str((cave.get_node("%CaveModalBody") as Control).size),
		]
	)
	assert_true(
		main_margin.get_combined_minimum_size().x <= 1280.0,
		"Batch E Main minimum width fits 1280",
	)
	assert_true(
		main_margin.get_combined_minimum_size().y <= 720.0,
		"Batch E Main minimum height fits 720",
	)
	for tab_index in range(3):
		assert_true(cave.select_tab(tab_index), "Cave tab %d is selectable" % tab_index)
		await _settle_frames()
		var tab_control := cave.get_node("%CaveTabs").get_child(tab_index) as ScrollContainer
		assert_true(tab_control.visible, "Cave tab %d becomes visible" % tab_index)
		assert_true(tab_control.size.x > 0.0 and tab_control.size.y > 0.0, "Cave tab %d has usable scroll viewport" % tab_index)
	var cave_body := cave.get_node("%CaveModalBody") as Control
	var cave_size_at_1280 := cave_body.size
	main.size = Vector2(1920.0, 1080.0)
	await _settle_frames()
	_assert_inside_viewport(main, cave_body, "Cave modal body at higher resolution")
	assert_true(
		cave_body.size.x >= cave_size_at_1280.x
		and cave_body.size.y >= cave_size_at_1280.y,
		"Cave expands at higher resolution",
	)
	assert_true(
		cave_body.size.x <= 1560.0 and cave_body.size.y <= 900.0,
		"Cave respects the formal higher-resolution maximum",
	)
	main.size = Vector2(1280.0, 720.0)
	await _settle_frames()

	var cultivation_before: Dictionary = main.get("_cultivation_state").to_dictionary()
	var target_path := "bone_forging"
	assert_false(
		String(cultivation_before.get("selected_path_id", "")) == target_path,
		"path wiring fixture begins on a different path",
	)
	var path_result: Dictionary = cave.request_select_path(target_path)
	assert_true(bool(path_result.get("success", false)), "Cave path action uses production service")
	assert_equal(
		String(main.get("_cultivation_state").to_dictionary()["selected_path_id"]),
		target_path,
		"Cave service mutation reaches formal CultivationDomainState",
	)
	assert_true(main.is_save_dirty(), "Cave gameplay mutation enters formal Save dirty flow")
	assert_equal(
		session.get_state(), session_before,
		"Cave path mutation does not mutate inactive Session state",
	)
	var wallet = main.get("_resource_wallet")
	assert_true(
		wallet.apply_delta(
			{
				"gold": 500,
				"materials": {"spirit_gathering_herb": 3},
			}
		),
		"Cave UI transaction fixture receives formal Wallet resources",
	)
	var array_result: Dictionary = cave.request_upgrade_array()
	assert_true(bool(array_result.get("success", false)), "Cave array button routes to production upgrade transaction")
	assert_equal(
		int(main.get("_cultivation_state").to_dictionary()["spirit_gathering_array_level"]),
		1,
		"Cave array upgrade commits the formal long-term fact",
	)
	var study_result: Dictionary = cave.request_select_study_technique("bone_forging_art")
	assert_true(bool(study_result.get("success", false)), "Cave study action routes to production service")
	var crop_result: Dictionary = cave.request_select_crop(0, "body_tempering_flower")
	assert_true(bool(crop_result.get("success", false)), "Cave plot action routes to production alchemy service")
	var craft_result: Dictionary = cave.request_craft("cultivation_pill_recipe")
	assert_true(bool(craft_result.get("success", false)), "Cave recipe action uses atomic production craft")
	assert_equal(wallet.get_material("cultivation_pill"), 1, "crafted pill enters formal ResourceWallet")
	var cultivation_before_pill := int(main.get("_character_state").cultivation)
	var pill_result: Dictionary = cave.request_consume_pill("cultivation_pill")
	assert_true(bool(pill_result.get("success", false)), "Cave pill action uses production pill transaction")
	assert_true(
		int(main.get("_character_state").cultivation) > cultivation_before_pill,
		"Cave pill consumption reaches formal Character progression",
	)
	var root_before: Dictionary = main.get("_cultivation_state").to_dictionary()
	var root_result: Dictionary = cave.request_allocate_root("metal")
	assert_false(bool(root_result.get("success", false)), "unavailable root allocation is rejected by production rules")
	assert_equal(
		main.get("_cultivation_state").to_dictionary(),
		root_before,
		"rejected Cave root action leaves long-term state unchanged",
	)

	var combat_build := main.get_node("%CombatBuildValue") as Label
	main.call(
		"_refresh_combat_build",
		{"profession_id": "warrior", "global_layer": 1},
		{},
	)
	assert_contains(combat_build.text, "越战越勇", "Battle area displays profession passive")
	assert_contains(combat_build.text, "Skill 1", "Battle area displays primary skill")
	assert_contains(combat_build.text, "未解锁", "Battle area displays locked secondary state")
	main.call(
		"_refresh_combat_build",
		{"profession_id": "warrior", "global_layer": 19},
		{
			"simulation_time": 2.0,
			"profession_passive": {"stack_count": 1, "maximum_stacks": 10},
			"active_player_effects": {
				"skill:warrior_war_cry": {
					"skill_id": "warrior_war_cry",
					"expires_at": 8.0,
				}
			},
			"active_statuses": {
				"player:enemy:burn": {
					"status_id": "burn",
					"expires_at": 6.0,
					"config": {"display_name_zh": "灼烧"},
				}
			},
		},
	)
	assert_contains(combat_build.text, "战吼", "Battle area displays unlocked secondary skill")
	assert_contains(combat_build.text, "1 / 10 层", "Battle area displays important passive stack")
	assert_contains(combat_build.text, "Buff", "Battle area labels important player buff")
	assert_contains(combat_build.text, "灼烧", "Battle area displays important debuff")

	var equipment_panel = main.get("_equipment_panel")
	assert_true(
		equipment_panel.get_node("%RuleCodexButton") is Button,
		"Equipment exposes the Legendary Rule codex entry",
	)
	var collection = main.get("_collection_state")
	var rule_ids: Array = main.get("_affix_repository").get_legendary_rule_ids()
	assert_equal(rule_ids.size(), 8, "formal Rule codex source has exactly eight Rules")
	assert_true(collection.discover_legendary_rule(String(rule_ids[0])), "codex fixture discovers one Rule through CollectionState")
	var character = main.get("_character_state")
	var original_layer := int(character.global_layer)
	character.global_layer = 27
	var sealed_text: String = equipment_panel.get_rule_codex_text()
	assert_contains(sealed_text, "封印中", "Rule codex displays sealed global state")
	character.global_layer = 28
	var active_text: String = equipment_panel.get_rule_codex_text()
	assert_contains(active_text, "已激活", "Rule codex displays active global state")
	assert_contains(active_text, "同名", "Rule codex explains duplicate non-stacking")
	assert_contains(active_text, "已发现 1 / 8", "Rule codex follows monotonic Collection discovery")
	assert_true(equipment_panel.open_rule_codex(), "Rule codex dialog opens from production panel")
	character.global_layer = original_layer

	var settlement_service = main.get("_cultivation_time_settlement_service")
	main.call("_process_cultivation_time", 10.0)
	assert_approx(main_progress.value, 0.0, "successful ten-second settlement resets Main progress")
	assert_approx(cave_progress.value, 0.0, "successful settlement resets Cave progress in sync")
	main.set("_online_cultivation_elapsed", 0.0)
	main.set("_cultivation_time_settlement_service", FailingSettlementProbe.new())
	main.call("_process_cultivation_time", 10.0)
	assert_approx(
		float(main.get("_online_cultivation_elapsed")),
		10.0,
		"failed settlement retains the complete pending interval",
	)
	assert_approx(main_progress.value, 10.0, "failed settlement leaves Main progress full")
	assert_approx(cave_progress.value, 10.0, "failed settlement leaves Cave progress full in sync")
	main.set("_cultivation_time_settlement_service", settlement_service)

	cave.close_panel()
	assert_false(cave.visible, "Cave closes without mutating gameplay")
	main.set("_persistence_enabled", false)
	_free_node(main)
	_cleanup_paths(paths)


func _settle_frames() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	await tree.process_frame


func _assert_inside_viewport(main: Control, control: Control, label: String) -> void:
	assert_true(control != null, "%s exists" % label)
	if control == null:
		return
	var top_left := control.global_position
	var bottom_right := top_left + control.size
	assert_true(top_left.x >= -0.01 and top_left.y >= -0.01, "%s stays above left/top edges" % label)
	assert_true(bottom_right.x <= main.size.x + 0.01, "%s stays inside 1280 width" % label)
	assert_true(bottom_right.y <= main.size.y + 0.01, "%s stays inside 720 height" % label)


func _add_node(node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(node)
	if node.has_method("set_process"):
		node.set_process(false)


func _free_node(node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _cleanup_paths(paths: Dictionary) -> void:
	for path_value in paths.values():
		var path := String(path_value)
		for candidate in [path, path + ".replace_old"]:
			if FileAccess.file_exists(candidate):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


class SettlementProbe:
	extends RefCounted

	var elapsed_calls: Array[float] = []

	func settle_elapsed(elapsed_seconds: float) -> Dictionary:
		elapsed_calls.append(elapsed_seconds)
		return {"success": true, "changed": true, "error": ""}


class FailingSettlementProbe:
	extends RefCounted

	func settle_elapsed(_elapsed_seconds: float) -> Dictionary:
		return {"success": false, "changed": false, "error": "injected_failure"}
