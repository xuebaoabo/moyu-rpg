extends "res://tests/support/test_suite.gd"

const ActiveSkillResolverScript = preload(
	"res://scripts/combat/active_skill_resolver.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload(
	"res://scripts/session/battle_session_controller.gd"
)
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const CountingSeedRNGScript = preload("res://tests/support/counting_seed_rng.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const EquipmentInstanceScript = preload(
	"res://scripts/equipment/equipment_instance.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentRarityScript = preload(
	"res://scripts/equipment/equipment_rarity.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const FeatureUnlockResolverScript = preload(
	"res://scripts/cultivation/feature_unlock_resolver.gd"
)
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LegendaryRuleActiveSetResolverScript = preload(
	"res://scripts/equipment/legendary_rule_active_set_resolver.gd"
)
const OfflineRuntimeFactoryScript = preload(
	"res://tests/support/offline_runtime_factory.gd"
)
const RewardRuntimeFactoryScript = preload(
	"res://tests/support/reward_runtime_factory.gd"
)


class OrderedLoadout:
	extends RefCounted

	var items_by_slot: Dictionary

	func _init(p_items_by_slot: Dictionary) -> void:
		items_by_slot = p_items_by_slot.duplicate()

	func get_items_by_slot() -> Dictionary:
		return items_by_slot.duplicate()


class FailingLegendaryRuleResolver:
	extends RefCounted

	func is_valid() -> bool:
		return true

	func resolve(_global_layer: int) -> Dictionary:
		return {"success": false, "error": "forced failure", "active_rule_ids": []}


class BoundaryCombatResult:
	extends RefCounted

	func to_dictionary() -> Dictionary:
		return {
			"outcome": "victory",
			"winner": "player",
			"termination_reason": "unit_died",
			"duration_seconds": 0.01,
			"average_dps": 100.0,
			"final_player_hp": 100.0,
			"final_enemy_hp": 0.0,
			"metrics": {},
		}


class BoundaryCombatEngine:
	extends RefCounted

	var finished := false
	var simulation_time := 0.0
	var active_rule_ids: Array = []

	func start_battle(
		_player_stats: Dictionary,
		_profession_id: String,
		_profession_level: int,
		_enemy,
		_skills: Variant = {},
		p_active_rule_ids: Variant = [],
		_p_active_rules: Variant = []
	) -> bool:
		if typeof(p_active_rule_ids) != TYPE_ARRAY:
			return false
		active_rule_ids = (p_active_rule_ids as Array).duplicate()
		return true

	func advance(delta_seconds: float) -> void:
		if delta_seconds <= 0.0:
			return
		simulation_time += delta_seconds
		finished = true

	func is_finished() -> bool:
		return finished

	func get_result():
		return BoundaryCombatResult.new()

	func get_state() -> Dictionary:
		return {
			"simulation_time": simulation_time,
			"active_legendary_rule_ids": active_rule_ids.duplicate(),
		}

	func get_events_since(_sequence_exclusive: int) -> Array[Dictionary]:
		return []


class RecordingCombatEngine:
	extends RefCounted

	var engine
	var records: Array

	func _init(core_stats: Dictionary, combat_runtime: Dictionary, rng, p_records: Array) -> void:
		engine = CombatEngineScript.new(core_stats, combat_runtime, rng)
		records = p_records

	func start_battle(
		player_stats: Dictionary,
		profession_id: String,
		profession_level: int,
		enemy,
		skills: Variant = {},
		active_rule_ids: Variant = [],
		active_rules: Variant = []
	) -> bool:
		var accepted: bool = engine.start_battle(
			player_stats,
			profession_id,
			profession_level,
			enemy,
			skills,
			active_rule_ids,
			active_rules,
		)
		records.append(
			{
				"accepted": accepted,
				"active_rule_ids": (active_rule_ids as Array).duplicate(),
			}
		)
		return accepted

	func run_to_completion():
		return engine.run_to_completion()


var _configs: Dictionary = {}
var _boundary_engines: Array = []
var _offline_records: Array = []


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_test_gate_inventory_dedup_and_deterministic_order()
	_test_combat_state_keeps_a_detached_snapshot()
	_test_session_preflight_and_next_encounter_snapshot()
	_test_offline_uses_the_same_resolver()


