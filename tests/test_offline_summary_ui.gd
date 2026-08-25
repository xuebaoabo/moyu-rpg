extends "res://tests/support/test_suite.gd"

const OfflineSummaryDialogScript = preload(
	"res://scripts/ui/offline_summary_dialog.gd"
)
const DIALOG_SCENE_PATH := "res://scenes/ui/offline_summary_dialog.tscn"

var _dialog_scene: PackedScene


func run() -> void:
	_dialog_scene = load(DIALOG_SCENE_PATH)
	assert_true(_dialog_scene != null, "Offline Summary scene loads headlessly")
	if _dialog_scene == null:
		return
	_test_zero_and_failed_results_do_not_present()
	_test_positive_result_displays_player_fields_and_cap()
	_test_no_farming_stage_explains_zero_rewards()
	_test_duration_formatting()


func _test_zero_and_failed_results_do_not_present() -> void:
	var dialog = _new_dialog()
	assert_false(
		dialog.present({"success": true, "settled_offline_seconds": 0}),
		"zero elapsed does not present Offline Summary",
	)
	assert_false(dialog.visible, "zero elapsed keeps Offline Summary hidden")
	assert_false(
		dialog.present({"success": false, "settled_offline_seconds": 60}),
		"failed Offline result does not present ordinary summary",
	)
	assert_false(dialog.visible, "failed Offline result stays hidden")
	_free_dialog(dialog)


func _test_positive_result_displays_player_fields_and_cap() -> void:
	var dialog = _new_dialog()
	var result := _sample_result()
	var original := result.duplicate(true)
	assert_true(dialog.present(result), "positive successful Offline result presents once")
	assert_true(dialog.visible, "positive Offline Summary becomes visible")
	assert_true(dialog.has_been_presented(), "dialog records its one startup presentation")
	assert_equal(dialog.get_displayed_result(), original, "dialog keeps a read-only result copy")
	var summary := String(dialog.get_node("%OfflineSummaryText").text)
	for expected_text in [
		"离线时长：2 天 3 小时 18 分钟",
		"挂机关卡：第 8 关",
		"角色经验：+123",
		"修为：+456",
		"Gold：+789",
		"职业经验：+42",
		"洞府修为：+321",
		"功法参悟：+654",
		"功法升级：+2",
		"药园收获：insight_fruit +1，spirit_gathering_herb +3",
		"获得装备数量：7",
		"保留装备数量：3",
		"自动分解装备数量：4",
		"装备精华：+16",
	]:
		assert_contains(summary, expected_text, "summary displays '%s'" % expected_text)
	for technical_field in [
		"chunks_processed",
		"estimated_victories",
		"loot_opportunities",
		"RNG",
		"anchor",
	]:
		assert_false(
			summary.contains(technical_field),
			"summary hides technical field '%s'" % technical_field,
		)
	assert_true(
		dialog.get_node("%OfflineCapNotice").visible,
		"capped Offline displays the seven-day notice",
	)
	assert_equal(
		dialog.get_node("%OfflineCapNotice").text,
		"离线收益已按最多 7 天结算",
		"cap notice uses the approved player wording",
	)
	assert_false(
		dialog.get_node("%OfflineNoFarmingNotice").visible,
		"positive farming Stage does not show no-farming explanation",
	)
	assert_false(dialog.present(result), "same dialog cannot present startup summary twice")
	(dialog.get_node("%OfflineContinueButton") as Button).emit_signal("pressed")
	assert_false(dialog.visible, "continue button only closes the summary")
	assert_equal(result, original, "present and close never mutate the source result")
	assert_equal(dialog.get_displayed_result(), original, "close keeps the displayed snapshot unchanged")
	_free_dialog(dialog)


func _test_no_farming_stage_explains_zero_rewards() -> void:
	var dialog = _new_dialog()
	var result := _sample_result()
	result.merge(
		{
			"settled_offline_seconds": 3600,
			"capped_to_7_days": false,
			"farming_stage": 0,
			"character_exp_gained": 0,
			"cultivation_gained": 0,
			"gold_gained": 0,
			"profession_exp_gained": 0,
			"equipment_generated": 0,
			"equipment_retained": 0,
			"equipment_auto_salvaged": 0,
			"equipment_essence_gained": 0,
			"cave_cultivation_gained": 600,
			"insight_generated": 375,
			"technique_levels_gained": 0,
			"harvested_materials": {"spirit_gathering_herb": 2},
		},
		true,
	)
	assert_true(dialog.present(result), "no-farming positive elapsed still presents")
	assert_contains(
		dialog.get_node("%OfflineSummaryText").text,
		"挂机关卡：无",
		"no-farming summary does not default to Stage 1",
	)
	assert_true(
		dialog.get_node("%OfflineNoFarmingNotice").visible,
		"no-farming summary shows its explanation",
	)
	assert_contains(
		dialog.get_node("%OfflineSummaryText").text,
		"洞府修为：+600",
		"no-farming summary still exposes cave growth",
	)
	assert_equal(
		dialog.get_node("%OfflineNoFarmingNotice").text,
		"尚未通关可离线刷取的普通关，本次无离线战斗收益；洞府成长照常结算",
		"no-farming explanation distinguishes combat rewards from cave growth",
	)
	assert_false(
		dialog.get_node("%OfflineCapNotice").visible,
		"uncapped no-farming result has no cap notice",
	)
	_free_dialog(dialog)


func _test_duration_formatting() -> void:
	assert_equal(
		OfflineSummaryDialogScript.format_duration(59),
		"不足 1 分钟",
		"sub-minute duration stays human readable",
	)
	assert_equal(
		OfflineSummaryDialogScript.format_duration(3600),
		"1 小时",
		"duration omits empty units",
	)
	assert_equal(
		OfflineSummaryDialogScript.format_duration(184680),
		"2 天 3 小时 18 分钟",
		"duration formats days, hours, and minutes",
	)


func _sample_result() -> Dictionary:
	return {
		"success": true,
		"settled_offline_seconds": 184680,
		"capped_to_7_days": true,
		"farming_stage": 8,
		"chunks_processed": 102,
		"estimated_victories": 999,
		"character_exp_gained": 123,
		"cultivation_gained": 456,
		"gold_gained": 789,
		"profession_exp_gained": 42,
		"cave_cultivation_gained": 321,
		"insight_generated": 654,
		"technique_levels_gained": 2,
		"harvested_materials": {
			"spirit_gathering_herb": 3,
			"insight_fruit": 1,
		},
		"loot_opportunities": 51,
		"equipment_generated": 7,
		"equipment_retained": 3,
		"equipment_auto_salvaged": 4,
		"equipment_essence_gained": 16,
	}


func _new_dialog():
	var dialog = _dialog_scene.instantiate()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(dialog)
	return dialog


func _free_dialog(dialog) -> void:
	if dialog.get_parent() != null:
		dialog.get_parent().remove_child(dialog)
	dialog.free()
