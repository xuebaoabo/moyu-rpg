extends "res://tests/support/test_suite.gd"

const M11BatchBRuntimeFactoryScript = preload(
	"res://tests/support/m11_batch_b_runtime_factory.gd"
)
const RealmLayerResolverScript = preload(
	"res://scripts/cultivation/realm_layer_resolver.gd"
)
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")
const DebugCultivationServiceScript = preload(
	"res://scripts/debug/debug_cultivation_service.gd"
)

var _factory = M11BatchBRuntimeFactoryScript.new()


func run() -> void:
	_test_online_cadence_and_path_rates()
	_test_array_and_technique_normalization()
	_test_roots_inheritance_and_reset()
	_test_garden_boundaries_and_large_elapsed()
	_test_time_settlement_commit_failure_rolls_back()
	_test_alchemy_recipes_and_pills()
	_test_cultivation_contribution_and_stat_order()
	_test_debug_bridge_delegates_to_production_services()


func _test_online_cadence_and_path_rates() -> void:
	var cadence_results: Array[Dictionary] = []
	for fps in [10, 30, 60]:
		var environment := _factory.create()
		assert_equal(environment.get("error", "missing"), "", "cadence fixture loads")
		for _frame in range(fps * 60):
			var result: Dictionary = environment["time"].settle_elapsed(1.0 / fps)
			assert_true(result.get("success", false), "online cadence settlement succeeds")
		var cultivation: Dictionary = environment["cultivation"].to_dictionary()
		cadence_results.append(
			{
				"character_cultivation": environment["character"].cultivation,
				"technique": cultivation["techniques"]["body_tempering_art"],
				"garden_progress": cultivation["garden_plots"][0]["progress_seconds"],
			}
		)
	assert_equal(cadence_results[0]["character_cultivation"], 10, "body path grants 10 cultivation per minute")
	assert_equal(cadence_results[0]["technique"]["insight"], 6, "favored body technique banks integer insight")
	for index in range(1, cadence_results.size()):
		assert_equal(cadence_results[index]["character_cultivation"], cadence_results[0]["character_cultivation"], "10/30/60 FPS cultivation matches")
		assert_equal(cadence_results[index]["technique"], cadence_results[0]["technique"], "10/30/60 FPS technique state matches")
		assert_approx(float(cadence_results[index]["garden_progress"]), float(cadence_results[0]["garden_progress"]), "10/30/60 FPS garden progress matches", 0.00001)

	var switched := _factory.create()
	assert_true(switched["time"].settle_elapsed(60.0).get("success", false), "pre-switch minute settles")
	assert_true(switched["gameplay"].request_select_path("dao_comprehension").get("success", false), "dao path selection succeeds")
	assert_true(switched["time"].settle_elapsed(60.0).get("success", false), "post-switch minute settles")
	assert_equal(switched["character"].cultivation, 19, "path switch affects future cultivation only")
	var switched_state: Dictionary = switched["cultivation"].to_dictionary()
	assert_equal(switched_state["techniques"]["body_tempering_art"]["insight"], 12, "dao insight x1.2 applies only after switch")
	assert_approx(switched["rules"].profession_path_multiplier(switched_state), 1.2, "dao profession path multiplier is configured")
	assert_approx(switched["contribution_calculator"].profession_exp_multiplier(switched_state), 1.212, "path and technique profession multipliers compose")