func _test_gate_inventory_dedup_and_deterministic_order() -> void:
	var environment := OfflineRuntimeFactoryScript.new().create()
	assert_equal(environment.get("error", "missing"), "", "active-set fixture loads")
	if not String(environment.get("error", "")).is_empty():
		return
	var loadout = environment["loadout"]
	var rule_ids: Array[String] = environment["affix_repository"].get_legendary_rule_ids()
	var equipped = _legendary("equipped-a", "weapon", rule_ids[0])
	equipped.locked = false
	assert_true(
		loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, equipped),
		"unlocked Legendary enters Loadout",
	)
	var locked_common = _non_legendary(
		"locked-common", "helmet", EquipmentRarityScript.COMMON, true
	)
	var locked_rare = _non_legendary(
		"locked-rare", "chest", EquipmentRarityScript.RARE, true
	)
	var locked_epic = _non_legendary(
		"locked-epic", "ring", EquipmentRarityScript.EPIC, true
	)
	for slot_and_item in [
		[EquipmentSlotScript.HELMET, locked_common],
		[EquipmentSlotScript.CHEST, locked_rare],
		[EquipmentSlotScript.RING, locked_epic],
	]:
		assert_true(
			loadout._set_item_for_transfer(int(slot_and_item[0]), slot_and_item[1]),
			"locked non-Legendary enters Loadout",
		)
	var inventory = EquipmentInventoryScript.new()
	var inventory_only = _legendary("inventory-only", "helmet", rule_ids[1])
	assert_true(inventory.add_item(inventory_only), "unequipped Legendary enters Inventory")
	var resolver = environment["legendary_rule_active_set_resolver"]
	assert_true(resolver.is_valid(), "formal active-set resolver is valid")
	var seed_probe = CountingSeedRNGScript.new(713)
	var sealed_result: Dictionary = resolver.resolve(27)
	assert_true(sealed_result["success"], "legal lock states resolve at layer 27")
	assert_equal(sealed_result["active_rule_ids"], [], "layer 27 keeps equipped Rule sealed")
	assert_equal(equipped.legendary_rule_id, rule_ids[0], "sealed Rule fact remains on EquipmentInstance")
	var active_result: Dictionary = resolver.resolve(28)
	assert_true(active_result["success"], "legal lock states resolve at layer 28")
	assert_equal(active_result["active_rule_ids"], [rule_ids[0]], "unlocked Legendary activates at layer 28")
	assert_false(
		active_result["active_rule_ids"].has(rule_ids[1]),
		"Inventory-only Legendary never enters the active set",
	)
	equipped.locked = true
	locked_common.locked = false
	locked_rare.locked = false
	locked_epic.locked = false
	assert_equal(
		resolver.resolve(27),
		sealed_result,
		"lock changes cannot alter the sealed Rule result",
	)
	assert_equal(
		resolver.resolve(28),
		active_result,
		"lock changes cannot alter the active Rule result",
	)
	assert_equal(seed_probe.call_count, 0, "Rule resolution consumes no seed RNG")

	var duplicate_loadout = _ordered_loadout(
		EquipmentSlotScript.all_values(),
		{
			EquipmentSlotScript.WEAPON: _legendary("dupe-a", "weapon", rule_ids[3]),
			EquipmentSlotScript.HELMET: _legendary("dupe-b", "helmet", rule_ids[3]),
		},
	)
	var duplicate_resolver = _resolver_for(
		duplicate_loadout,
		environment["feature_unlock_resolver"],
		environment["affix_repository"],
	)
	assert_equal(
		duplicate_resolver.resolve(28)["active_rule_ids"],
		[rule_ids[3]],
		"duplicate equipped Rule IDs activate once",
	)

	var equipped_by_slot := {
		EquipmentSlotScript.WEAPON: _legendary("order-a", "weapon", rule_ids[7]),
		EquipmentSlotScript.RING: _legendary("order-b", "ring", rule_ids[0]),
	}
	var forward = _resolver_for(
		_ordered_loadout(EquipmentSlotScript.all_values(), equipped_by_slot),
		environment["feature_unlock_resolver"],
		environment["affix_repository"],
	).resolve(28)
	var reverse_slots: Array[int] = EquipmentSlotScript.all_values()
	reverse_slots.reverse()
	var reverse = _resolver_for(
		_ordered_loadout(reverse_slots, equipped_by_slot),
		environment["feature_unlock_resolver"],
		environment["affix_repository"],
	).resolve(28)
	assert_equal(forward, reverse, "slot Dictionary insertion order cannot change resolution")
	assert_equal(
		forward["active_rule_ids"],
		[rule_ids[0], rule_ids[7]],
		"active set follows the formal Rule configuration order",
	)


