extends "res://tests/support/test_suite.gd"

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const AutoSalvageServiceScript = preload("res://scripts/equipment/auto_salvage_service.gd")
const AutoSalvageSettingsScript = preload("res://scripts/equipment/auto_salvage_settings.gd")
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionControllerScript = preload("res://scripts/session/battle_session_controller.gd")
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const EquipmentGeneratorScript = preload("res://scripts/equipment/equipment_generator.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentInventoryScript = preload("res://scripts/equipment/equipment_inventory.gd")
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload("res://scripts/equipment/equipment_repository.gd")
const EquipmentSalvageServiceScript = preload("res://scripts/equipment/equipment_salvage_service.gd")
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const EquipmentStatAggregatorScript = preload("res://scripts/equipment/equipment_stat_aggregator.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const FeatureUnlockResolverScript = preload("res://scripts/cultivation/feature_unlock_resolver.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootGeneratorScript = preload("res://scripts/loot/loot_generator.gd")
const LootInventoryCollectorScript = preload("res://scripts/loot/loot_inventory_collector.gd")
const LootRepositoryScript = preload("res://scripts/loot/loot_repository.gd")
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const RewardRuntimeFactoryScript = preload("res://tests/support/reward_runtime_factory.gd")
const SafeCommonPolicyScript = preload("res://scripts/equipment/safe_common_auto_salvage_policy.gd")
const SessionLootBridgeScript = preload("res://scripts/loot/session_loot_bridge.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const SlotEnhancementServiceScript = preload("res://scripts/equipment/slot_enhancement_service.gd")
const SlotEnhancementStateScript = preload("res://scripts/equipment/slot_enhancement_state.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")

const NORMALIZATION_SCALE := 1000000.0
const SIMULATION_SECONDS := 30.0

var _configs: Dictionary = {}
var _combat_rng_records: Array[Dictionary] = []
var _loot_rng_records: Array[Dictionary] = []


class RecordingRNG:
	extends RefCounted

	var _rng
	var _record: Dictionary


	func _init(seed_value: int, record: Dictionary) -> void:
		_rng = GameRNGScript.new(seed_value)
		_record = record


	func next_float() -> float:
		_record["calls"] = int(_record["calls"]) + 1
		return float(_rng.next_float())


	func get_seed() -> int:
		return int(_rng.get_seed())


class RecordingSeedRNG:
	extends RefCounted

	var _rng
	var seeds: Array[int] = []


	func _init(seed_value: int) -> void:
		_rng = GameRNGScript.new(seed_value)


	func next_seed() -> int:
		var value := int(_rng.next_seed())
		seeds.append(value)
		return value


	func get_seed() -> int:
		return int(_rng.get_seed())


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	for definition in BalanceRepositoryScript.CONFIG_FILES:
		var config_id := String(definition["id"])
		_configs[config_id] = balance.get_config(config_id)
	_test_complete_m6_flow_fps_same_seed_and_large_delta()


func _test_complete_m6_flow_fps_same_seed_and_large_delta() -> void:
	var replay_30_a := _run_complete_flow(1.0 / 30.0, false)
	var replay_30_b := _run_complete_flow(1.0 / 30.0, false)
	var fps_10 := _run_complete_flow(0.1, false)
	var fps_60 := _run_complete_flow(1.0 / 60.0, false)
	var large_delta := _run_complete_flow(SIMULATION_SECONDS, true)
	_assert_snapshot_equal(replay_30_b, replay_30_a, "complete M6 same-seed replay")
	_assert_snapshot_equal(fps_10, replay_30_a, "complete M6 flow at 10 and 30 FPS")
	_assert_snapshot_equal(fps_60, replay_30_a, "complete M6 flow at 60 and 30 FPS")
	_assert_snapshot_equal(large_delta, replay_30_a, "complete M6 flow for one large delta")
	assert_true(int(replay_30_a["session_state"]["battle_serial"]) >= 2, "complete flow crosses into a later encounter")
	assert_true((replay_30_a["generated_equipment"] as Array).size() >= 2, "complete flow includes a formal Loot batch")
	assert_true(
		int(replay_30_a["auto_salvaged_count"]) >= 1,
		"complete flow performs formal Safe Common Auto Salvage: generated=%s auto=%s"
		% [str(replay_30_a["generated_equipment"]), str(replay_30_a["auto_results"])],
	)
	assert_equal(replay_30_a["slot_levels"]["weapon"], 1, "complete flow retains the active-battle +1 enhancement")
	assert_true(int(replay_30_a["wallet"]["gold"]) > 99900, "complete flow includes formal victory Gold settlement")
	assert_true(int(replay_30_a["character_state"]["current_exp"]) > 0, "complete flow includes formal Character reward growth")
	assert_equal(
		(replay_30_a["session_seed_record"] as Dictionary)["calls"],
		replay_30_a["session_state"]["start_attempt_serial"],
		"every accepted Session start attempt has one recorded seed",
	)
	assert_equal(
		(replay_30_a["root_loot_seed_record"] as Dictionary)["calls"],
		(replay_30_a["loot_rng_records"] as Array).size(),
		"every formal victory Loot batch has one root Loot seed",
	)


func _run_complete_flow(delta_seconds: float, single_advance: bool) -> Dictionary:
	_combat_rng_records = []
	_loot_rng_records = []
	var repository = EquipmentRepositoryScript.new(
		_configs["equipment"], _configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(_configs["affixes"])
	var enhancement_state = SlotEnhancementStateScript.new(_configs["equipment_slots"])
	var aggregator = EquipmentStatAggregatorScript.new(
		repository, affix_repository, enhancement_state
	)
	var character = CharacterStateScript.create_default(
		_configs["core_stats"],
		_configs["progression"],
		_configs["equipment_slots"],
		"warrior",
	)
	assert_true(
		character.apply_layer_breakthrough(10, "body_refinement", 1),
		"complete flow enters Body Refinement through CharacterState gateway",
	)
	character.foundation_hp = 1000000000.0
	character.foundation_atk = 1.0
	character.foundation_def = 1000000000.0
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var manager = EquipmentManagerScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
		}
	)
	for template_id in repository.get_template_ids():
		var equipped_main_stats := {
			"hp": 1000000.0,
			"atk": 20.0,
			"def": 1000000.0,
		}
		var equipped = EquipmentInstanceScript.new(
			"final-equipped-%s" % template_id,
			template_id,
			1,
			EquipmentRarityScript.COMMON,
			equipped_main_stats,
			[],
		)
		assert_true(inventory.add_item(equipped), "complete-flow equipped fixture enters Inventory")
		assert_true(manager.equip(equipped.instance_id), "complete-flow equipped fixture enters Loadout")

	var wallet = ResourceWalletScript.new(_configs["resources"])
	assert_true(
		wallet.apply_delta(
			{"gold": 100000, "materials": {"equipment_essence": 1000}}
		),
		"complete-flow Wallet is funded atomically",
	)
	var reward_runtime := RewardRuntimeFactoryScript.create(_configs, wallet)
	var session_rng = RecordingSeedRNG.new(76001)
	var controller = BattleSessionControllerScript.new(
		{
			"character_state": character,
			"core_stats": _configs["core_stats"],
			"professions": _configs["professions"],
			"combat_runtime": _configs["combat_runtime"],
			"session_runtime": _configs["session_runtime"],
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"enemy_factory": EnemyFactoryScript.new(_configs["combat_runtime"]),
			"skill_repository": SkillRepositoryScript.new(_configs["skills"]),
			"session_rng": session_rng,
			"combat_rng_factory": Callable(self, "_create_recording_combat_rng"),
			"reward_settlement_service": reward_runtime["settlement_service"],
			"equipment_loadout": loadout,
			"equipment_stat_aggregator": aggregator,
			"slot_enhancement_state": enhancement_state,
		}
	)
	var resolver = FeatureUnlockResolverScript.new(_configs["progression"])
	var enhancement_service = SlotEnhancementServiceScript.new(
		{
			"equipment_repository": repository,
			"feature_unlock_resolver": resolver,
			"character_state": character,
			"slot_enhancement_state": enhancement_state,
			"wallet": wallet,
		}
	)
	var root_loot_rng = RecordingSeedRNG.new(77001)
	var equipment_generator = EquipmentGeneratorScript.new(repository, affix_repository)
	var loot_generator = LootGeneratorScript.new(
		{
			"loot_repository": LootRepositoryScript.new(_configs["loot"]),
			"equipment_repository": repository,
			"equipment_generator": equipment_generator,
			"stage_repository": StageRepositoryScript.new(_configs["stages"]),
			"root_loot_seed_stream": root_loot_rng,
			"loot_rng_factory": Callable(self, "_create_recording_loot_rng"),
			"instance_id_factory": Callable(self, "_create_finalization_instance_id"),
		}
	)
	var bridge = SessionLootBridgeScript.new(
		{"session_controller": controller, "loot_generator": loot_generator}
	)
	var collector = LootInventoryCollectorScript.new(
		{
			"session_loot_bridge": bridge,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
		}
	)
	var settings = AutoSalvageSettingsScript.new()
	var salvage_service = EquipmentSalvageServiceScript.new(
		{
			"inventory": inventory,
			"loadout": loadout,
			"wallet": wallet,
			"equipment_repository": repository,
		}
	)
	var auto_service = AutoSalvageServiceScript.new(
		{
			"settings": settings,
			"feature_unlock_resolver": resolver,
			"character_state": character,
			"inventory": inventory,
			"loadout": loadout,
			"equipment_repository": repository,
			"policy": SafeCommonPolicyScript.new(repository),
			"salvage_service": salvage_service,
		}
	)
	assert_true(auto_service.request_safe_common_enabled(true).is_success(), "complete flow enables Auto Salvage through the formal gateway")
	assert_true(
		controller.start_auto_battle(),
		"complete flow starts Battle A: %s" % str(controller.get_state()),
	)
	var battle_a_before: Dictionary = controller.get_current_combat_state()
	var session_seed_count_before := int(session_rng.seeds.size())
	assert_true(enhancement_service.enhance(EquipmentSlotScript.WEAPON).is_success(), "complete flow enhances during active Battle A")
	assert_equal(controller.get_current_combat_state(), battle_a_before, "complete flow keeps Battle A CombatState unchanged")
	assert_equal(session_rng.seeds.size(), session_seed_count_before, "active-battle enhancement consumes no Session seed")

	var bridge_events: Array[Dictionary] = controller.drain_pending_combat_events()
	var generated_equipment: Array[Dictionary] = []
	var auto_results: Array[Dictionary] = []
	var pipeline_health := {
		"bridge_ok": true,
		"bridge_error_free": true,
		"collector_ok": true,
		"collector_error_free": true,
		"handoff_owned": true,
		"auto_accepted": true,
		"handoff_one_shot": true,
	}
	if single_advance:
		controller.advance(SIMULATION_SECONDS)
		bridge_events.append_array(controller.drain_pending_combat_events())
		_process_loot_runtime(
			bridge,
			collector,
			auto_service,
			inventory,
			generated_equipment,
			auto_results,
			pipeline_health,
		)
	else:
		var elapsed := 0.0
		while elapsed < SIMULATION_SECONDS - 0.000000001:
			var step := minf(delta_seconds, SIMULATION_SECONDS - elapsed)
			controller.advance(step)
			bridge_events.append_array(controller.drain_pending_combat_events())
			_process_loot_runtime(
				bridge,
				collector,
				auto_service,
				inventory,
				generated_equipment,
				auto_results,
				pipeline_health,
			)
			elapsed += step
	var phase := String(controller.get_state().get("phase", ""))
	if phase == "intermission" or phase == "revive":
		controller.advance(float(controller.get_state()["phase_time_remaining"]))
		bridge_events.append_array(controller.drain_pending_combat_events())
		_process_loot_runtime(
			bridge,
			collector,
			auto_service,
			inventory,
			generated_equipment,
			auto_results,
			pipeline_health,
		)
	for health_id in pipeline_health:
		assert_true(bool(pipeline_health[health_id]), "complete-flow pipeline health: %s" % health_id)

	var current_combat_state: Dictionary = controller.get_current_combat_state()
	assert_true(not current_combat_state.is_empty(), "complete flow ends in an active later encounter")
	var expected_stats: Dictionary = StatCalculatorScript.calculate(
		character,
		_configs["core_stats"],
		_configs["professions"],
		aggregator.aggregate(loadout),
	)
	assert_approx(
		float(current_combat_state["player"]["atk"]),
		float(expected_stats["atk"]),
		"later encounter rereads the committed SlotEnhancementState",
	)
	var auto_salvaged_count := 0
	for result in auto_results:
		for entry in result.get("entries", []):
			if String((entry as Dictionary).get("decision", "")) == "salvaged":
				auto_salvaged_count += 1
	return _normalize_variant(
		{
			"combat_state": current_combat_state,
			"combat_events": bridge_events,
			"session_state": _normalized_session_state(controller.get_state()),
			"session_events": _normalized_session_events(controller.get_session_events()),
			"character_state": character.to_dictionary(),
			"wallet": wallet.to_dictionary(),
			"inventory": _inventory_snapshot(inventory),
			"loadout": _loadout_snapshot(loadout),
			"slot_levels": enhancement_state.levels_snapshot(),
			"generated_equipment": generated_equipment,
			"auto_results": auto_results,
			"auto_salvaged_count": auto_salvaged_count,
			"session_seed_record": {
				"calls": session_rng.seeds.size(),
				"seeds": session_rng.seeds.duplicate(),
			},
			"root_loot_seed_record": {
				"calls": root_loot_rng.seeds.size(),
				"seeds": root_loot_rng.seeds.duplicate(),
			},
			"combat_rng_records": _combat_rng_records.duplicate(true),
			"loot_rng_records": _loot_rng_records.duplicate(true),
		}
	)


func _process_loot_runtime(
	bridge,
	collector,
	auto_service,
	inventory,
	generated_equipment: Array[Dictionary],
	auto_results: Array[Dictionary],
	pipeline_health: Dictionary
) -> void:
	pipeline_health["bridge_ok"] = bool(pipeline_health["bridge_ok"]) and bridge.process()
	pipeline_health["bridge_error_free"] = (
		bool(pipeline_health["bridge_error_free"])
		and bridge.drain_pending_errors().is_empty()
	)
	pipeline_health["collector_ok"] = bool(pipeline_health["collector_ok"]) and collector.process()
	pipeline_health["collector_error_free"] = (
		bool(pipeline_health["collector_error_free"])
		and collector.drain_pending_errors().is_empty()
	)
	for handoff in collector.drain_pending_newly_collected():
		for instance_id in handoff["instance_ids"]:
			var item = inventory.get_item(String(instance_id))
			pipeline_health["handoff_owned"] = (
				bool(pipeline_health["handoff_owned"]) and item != null
			)
			if item != null:
				generated_equipment.append(item.to_dictionary())
		var result = auto_service.process_newly_collected(handoff["instance_ids"])
		pipeline_health["auto_accepted"] = (
			bool(pipeline_health["auto_accepted"])
			and not result.is_gameplay_rejection()
		)
		auto_results.append(_auto_result_summary(result.to_dictionary()))
	pipeline_health["handoff_one_shot"] = (
		bool(pipeline_health["handoff_one_shot"])
		and collector.drain_pending_newly_collected().is_empty()
	)


func _create_recording_combat_rng(seed_value: int):
	var record := {"seed": seed_value, "calls": 0}
	_combat_rng_records.append(record)
	return RecordingRNG.new(seed_value, record)


func _auto_result_summary(result: Dictionary) -> Dictionary:
	var entries: Array[Dictionary] = []
	for entry_value in result.get("entries", []):
		var entry: Dictionary = entry_value
		entries.append(
			{
				"instance_id": String(entry.get("instance_id", "")),
				"decision": String(entry.get("decision", "")),
				"reason": String(entry.get("reason", "")),
				"essence_gained": int(entry.get("essence_gained", 0)),
				"item_retained": bool(entry.get("item_retained", false)),
			}
		)
	return {
		"status": String(result.get("status", "")),
		"requested_instance_ids": (result.get("requested_instance_ids", []) as Array).duplicate(),
		"entries": entries,
		"total_essence": int(result.get("total_essence", 0)),
	}


func _create_recording_loot_rng(seed_value: int):
	var record := {"seed": seed_value, "calls": 0}
	_loot_rng_records.append(record)
	return RecordingRNG.new(seed_value, record)


func _create_finalization_instance_id(
	source_sequence: int, battle_serial: int, stage_number: int, drop_index: int
) -> String:
	return "m6-final-%d-%d-%d-%d" % [
		source_sequence,
		battle_serial,
		stage_number,
		drop_index,
	]


func _inventory_snapshot(inventory) -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for item in inventory.get_items():
		snapshot.append(item.to_dictionary())
	return snapshot


func _normalized_session_state(state: Dictionary) -> Dictionary:
	var normalized := state.duplicate(true)
	if typeof(normalized.get("last_reward_settlement")) == TYPE_DICTIONARY:
		normalized["last_reward_settlement"] = _normalized_reward_snapshot(
			normalized["last_reward_settlement"]
		)
	return normalized


func _normalized_session_events(events: Array[Dictionary]) -> Array[Dictionary]:
	var normalized: Array[Dictionary] = []
	for event_value in events:
		var event := event_value.duplicate(true)
		if (
			String(event.get("type", "")) == "reward_settled"
			and typeof(event.get("payload")) == TYPE_DICTIONARY
		):
			event["payload"] = _normalized_reward_snapshot(event["payload"])
		normalized.append(event)
	return normalized


func _normalized_reward_snapshot(snapshot: Dictionary) -> Dictionary:
	var normalized := snapshot.duplicate(true)
	# Equipment Essence is owned by the post-Loot M6 convenience operation, not
	# M4 Reward Settlement. A single large Main delta can defer that operation
	# until after several reward events, so exclude only this unrelated diagnostic
	# field while the final ResourceWallet remains compared in full.
	for field_id in ["materials_before", "materials_after"]:
		if typeof(normalized.get(field_id)) == TYPE_DICTIONARY:
			(normalized[field_id] as Dictionary).erase("equipment_essence")
	return normalized


func _loadout_snapshot(loadout) -> Dictionary:
	var snapshot: Dictionary = {}
	for slot in EquipmentSlotScript.all_values():
		var item = loadout.get_item(slot)
		snapshot[EquipmentSlotScript.to_id(slot)] = (
			null if item == null else item.to_dictionary()
		)
	return snapshot


func _normalize_variant(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var number := float(value)
			if not is_finite(number):
				return number
			return round(number * NORMALIZATION_SCALE) / NORMALIZATION_SCALE
		TYPE_ARRAY:
			var normalized_array: Array = []
			for item in value:
				normalized_array.append(_normalize_variant(item))
			return normalized_array
		TYPE_DICTIONARY:
			var normalized_dictionary: Dictionary = {}
			for key in value:
				normalized_dictionary[key] = _normalize_variant(value[key])
			return normalized_dictionary
		_:
			return value


func _assert_snapshot_equal(actual: Variant, expected: Variant, label: String) -> void:
	var difference := _first_difference(actual, expected)
	assert_true(difference.is_empty(), "%s differs at %s" % [label, difference])


func _first_difference(actual: Variant, expected: Variant, path: String = "root") -> String:
	if typeof(actual) != typeof(expected):
		return "%s (type %d != %d)" % [path, typeof(actual), typeof(expected)]
	match typeof(actual):
		TYPE_ARRAY:
			if actual.size() != expected.size():
				return "%s.size (%d != %d)" % [path, actual.size(), expected.size()]
			for index in range(actual.size()):
				var difference := _first_difference(actual[index], expected[index], "%s[%d]" % [path, index])
				if not difference.is_empty():
					return difference
			return ""
		TYPE_DICTIONARY:
			if actual.size() != expected.size():
				return "%s.size (%d != %d)" % [path, actual.size(), expected.size()]
			for key in expected:
				if not actual.has(key):
					return "%s.%s (missing)" % [path, str(key)]
				var difference := _first_difference(actual[key], expected[key], "%s.%s" % [path, str(key)])
				if not difference.is_empty():
					return difference
			return ""
		_:
			return "" if actual == expected else "%s (%s != %s)" % [path, str(actual), str(expected)]
