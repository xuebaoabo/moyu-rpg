class_name SaveRuntimeFactory
extends RefCounted

const AffixRepositoryScript = preload("res://scripts/equipment/affix_repository.gd")
const AutoSalvageSettingsScript = preload(
	"res://scripts/equipment/auto_salvage_settings.gd"
)
const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BattleSessionStateScript = preload(
	"res://scripts/session/battle_session_state.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CollectionStateScript = preload("res://scripts/collection/collection_state.gd")
const CultivationDomainStateScript = preload(
	"res://scripts/cultivation/cultivation_domain_state.gd"
)
const EquipmentGeneratorScript = preload(
	"res://scripts/equipment/equipment_generator.gd"
)
const EquipmentInstanceSerialScript = preload(
	"res://scripts/equipment/equipment_instance_serial.gd"
)
const EquipmentInventoryScript = preload(
	"res://scripts/equipment/equipment_inventory.gd"
)
const EquipmentLoadoutScript = preload("res://scripts/equipment/equipment_loadout.gd")
const EquipmentManagerScript = preload("res://scripts/equipment/equipment_manager.gd")
const EquipmentRarityScript = preload("res://scripts/equipment/equipment_rarity.gd")
const EquipmentRepositoryScript = preload(
	"res://scripts/equipment/equipment_repository.gd"
)
const EquipmentSlotScript = preload("res://scripts/equipment/equipment_slot.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const LootInventoryCollectorScript = preload(
	"res://scripts/loot/loot_inventory_collector.gd"
)
const ResourceWalletScript = preload("res://scripts/reward/resource_wallet.gd")
const SaveServiceScript = preload("res://scripts/save/save_service.gd")
const SlotEnhancementStateScript = preload(
	"res://scripts/equipment/slot_enhancement_state.gd"
)
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")


func create(populated: bool = false, path_overrides: Dictionary = {}) -> Dictionary:
	var balance = BalanceRepositoryScript.new()
	if not balance.load_from_directory():
		return {"error": balance.get_error_report()}
	var configs := {
		"core_stats": balance.get_config("core_stats"),
		"progression": balance.get_config("progression"),
		"resources": balance.get_config("resources"),
		"stages": balance.get_config("stages"),
		"equipment_slots": balance.get_config("equipment_slots"),
		"equipment": balance.get_config("equipment"),
		"affixes": balance.get_config("affixes"),
		"professions": balance.get_config("professions"),
		"cultivation_domain": balance.get_config("cultivation_domain"),
		"alchemy": balance.get_config("alchemy"),
	}
	var equipment_repository = EquipmentRepositoryScript.new(
		configs["equipment"], configs["equipment_slots"]
	)
	var affix_repository = AffixRepositoryScript.new(configs["affixes"])
	if not equipment_repository.is_valid() or not affix_repository.is_valid():
		return {"error": "Equipment repositories are invalid"}
	var inventory = EquipmentInventoryScript.new()
	var loadout = EquipmentLoadoutScript.new()
	var collection_state = CollectionStateScript.new(
		affix_repository.get_legendary_rule_ids()
	)
	var runtime := {
		"character_state": CharacterStateScript.create_default(
			configs["core_stats"],
			configs["progression"],
			configs["equipment_slots"],
			"warrior",
		),
		"session_state": BattleSessionStateScript.new(),
		"wallet": ResourceWalletScript.new(configs["resources"]),
		"inventory": inventory,
		"loadout": loadout,
		"slot_enhancement_state": SlotEnhancementStateScript.new(
			configs["equipment_slots"]
		),
		"auto_salvage_settings": AutoSalvageSettingsScript.new(),
		"equipment_instance_serial": EquipmentInstanceSerialScript.new(),
		"cultivation_state": CultivationDomainStateScript.new(
			configs["cultivation_domain"], configs["alchemy"]
		),
		"collection_state": collection_state,
	}
	var stage_repository = StageRepositoryScript.new(configs["stages"])
	var service_dependencies := {
		"progression_config": configs["progression"],
		"professions_config": configs["professions"],
		"resources_config": configs["resources"],
		"equipment_slots_config": configs["equipment_slots"],
		"stage_repository": stage_repository,
		"equipment_repository": equipment_repository,
		"affix_repository": affix_repository,
		"cultivation_config": configs["cultivation_domain"],
		"alchemy_config": configs["alchemy"],
	}
	for key in path_overrides:
		service_dependencies[key] = path_overrides[key]
	var environment := {
		"error": "",
		"configs": configs,
		"equipment_repository": equipment_repository,
		"affix_repository": affix_repository,
		"stage_repository": stage_repository,
		"save_dependencies": service_dependencies.duplicate(),
		"runtime": runtime,
		"loot_inventory_collector": LootInventoryCollectorScript.new(
			{
				"inventory": inventory,
				"loadout": loadout,
				"equipment_repository": equipment_repository,
				"collection_state": collection_state,
			}
		),
		"service": SaveServiceScript.new(service_dependencies),
	}
	if populated and not _populate(environment):
		environment["error"] = "Unable to populate Save runtime fixture"
	return environment


func _populate(environment: Dictionary) -> bool:
	var runtime: Dictionary = environment["runtime"]
	var character = runtime["character_state"]
	if not character.apply_layer_breakthrough(10, "body_refinement", 1):
		return false
	character.level = 7
	character.current_exp = 20
	character.cultivation = 12345
	character.foundation_hp += 60.5
	character.foundation_atk += 15.25
	character.foundation_def += 4.75
	if (
		not character.set_profession_progress("warrior", 5, 10)
		or not character.set_profession_progress("ranger", 4, 11)
		or not character.set_profession_progress("mage", 3, 12)
		or not character.switch_profession("mage")
	):
		return false
	character.slot_enhancement_levels["weapon"] = 49
	character.equipped_items["weapon"] = {"legacy": true}

	var session_state = runtime["session_state"]
	session_state.current_stage_number = 10
	session_state.highest_cleared_stage = 9
	session_state.highest_stable_normal_stage = 8
	session_state.phase = BattleSessionStateScript.PHASE_BATTLE
	session_state.is_paused = false
	session_state.session_time = 123.0
	session_state.battle_serial = 42
	session_state.pending_challenge_stage = 10
	session_state.pending_breakthrough = {"requested": true}

	var wallet = runtime["wallet"]
	if not wallet.add_gold(5000):
		return false
	for resource in [
		["equipment_essence", 77],
		["body_refinement_core", 2],
		["qi_gathering_core", 1],
		["foundation_establishment_core", 3],
	]:
		if not wallet.add_material(String(resource[0]), int(resource[1])):
			return false

	var serial = runtime["equipment_instance_serial"]
	var generator = EquipmentGeneratorScript.new(
		environment["equipment_repository"],
		environment["affix_repository"],
	)
	var weapon = generator.generate(
		serial.next_id(99, 7, 10, 0),
		environment["equipment_repository"].get_template("weapon"),
		12,
		EquipmentRarityScript.COMMON,
		GameRNGScript.new(1001),
	)
	var helmet = generator.generate(
		serial.next_id(99, 7, 10, 1),
		environment["equipment_repository"].get_template("helmet"),
		23,
		EquipmentRarityScript.RARE,
		GameRNGScript.new(1002),
	)
	if weapon == null or helmet == null:
		return false
	if not runtime["inventory"].add_items([weapon, helmet]):
		return false
	var manager = EquipmentManagerScript.new(
		{
			"inventory": runtime["inventory"],
			"loadout": runtime["loadout"],
			"equipment_repository": environment["equipment_repository"],
		}
	)
	if not manager.equip(weapon.instance_id):
		return false
	for _index in range(3):
		if not runtime["slot_enhancement_state"].advance_level(
			EquipmentSlotScript.WEAPON
		):
			return false
	return runtime["auto_salvage_settings"].restore_snapshot(
		{
			"safe_common_enabled": true,
			"rare_clear_downgrade_enabled": false,
		}
	)