func _test_array_and_technique_normalization() -> void:
	var environment := _factory.create()
	assert_true(environment["wallet"].add_gold(1000), "array fixture receives Gold")
	var upgrade: Dictionary = environment["gameplay"].request_upgrade_array()
	assert_true(upgrade.get("success", false), "array upgrade succeeds")
	assert_equal(upgrade.get("gold_cost"), 500, "array level 0 cost comes from config")
	assert_equal(environment["wallet"].get_gold(), 500, "array upgrade spends Gold atomically")
	assert_equal(environment["cultivation"].to_dictionary()["spirit_gathering_array_level"], 1, "array level commits")
	var insufficient := _factory.create()
	var insufficient_state: Dictionary = insufficient["cultivation"].to_dictionary()
	var insufficient_wallet: Dictionary = insufficient["wallet"].to_dictionary()
	assert_false(insufficient["gameplay"].request_upgrade_array().get("success", false), "array upgrade rejects insufficient Gold")
	assert_equal(insufficient["cultivation"].to_dictionary(), insufficient_state, "failed array upgrade preserves level")
	assert_equal(insufficient["wallet"].to_dictionary(), insufficient_wallet, "failed array upgrade preserves Wallet")
	var capped_environment := _factory.create()
	var capped_array: Dictionary = capped_environment["cultivation"].to_dictionary()
	capped_array["spirit_gathering_array_level"] = 5
	assert_true(capped_environment["cultivation"].restore_snapshot(capped_array), "array cap fixture restores")
	assert_true(capped_environment["wallet"].add_gold(100000), "array cap fixture receives Gold")
	var capped_wallet: Dictionary = capped_environment["wallet"].to_dictionary()
	assert_false(capped_environment["gameplay"].request_upgrade_array().get("success", false), "mortal realm array cap rejects level 6")
	assert_equal(capped_environment["wallet"].to_dictionary(), capped_wallet, "array cap rejection spends no Gold")

	var rules = environment["rules"]
	assert_equal(rules.insight_requirement(1), 2000, "inheritance level 1 requirement is configured")
	assert_equal(rules.insight_requirement(2), 2140, "level 2 requirement rounds configured formula")
	var normalized: Dictionary = rules.normalize_technique_growth({"level": 0, "insight": 0}, 7000, 4)
	assert_equal(normalized["state"]["level"], 3, "large insight crosses multiple levels without per-second loops")
	assert_equal(normalized["state"]["insight"], 570, "multi-level insight remainder is exact")
	var capped: Dictionary = rules.normalize_technique_growth({"level": 1, "insight": 0}, 999999, 1)
	assert_equal(capped["state"]["level"], 1, "global layer caps technique level")
	assert_equal(capped["state"]["insight"], 2140, "cap banks at most the next requirement")
	assert_true(capped["insight_discarded"] > 0, "excess cap insight is discarded")


func _test_roots_inheritance_and_reset() -> void:
	var environment := _factory.create()
	_set_global_layer(environment, 5)
	assert_equal(environment["gameplay"].snapshot()["available_root_points"], 4, "root budget follows global layer")
	var root_before: Dictionary = environment["cultivation"].to_dictionary()
	assert_false(environment["gameplay"].request_allocate_root("metal", 5).get("success", false), "root allocation rejects budget overflow")
	assert_equal(environment["cultivation"].to_dictionary(), root_before, "invalid root allocation changes no state")
	assert_false(environment["gameplay"].request_select_study_technique("metal_spirit_art").get("success", false), "unqualified inheritance study target is rejected")
	assert_equal(environment["cultivation"].to_dictionary(), root_before, "invalid study target changes no state")
	assert_true(environment["gameplay"].request_allocate_root("metal", 2).get("success", false), "metal allocation succeeds")
	var cultivation: Dictionary = environment["cultivation"].to_dictionary()
	assert_equal(environment["rules"].effective_root_level(cultivation, "metal"), 3, "effective root includes base level")
	assert_true(environment["rules"].is_technique_qualified(cultivation, "metal_spirit_art"), "effective root 3 qualifies inheritance")
	var techniques: Dictionary = cultivation["techniques"].duplicate(true)
	techniques["metal_spirit_art"] = {"level": 1, "insight": 321}
	cultivation["techniques"] = techniques
	assert_true(environment["cultivation"].restore_snapshot(cultivation), "learned inheritance fixture restores")
	assert_true(environment["gameplay"].request_equip_inheritance(0, "metal_spirit_art").get("success", false), "qualified learned inheritance equips")
	assert_false(environment["gameplay"].request_equip_inheritance(1, "metal_spirit_art").get("success", false), "duplicate inheritance equip is rejected")
	assert_true(environment["gameplay"].request_select_study_technique("metal_spirit_art").get("success", false), "qualified inheritance becomes study target")
	assert_true(environment["wallet"].add_gold(2500), "root reset fixture receives configured Gold")
	var reset: Dictionary = environment["gameplay"].request_reset_roots()
	assert_true(reset.get("success", false), "root reset succeeds outside battle")
	assert_equal(reset.get("gold_cost"), 2500, "root reset cost is 500 per global layer")
	var after: Dictionary = environment["cultivation"].to_dictionary()
	assert_equal(after["spiritual_root_allocations"]["metal"], 0, "root reset clears allocation")
	assert_equal(after["equipped_inheritance_technique_ids"][0], null, "root reset unequips invalid inheritance")
	assert_equal(after["selected_study_technique_id"], "body_tempering_art", "root reset falls back to path favored basic technique")
	assert_equal(after["techniques"]["metal_spirit_art"], {"level": 1, "insight": 321}, "root reset retains technique progress")

	var active_probe := ActiveBattleProbe.new()
	active_probe.active = true
	var active_environment := _factory.create({"active_battle_probe": Callable(active_probe, "has_active_battle")})
	_set_global_layer(active_environment, 3)
	assert_true(active_environment["gameplay"].request_allocate_root("wood", 1).get("success", false), "active reset fixture allocates root")
	assert_true(active_environment["wallet"].add_gold(1500), "active reset fixture receives Gold")
	var before_wallet: Dictionary = active_environment["wallet"].to_dictionary()
	var before_state: Dictionary = active_environment["cultivation"].to_dictionary()
	assert_false(active_environment["gameplay"].request_reset_roots().get("success", false), "root reset rejects active battle")
	assert_equal(active_environment["wallet"].to_dictionary(), before_wallet, "active-battle rejection preserves Wallet")
	assert_equal(active_environment["cultivation"].to_dictionary(), before_state, "active-battle rejection preserves roots")