func _test_combat_state_keeps_a_detached_snapshot() -> void:
	var skill_repository = environment_skill_repository()
	var active_skills = ActiveSkillResolverScript.new(
		{
			"skill_repository": skill_repository,
			"feature_unlock_resolver": FeatureUnlockResolverScript.new(
				_configs["progression"]
			),
		}
	).resolve("warrior", 28)
	var active_rule_ids: Array[String] = ["burn_can_crit"]
	var environment := OfflineRuntimeFactoryScript.new().create()
	assert_equal(
		environment.get("error", "missing"),
		"",
		"Rule definition fixture loads",
	)
	if not String(environment.get("error", "")).is_empty():
		return
	var active_rules: Array[Dictionary] = [
		environment["affix_repository"].get_legendary_rule("burn_can_crit")
	]
	var engine = CombatEngineScript.new(
		_configs["core_stats"],
		_configs["combat_runtime"],
		GameRNGScript.new(991),
	)
	assert_true(
		engine.start_battle(
			_player_stats(),
			"warrior",
			1,
			_enemy(),
			active_skills,
			active_rule_ids,
			active_rules,
		),
		"CombatEngine accepts a preflighted active Rule snapshot",
	)
	active_rule_ids.clear()
	assert_equal(
		engine.get_state()["active_legendary_rule_ids"],
		["burn_can_crit"],
		"CombatState owns a detached encounter snapshot",
	)


func _test_session_preflight_and_next_encounter_snapshot() -> void:
	var environment := OfflineRuntimeFactoryScript.new().create()
	assert_equal(environment.get("error", "missing"), "", "Session fixture loads")
	if not String(environment.get("error", "")).is_empty():
		return
	var rules: Array[String] = environment["affix_repository"].get_legendary_rule_ids()
	var first = _generated_legendary(environment, "session-first", "weapon", 181)
	var second = _generated_legendary(environment, "session-second", "weapon", 719)
	assert_true(first != null and second != null, "valid session Legendary fixtures generate")
	if first == null or second == null:
		return
	first.legendary_rule_id = rules[0]
	first.locked = false
	second.legendary_rule_id = rules[1]
	var loadout = environment["loadout"]
	assert_true(loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, first), "unlocked first Rule equips")
	assert_true(
		_equip_locked_non_legendary_fixtures(environment, "session", 4010),
		"locked Common, Rare, and Epic session fixtures equip",
	)
	environment["character_state"].global_layer = 28
	var seed_rng = CountingSeedRNGScript.new(3109)
	_boundary_engines.clear()
	var controller = _session_controller(
		environment,
		seed_rng,
		environment["legendary_rule_active_set_resolver"],
		Callable(self, "_create_boundary_engine"),
	)
	assert_true(
		controller.start_auto_battle(),
		"Online encounter accepts unlocked Legendary and locked non-Legendary equipment",
	)
	assert_equal(
		controller.get_state()["technical_stop_reason"],
		"",
		"legal Online lock states do not trigger a technical stop",
	)
	assert_equal(seed_rng.call_count, 1, "successful encounter allocates exactly one battle seed")
	assert_equal(
		controller.get_active_encounter_metadata()["active_legendary_rule_ids_snapshot"],
		[rules[0]],
		"Session metadata freezes the encounter-start Rule set",
	)
	assert_equal(
		controller.get_current_combat_state()["active_legendary_rule_ids"],
		[rules[0]],
		"Session passes the same Rule set into combat",
	)

	assert_true(loadout._take_item_for_transfer(EquipmentSlotScript.WEAPON) == first, "first Rule unequips")
	assert_true(loadout._set_item_for_transfer(EquipmentSlotScript.WEAPON, second), "second Rule equips")
	environment["character_state"].global_layer = 27
	assert_equal(
		controller.get_current_combat_state()["active_legendary_rule_ids"],
		[rules[0]],
		"mid-encounter Loadout and layer changes do not mutate combat snapshot",
	)
	_finish_and_start_next(controller)
	assert_equal(
		controller.get_active_encounter_metadata()["active_legendary_rule_ids_snapshot"],
		[],
		"next encounter reads the newly sealed layer",
	)
	environment["character_state"].global_layer = 28
	assert_equal(
		controller.get_current_combat_state()["active_legendary_rule_ids"],
		[],
		"unlocking during the encounter does not mutate its snapshot",
	)
	_finish_and_start_next(controller)
	assert_equal(
		controller.get_active_encounter_metadata()["active_legendary_rule_ids_snapshot"],
		[rules[1]],
		"following encounter reads the current unlocked Loadout",
	)

	var rejected_seed_rng = CountingSeedRNGScript.new(3119)
	var rejected_controller = _session_controller(
		environment,
		rejected_seed_rng,
		FailingLegendaryRuleResolver.new(),
		Callable(self, "_create_boundary_engine"),
	)
	assert_false(rejected_controller.start_auto_battle(), "invalid Rule preflight rejects encounter")
	assert_equal(rejected_seed_rng.call_count, 0, "Rule preflight failure happens before battle seed allocation")
	assert_equal(
		rejected_controller.get_state()["technical_stop_reason"],
		"invalid_legendary_rule_set",
		"Rule preflight failure has a stable technical-stop reason",
	)


