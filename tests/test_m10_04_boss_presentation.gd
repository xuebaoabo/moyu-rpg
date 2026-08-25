extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BossMechanicPresenterScript = preload(
	"res://scripts/ui/boss_mechanic_presenter.gd"
)

var _mechanics: Dictionary = {}


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for mechanic_value in balance.get_config("boss_mechanics").get("mechanics", []):
		var mechanic: Dictionary = mechanic_value
		_mechanics[String(mechanic.get("id", ""))] = mechanic.duplicate(true)
	_test_five_mechanic_projections_use_detached_truth()
	_test_normal_elite_and_invalid_contracts_are_hidden()


func _test_five_mechanic_projections_use_detached_truth() -> void:
	var cases := [
		[
			101,
			"黑风头目",
			"black_wind_chieftain_fury",
			{
				"active": true,
				"phase": "stacking",
				"stacks": 2,
				"effective_atk_multiplier": 1.10,
			},
			["Boss · 黑风头目", "每10秒攻击提高5%，持续叠加。", "2层 / ATK +10%"],
		],
		[
			202,
			"腐化树王",
			"corrupted_tree_king_regeneration",
			{"active": true, "phase": "regenerating"},
			["Boss · 腐化树王", "持续再生"],
		],
		[
			303,
			"遗迹守卫",
			"ruins_guardian_overload",
			{
				"active": true,
				"phase": "fortified",
				"effective_def_multiplier": 1.50,
				"incoming_damage_multiplier": 1.0,
			},
			["Boss · 遗迹守卫", "坚甲 / DEF +50%"],
		],
		[
			404,
			"遗迹守卫",
			"ruins_guardian_overload",
			{
				"active": true,
				"phase": "overload",
				"effective_def_multiplier": 1.0,
				"incoming_damage_multiplier": 1.30,
			},
			["过载 / 受到伤害 +30%"],
		],
		[
			505,
			"深渊猎手",
			"abyss_hunter_critical_guard",
			{
				"active": true,
				"phase": "guarded",
				"stacks": 3,
				"effective_def_multiplier": 1.30,
			},
			["Boss · 深渊猎手", "3层 / DEF +30%"],
		],
		[
			606,
			"深渊看守",
			"abyss_warden_shield_cycle",
			{
				"active": true,
				"phase": "shielded",
				"shield_active": true,
				"incoming_damage_multiplier": 0.30,
			},
			["Boss · 深渊看守", "护盾开启 / 受到伤害 -70%"],
		],
		[
			707,
			"深渊看守",
			"abyss_warden_shield_cycle",
			{
				"active": true,
				"phase": "unshielded",
				"shield_active": false,
				"incoming_damage_multiplier": 1.0,
			},
			["护盾关闭"],
		],
	]
	for case_value in cases:
		var case: Array = case_value
		var mechanic_id := String(case[2])
		var mechanic_config: Dictionary = _mechanics[mechanic_id].duplicate(true)
		var stage := {
			"stage_number": int(case[0]),
			"enemy_type_id": "boss",
			"enemy_display_name_zh": String(case[1]),
		}
		var enemy := {
			"stage_number": int(case[0]),
			"enemy_type_id": "boss",
			"enemy_display_name_zh": String(case[1]),
			"boss_mechanic_id": mechanic_id,
			"boss_mechanic": mechanic_config,
		}
		var runtime: Dictionary = (case[3] as Dictionary).duplicate(true)
		runtime["boss_mechanic_id"] = mechanic_id
		runtime["mechanic_type"] = String(mechanic_config["type"])
		var stage_before := stage.duplicate(true)
		var enemy_before := enemy.duplicate(true)
		var runtime_before := runtime.duplicate(true)
		var projection: Dictionary = BossMechanicPresenterScript.create_projection(
			stage, enemy, runtime
		)
		assert_true(bool(projection.get("visible")), "valid Boss contract is visible")
		assert_equal(
			projection.get("header"),
			"Boss · %s" % String(case[1]),
			"Boss header uses the active enemy display name",
		)
		assert_equal(
			projection.get("description"),
			"机制：%s" % String(mechanic_config.get("description_zh", "")),
			"every Boss description comes from its resolved config",
		)
		var joined := "%s\n%s\n%s" % [
			projection.get("header", ""),
			projection.get("description", ""),
			projection.get("state", ""),
		]
		for expected_value in case[4]:
			assert_contains(joined, String(expected_value), "projection uses config/runtime truth")
		assert_equal(stage, stage_before, "projection does not modify Stage input")
		assert_equal(enemy, enemy_before, "projection does not modify enemy input")
		assert_equal(runtime, runtime_before, "projection does not modify runtime input")


func _test_normal_elite_and_invalid_contracts_are_hidden() -> void:
	var mechanic: Dictionary = _mechanics["abyss_hunter_critical_guard"].duplicate(true)
	var runtime := {
		"active": true,
		"boss_mechanic_id": mechanic["id"],
		"mechanic_type": mechanic["type"],
		"phase": "guarded",
		"stacks": 3,
		"effective_def_multiplier": 1.30,
	}
	for enemy_type_id in ["normal", "elite"]:
		var projection: Dictionary = BossMechanicPresenterScript.create_projection(
			{"enemy_type_id": enemy_type_id},
			{
				"enemy_type_id": enemy_type_id,
				"boss_mechanic_id": mechanic["id"],
				"boss_mechanic": mechanic,
			},
			runtime,
		)
		assert_false(bool(projection.get("visible")), "%s ignores injected mechanic data" % enemy_type_id)
		assert_equal(projection.get("header"), "", "hidden projection clears header")

	var boss_enemy := {
		"enemy_type_id": "boss",
		"enemy_display_name_zh": "深渊猎手",
		"boss_mechanic_id": mechanic["id"],
		"boss_mechanic": mechanic,
	}
	for invalid_runtime in [
		{},
		{"active": false},
		{
			"active": true,
			"boss_mechanic_id": "mismatched_id",
			"mechanic_type": mechanic["type"],
		},
	]:
		assert_false(
			bool(
				BossMechanicPresenterScript.create_projection(
					{}, boss_enemy, invalid_runtime
				).get("visible")
			),
			"incomplete or mismatched Boss presentation contract is hidden",
		)

	var fallback_enemy := boss_enemy.duplicate(true)
	fallback_enemy["enemy_display_name_zh"] = ""
	var fallback_projection: Dictionary = BossMechanicPresenterScript.create_projection(
		{"enemy_display_name_zh": "深渊猎手"}, fallback_enemy, runtime
	)
	assert_true(bool(fallback_projection.get("visible")), "formal Stage name is a safe fallback")
	assert_equal(
		fallback_projection.get("header"),
		"Boss · 深渊猎手",
		"missing active enemy display name falls back to Stage data",
	)