func _test_garden_boundaries_and_large_elapsed() -> void:
	var environment := _factory.create()
	assert_false(environment["alchemy"].is_plot_unlocked(1), "plot 2 is locked before layer 10")
	_set_global_layer(environment, 10)
	assert_true(environment["alchemy"].is_plot_unlocked(1), "plot 2 unlocks through formal feature gate")
	assert_false(environment["alchemy"].is_plot_unlocked(2), "plot 3 remains locked before layer 19")
	_set_global_layer(environment, 19)
	assert_true(environment["alchemy"].is_plot_unlocked(2), "plot 3 unlocks through formal feature gate")

	var exact := _factory.create()
	var exact_seconds := 1800.0 / 1.02
	assert_true(exact["time"].settle_elapsed(exact_seconds).get("success", false), "exact crop cycle settles")
	assert_equal(exact["wallet"].get_material("spirit_gathering_herb"), 1, "exact cycle harvests one herb")
	assert_approx(exact["cultivation"].to_dictionary()["garden_plots"][0]["progress_seconds"], 0.0, "exact cycle leaves zero progress", 0.00001)

	var large := _factory.create()
	assert_true(large["time"].settle_elapsed(exact_seconds * 100000.0).get("success", false), "large elapsed garden settlement completes in one call")
	assert_equal(large["wallet"].get_material("spirit_gathering_herb"), 100000, "large elapsed harvest uses O(1) cycle calculation")
	var state: Dictionary = large["cultivation"].to_dictionary()
	state["garden_plots"][0]["progress_seconds"] = 10.0
	assert_true(large["cultivation"].restore_snapshot(state), "crop switch progress fixture restores")
	assert_false(large["alchemy"].request_select_crop(0, "body_tempering_flower", false).get("success", false), "crop switch requires discard confirmation")
	assert_true(large["alchemy"].request_select_crop(0, "body_tempering_flower", true).get("success", false), "confirmed crop switch succeeds")
	assert_equal(large["cultivation"].to_dictionary()["garden_plots"][0], {"crop_id": "body_tempering_flower", "progress_seconds": 0.0}, "confirmed switch resets old progress")