func _test_offline_uses_the_same_resolver() -> void:
	var environment := OfflineRuntimeFactoryScript.new().create()
	assert_equal(environment.get("error", "missing"), "", "Offline fixture loads")
	if not String(environment.get("error", "")).is_empty():
		return
	var item = _generated_legendary(environment, "offline-rule", "weapon", 1223)
	assert_true(item != null, "valid Offline Legendary fixture generates")
	if item == null:
		return
	item.locked = false
	assert_true(
		environment["loadout"]._set_item_for_transfer(EquipmentSlotScript.WEAPON, item),
		"unlocked Offline Rule fixture equips",
	)
	assert_true(
		_equip_locked_non_legendary_fixtures(environment, "offline", 5010),
		"locked Common, Rare, and Epic Offline fixtures equip",
	)
	environment["character_state"].global_layer = 28
	var expected: Dictionary = environment[
		"legendary_rule_active_set_resolver"
	].resolve(28)
	_offline_records.clear()
	environment["service"] = OfflineRuntimeFactoryScript.new().create_service(
		environment,
		{"combat_engine_factory": Callable(self, "_create_recording_engine")},
	)
	var result: Dictionary = environment["service"].settle(1700000000, 1700000060)
	assert_true(
		result.get("success", false),
		"Offline accepts unlocked Legendary and locked non-Legendary equipment",
	)
	assert_equal(
		String(result.get("error", "")),
		"",
		"legal Offline lock states do not trigger a technical failure",
	)
	assert_equal(_offline_records.size(), 1, "Offline runs one representative combat")
	if not _offline_records.is_empty():
		assert_equal(
			_offline_records[0]["active_rule_ids"],
			expected["active_rule_ids"],
			"Offline passes the shared resolver result into the same CombatEngine",
		)


func _session_controller(
	environment: Dictionary,
	seed_rng,
	legendary_rule_resolver,
	combat_engine_factory: Callable
):
	var configs: Dictionary = environment["configs"]
	var boss_repository = BossMechanicRepositoryScript.new(configs["boss_mechanics"])
	var reward_runtime: Dictionary = RewardRuntimeFactoryScript.create(configs)
	return BattleSessionControllerScript.new(
		{
			"character_state": environment["character_state"],
			"core_stats": configs["core_stats"],
			"professions": configs["professions"],
			"combat_runtime": configs["combat_runtime"],
			"session_runtime": configs["session_runtime"],
			"stage_repository": environment["stage_repository"],
			"boss_mechanic_repository": boss_repository,
			"enemy_factory": EnemyFactoryScript.new(configs["combat_runtime"], boss_repository),
			"skill_repository": environment["skill_repository"],
			"active_skill_resolver": environment["active_skill_resolver"],
			"legendary_rule_active_set_resolver": legendary_rule_resolver,
			"session_rng": seed_rng,
			"equipment_loadout": environment["loadout"],
			"equipment_stat_aggregator": environment["equipment_stat_aggregator"],
			"slot_enhancement_state": environment["slot_enhancement_state"],
			"cultivation_state": environment["cultivation_state"],
			"cultivation_contribution_calculator": environment[
				"cultivation_contribution_calculator"
			],
			"reward_settlement_service": reward_runtime["settlement_service"],
			"combat_engine_factory": combat_engine_factory,
		}
	)


func _finish_and_start_next(controller) -> void:
	controller.advance(0.01)
	assert_equal(controller.get_state()["phase"], "intermission", "finished encounter enters intermission")
	controller.advance(float(_configs["session_runtime"]["encounter_transition_seconds"]))
	assert_equal(controller.get_state()["phase"], "battle", "next encounter starts after transition")