func _test_time_settlement_commit_failure_rolls_back() -> void:
	var environment := _factory.create()
	var character_before: Dictionary = environment["character"].to_dictionary()
	var cultivation_before: Dictionary = environment["cultivation"].to_dictionary()
	var wallet_before: Dictionary = environment["wallet"].to_dictionary()
	var remainder_before: Dictionary = environment["time"].runtime_remainder_snapshot()
	environment["time"].set("_wallet", FailingCommitWallet.new(environment["wallet"]))
	var result: Dictionary = environment["time"].settle_elapsed(1800.0)
	assert_false(result.get("success", false), "Wallet commit failure rejects the whole elapsed settlement")
	assert_equal(result.get("error"), "wallet_commit_failed", "elapsed settlement reports its failing commit boundary")
	assert_equal(environment["character"].to_dictionary(), character_before, "failed elapsed settlement rolls back Character cultivation")
	assert_equal(environment["cultivation"].to_dictionary(), cultivation_before, "failed elapsed settlement rolls back technique and garden state")
	assert_equal(environment["wallet"].to_dictionary(), wallet_before, "failed elapsed settlement preserves Wallet")
	assert_equal(environment["time"].runtime_remainder_snapshot(), remainder_before, "failed elapsed settlement does not consume fractional remainders")


func _test_alchemy_recipes_and_pills() -> void:
	var insufficient_recipe := _factory.create()
	var insufficient_before: Dictionary = insufficient_recipe["wallet"].to_dictionary()
	assert_false(insufficient_recipe["alchemy"].request_craft("cultivation_pill_recipe").get("success", false), "recipe rejects insufficient ingredients")
	assert_equal(insufficient_recipe["wallet"].to_dictionary(), insufficient_before, "ingredient rejection preserves the entire Wallet")
	var gated_recipe := _factory.create()
	assert_true(gated_recipe["wallet"].add_material("body_tempering_flower", 2), "root-gated recipe fixture seeds first ingredient")
	assert_true(gated_recipe["wallet"].add_material("spirit_gathering_herb", 1), "root-gated recipe fixture seeds second ingredient")
	var gated_before: Dictionary = gated_recipe["wallet"].to_dictionary()
	assert_false(gated_recipe["alchemy"].request_craft("body_tempering_pill_recipe").get("success", false), "recipe rejects unmet root requirement")
	assert_equal(gated_recipe["wallet"].to_dictionary(), gated_before, "root-gate rejection preserves ingredients")

	for recipe_id in ["cultivation_pill_recipe", "body_tempering_pill_recipe", "bone_forging_pill_recipe", "insight_pill_recipe"]:
		var environment := _factory.create()
		_set_global_layer(environment, 6)
		var recipe: Dictionary = environment["rules"].get_recipe(recipe_id)
		var root_value: Variant = recipe.get("required_root_id")
		if root_value != null:
			assert_true(environment["gameplay"].request_allocate_root(String(root_value), 2).get("success", false), "%s root gate fixture qualifies" % recipe_id)
		for ingredient in recipe["ingredients"] as Array:
			assert_true(environment["wallet"].add_material(String(ingredient["resource_id"]), int(ingredient["amount"])), "%s ingredient seeded" % recipe_id)
		var crafted: Dictionary = environment["alchemy"].request_craft(recipe_id)
		assert_true(crafted.get("success", false), "%s crafts through one Wallet delta" % recipe_id)
		assert_equal(environment["wallet"].get_material(String(recipe["output_resource_id"])), 1, "%s output commits" % recipe_id)

	var cultivation_pill := _factory.create()
	_set_global_layer(cultivation_pill, 3)
	assert_true(cultivation_pill["wallet"].add_material("cultivation_pill", 1), "cultivation pill seeded")
	assert_true(cultivation_pill["alchemy"].request_consume_pill("cultivation_pill").get("success", false), "cultivation pill consumes")
	assert_equal(cultivation_pill["character"].cultivation, 680, "cultivation pill uses configured layer formula")

	var insight_pill := _factory.create()
	_set_global_layer(insight_pill, 2)
	var insight_state: Dictionary = insight_pill["cultivation"].to_dictionary()
	insight_state["techniques"]["body_tempering_art"]["insight"] = 2100
	assert_true(insight_pill["cultivation"].restore_snapshot(insight_state), "insight pill level fixture restores")
	assert_true(insight_pill["wallet"].add_material("insight_pill", 1), "insight pill seeded")
	assert_true(insight_pill["alchemy"].request_consume_pill("insight_pill").get("success", false), "insight pill consumes with full acceptance")
	assert_equal(insight_pill["cultivation"].to_dictionary()["techniques"]["body_tempering_art"], {"level": 2, "insight": 260}, "insight pill triggers normal automatic level-up")
	var invalid_study := _factory.create()
	var invalid_state: Dictionary = invalid_study["cultivation"].to_dictionary()
	invalid_state["selected_study_technique_id"] = "metal_spirit_art"
	assert_true(invalid_study["cultivation"].restore_snapshot(invalid_state), "invalid inheritance study failure fixture restores narrow domain facts")
	assert_true(invalid_study["wallet"].add_material("insight_pill", 1), "invalid inheritance study fixture seeds pill")
	assert_false(invalid_study["alchemy"].request_consume_pill("insight_pill").get("success", false), "insight pill rejects unqualified inheritance study target")
	assert_equal(invalid_study["wallet"].get_material("insight_pill"), 1, "invalid study target consumes no pill")
	var full_bank := _factory.create()
	var full_bank_state: Dictionary = full_bank["cultivation"].to_dictionary()
	full_bank_state["techniques"]["body_tempering_art"]["insight"] = 2000
	assert_true(full_bank["cultivation"].restore_snapshot(full_bank_state), "insight bank fixture restores")
	assert_true(full_bank["wallet"].add_material("insight_pill", 1), "insight bank fixture seeds pill")
	assert_false(full_bank["alchemy"].request_consume_pill("insight_pill").get("success", false), "insight pill rejects when its full effect exceeds cap bank")
	assert_equal(full_bank["cultivation"].to_dictionary(), full_bank_state, "rejected insight pill preserves technique state")
	assert_equal(full_bank["wallet"].get_material("insight_pill"), 1, "rejected bank overflow consumes no pill")

	var permanent := _factory.create()
	for _index in range(6):
		assert_true(permanent["wallet"].add_material("body_tempering_pill", 1), "permanent pill seeded")
	for index in range(5):
		assert_true(permanent["alchemy"].request_consume_pill("body_tempering_pill").get("success", false), "permanent pill use %d stays under realm cap" % index)
	assert_false(permanent["alchemy"].request_consume_pill("body_tempering_pill").get("success", false), "sixth mortal-realm permanent pill is rejected")
	assert_equal(permanent["wallet"].get_material("body_tempering_pill"), 1, "rejected permanent pill is not consumed")

	var modified_alchemy: Dictionary = permanent["configs"]["alchemy"].duplicate(true)
	for pill in modified_alchemy["pills"] as Array:
		if pill["resource_id"] == "body_tempering_pill":
			pill["maximum_consumptions_per_major_realm"] = 2
		elif pill["resource_id"] == "bone_forging_pill":
			pill["maximum_consumptions_per_major_realm"] = 3
	var independent_caps := _factory.create({"alchemy_config": modified_alchemy})
	_set_global_layer(independent_caps, 10)
	for pill_id in ["body_tempering_pill", "bone_forging_pill"]:
		assert_true(independent_caps["wallet"].add_material(pill_id, 7), "%s independent-cap fixture seeds pills" % pill_id)
	for _index in range(4):
		assert_true(independent_caps["alchemy"].request_consume_pill("body_tempering_pill").get("success", false), "configured body pill cap allows four uses across two realms")
	assert_false(independent_caps["alchemy"].request_consume_pill("body_tempering_pill").get("success", false), "configured body pill cap rejects a fifth use")
	for _index in range(6):
		assert_true(independent_caps["alchemy"].request_consume_pill("bone_forging_pill").get("success", false), "configured bone pill cap independently allows six uses")
	assert_false(independent_caps["alchemy"].request_consume_pill("bone_forging_pill").get("success", false), "configured bone pill cap independently rejects a seventh use")