func _create_boundary_engine(_core_stats: Dictionary, _combat_runtime: Dictionary, _rng):
	var engine = BoundaryCombatEngine.new()
	_boundary_engines.append(engine)
	return engine


func _create_recording_engine(core_stats: Dictionary, combat_runtime: Dictionary, rng):
	return RecordingCombatEngine.new(core_stats, combat_runtime, rng, _offline_records)


func _generated_legendary(
	environment: Dictionary, instance_id: String, template_id: String, seed_value: int
):
	return _generated_equipment(
		environment,
		instance_id,
		template_id,
		EquipmentRarityScript.LEGENDARY,
		seed_value,
	)


func _generated_equipment(
	environment: Dictionary,
	instance_id: String,
	template_id: String,
	rarity: int,
	seed_value: int
):
	return environment["equipment_generator"].generate(
		instance_id,
		environment["equipment_repository"].get_template(template_id),
		28,
		rarity,
		GameRNGScript.new(seed_value),
	)


func _equip_locked_non_legendary_fixtures(
	environment: Dictionary, prefix: String, seed_base: int
) -> bool:
	var definitions := [
		{
			"slot": EquipmentSlotScript.HELMET,
			"template_id": "helmet",
			"rarity": EquipmentRarityScript.COMMON,
		},
		{
			"slot": EquipmentSlotScript.CHEST,
			"template_id": "chest",
			"rarity": EquipmentRarityScript.RARE,
		},
		{
			"slot": EquipmentSlotScript.RING,
			"template_id": "ring",
			"rarity": EquipmentRarityScript.EPIC,
		},
	]
	for index in range(definitions.size()):
		var definition: Dictionary = definitions[index]
		var item = _generated_equipment(
			environment,
			"%s-%s" % [prefix, String(definition["template_id"])],
			String(definition["template_id"]),
			int(definition["rarity"]),
			seed_base + index,
		)
		if item == null:
			return false
		item.locked = true
		if not environment["loadout"]._set_item_for_transfer(
			int(definition["slot"]), item
		):
			return false
	return true


func environment_skill_repository():
	return preload("res://scripts/combat/skill_repository.gd").new(_configs["skills"])


func _resolver_for(loadout, feature_unlock, affix_repository):
	return LegendaryRuleActiveSetResolverScript.new(
		{
			"equipment_loadout": loadout,
			"feature_unlock_resolver": feature_unlock,
			"affix_repository": affix_repository,
		}
	)


func _ordered_loadout(slot_order: Array[int], equipped_by_slot: Dictionary):
	var items_by_slot: Dictionary = {}
	for slot in slot_order:
		items_by_slot[slot] = equipped_by_slot.get(slot)
	return OrderedLoadout.new(items_by_slot)


static func _legendary(instance_id: String, template_id: String, rule_id: String):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		EquipmentRarityScript.LEGENDARY,
		{},
		[],
		rule_id,
		true,
	)


static func _non_legendary(
	instance_id: String, template_id: String, rarity: int, locked: bool
):
	return EquipmentInstanceScript.new(
		instance_id,
		template_id,
		1,
		rarity,
		{},
		[],
		"",
		locked,
	)


static func _player_stats() -> Dictionary:
	return {
		"hp": 100.0,
		"atk": 20.0,
		"def": 5.0,
		"aps": 1.0,
		"crit_rate": 0.0,
		"crit_damage_multiplier": 1.5,
		"penetration": 0.0,
		"haste": 0.0,
		"skill_damage_multiplier": 1.0,
		"burn_damage_multiplier": 1.0,
		"basic_attack_damage_multiplier": 1.0,
		"boss_damage_multiplier": 1.0,
		"full_hp_damage_multiplier": 1.0,
		"low_hp_damage_multiplier": 1.0,
		"low_hp_damage_activation_ratio": 0.0,
		"crit_heal_max_hp_ratio": 0.0,
		"crit_heal_internal_cooldown_seconds": 0.0,
		"profession_parameters": {},
	}


static func _enemy() -> Dictionary:
	return {
		"unit_id": "enemy",
		"stage_number": 1,
		"enemy_type_id": "normal",
		"max_hp": 100.0,
		"current_hp": 100.0,
		"atk": 1.0,
		"def": 0.0,
		"aps": 1.0,
	}