func _test_cultivation_contribution_and_stat_order() -> void:
	var environment := _factory.create({"profession_id": ""})
	_set_global_layer(environment, 3)
	var state: Dictionary = environment["cultivation"].to_dictionary()
	state["pill_consumed_counts"]["body_tempering_pill"] = 2
	state["pill_consumed_counts"]["bone_forging_pill"] = 3
	state["techniques"]["fire_spirit_art"] = {"level": 2, "insight": 0}
	state["spiritual_root_allocations"]["fire"] = 2
	state["equipped_inheritance_technique_ids"][0] = "fire_spirit_art"
	assert_true(environment["cultivation"].restore_snapshot(state), "contribution fixture restores")
	var contribution: Dictionary = environment["contribution_calculator"].calculate(state)
	assert_approx(contribution["hp_percent"], 0.02, "base body technique and permanent pills sum")
	assert_approx(contribution["defense_percent"], 0.025, "base bone technique and permanent pills sum")
	assert_approx(contribution["skill_damage"], 0.02, "base and equipped inheritance skill damage sum")
	assert_approx(contribution["profession_exp_gain"], 0.01, "base dao technique always contributes profession gain")
	var configs: Dictionary = environment["configs"]
	var stats: Dictionary = StatCalculatorScript.calculate(
		environment["character"],
		configs["core_stats"],
		configs["professions"],
		{"flat_hp": 10.0, "hp_percent": 0.1},
		{"hp_percent": 0.2},
	)
	assert_approx(stats["hp"], 171.6, "StatCalculator applies equipment before cultivation")


func _test_debug_bridge_delegates_to_production_services() -> void:
	var environment := _factory.create()
	var stats_probe := FinalStatsProbe.new()
	var service = DebugCultivationServiceScript.new(
		{
			"character_state": environment["character"],
			"cultivation_state": environment["cultivation"],
			"wallet": environment["wallet"],
			"rules": environment["rules"],
			"gameplay_service": environment["gameplay"],
			"alchemy_service": environment["alchemy"],
			"time_settlement_service": environment["time"],
			"contribution_calculator": environment["contribution_calculator"],
			"final_stats_provider": Callable(stats_probe, "provide"),
		}
	)
	assert_true(service.is_valid(), "Debug cultivation bridge validates production dependencies")
	assert_true(service.execute("path dao_comprehension").get("changed", false), "Debug path command delegates to production action")
	assert_true(service.execute("advance 60").get("changed", false), "Debug advance command delegates to production settlement")
	var snapshot: Dictionary = service.snapshot()
	assert_equal(snapshot["cultivation"]["selected_path_id"], "dao_comprehension", "Debug snapshot exposes current path")
	assert_true(snapshot.has("effective_roots") and snapshot.has("inheritance_qualification"), "Debug snapshot exposes roots and qualification")
	assert_true(snapshot.has("plot_unlocks") and snapshot.has("recipe_ids") and snapshot.has("pill_ids"), "Debug snapshot exposes garden, recipes, and pills")
	assert_true(snapshot.has("contribution") and snapshot.has("final_stats"), "Debug snapshot exposes cultivation contribution and resulting stats")


func _set_global_layer(environment: Dictionary, global_layer: int) -> void:
	var mapping: Dictionary = RealmLayerResolverScript.new(
		environment["configs"]["progression"]
	).resolve(global_layer)
	environment["character"].global_layer = global_layer
	environment["character"].major_realm = String(mapping["major_realm_id"])
	environment["character"].minor_layer = int(mapping["minor_layer"])


class ActiveBattleProbe:
	extends RefCounted

	var active := false

	func has_active_battle() -> bool:
		return active


class FinalStatsProbe:
	extends RefCounted

	func provide() -> Dictionary:
		return {"hp": 123.0, "def": 45.0}


class FailingCommitWallet:
	extends RefCounted

	var delegate

	func _init(p_delegate) -> void:
		delegate = p_delegate

	func can_apply_delta(delta: Dictionary) -> bool:
		return delegate.can_apply_delta(delta)

	func apply_delta(_delta: Dictionary) -> bool:
		return false

	func to_dictionary() -> Dictionary:
		return delegate.to_dictionary()

	func restore_snapshot(snapshot: Dictionary) -> bool:
		return delegate.restore_snapshot(snapshot)
