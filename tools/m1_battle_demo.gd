extends SceneTree

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const BossMechanicRepositoryScript = preload(
	"res://scripts/combat/boss_mechanic_repository.gd"
)
const CharacterStateScript = preload("res://scripts/character/character_state.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const EnemyFactoryScript = preload("res://scripts/combat/enemy_factory.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")
const StageRepositoryScript = preload("res://scripts/combat/stage_repository.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")


func _initialize() -> void:
	call_deferred("_run_demo")


func _run_demo() -> void:
	var options := _parse_options(OS.get_cmdline_user_args())
	var stage_number := int(options.get("stage", 1))
	var profession_id := String(options.get("profession", "warrior"))
	var seed_value := int(options.get("seed", 12345))

	var balance = BalanceRepositoryScript.new()
	if not balance.load_from_directory():
		_fail("Balance load failed:\n%s" % balance.get_error_report())
		return

	var stages = StageRepositoryScript.new(balance.get_config("stages"))
	var stage: Dictionary = stages.get_stage(stage_number)
	if stage.is_empty():
		_fail("Unknown stage: %d" % stage_number)
		return

	var skills = SkillRepositoryScript.new(balance.get_config("skills"))
	var skill: Dictionary = skills.get_primary_skill(profession_id)
	if skill.is_empty():
		_fail("Unknown profession or missing M1 primary skill: %s" % profession_id)
		return

	var character = CharacterStateScript.create_default(
		balance.get_config("core_stats"),
		balance.get_config("progression"),
		balance.get_config("equipment_slots"),
		profession_id
	)
	var player_stats: Dictionary = StatCalculatorScript.calculate(
		character,
		balance.get_config("core_stats"),
		balance.get_config("professions")
	)
	if player_stats.is_empty():
		_fail("Unable to calculate player stats for profession: %s" % profession_id)
		return

	var boss_mechanic_repository = BossMechanicRepositoryScript.new(
		balance.get_config("boss_mechanics")
	)
	var enemy_factory = EnemyFactoryScript.new(
		balance.get_config("combat_runtime"), boss_mechanic_repository
	)
	var enemy = enemy_factory.create_from_stage(stage)
	if enemy == null:
		_fail("Unable to create enemy for stage: %d" % stage_number)
		return

	var engine = CombatEngineScript.new(
		balance.get_config("core_stats"),
		balance.get_config("combat_runtime"),
		GameRNGScript.new(seed_value)
	)
	if not engine.start_battle(
		player_stats,
		profession_id,
		character.profession_level,
		enemy,
		skill
	):
		_fail("CombatEngine rejected the battle input")
		return
	var result = engine.run_to_completion()
	if result == null:
		_fail("CombatEngine returned no result")
		return

	print("=== Moyu RPG M1 Battle Demo ===")
	print("Input: stage=%d profession=%s seed=%d" % [stage_number, profession_id, seed_value])
	print(
		"Enemy: type=%s HP=%.3f ATK=%.3f DEF=%.3f APS=%.3f"
		% [enemy.enemy_type_id, enemy.max_hp, enemy.atk, enemy.def, enemy.aps]
	)
	print(
		"Player: HP=%.3f ATK=%.3f DEF=%.3f APS=%.3f CRIT=%.4f CRIT_DMG=%.3f PEN=%.3f HASTE=%.3f SKILL_DMG=%.3f BURN_DMG=%.3f"
		% [
			float(player_stats["hp"]),
			float(player_stats["atk"]),
			float(player_stats["def"]),
			float(player_stats["aps"]),
			float(player_stats["crit_rate"]),
			float(player_stats["crit_damage_multiplier"]),
			float(player_stats["penetration"]),
			float(player_stats["haste"]),
			float(player_stats["skill_damage_multiplier"]),
			float(player_stats["burn_damage_multiplier"]),
		]
	)
	print("Primary skill: %s" % String(skill["id"]))
	print("Timeline:")
	_print_timeline(engine.get_events())
	print(
		(
			"Result: outcome=%s duration=%.6f player_hp=%.3f enemy_hp=%.3f "
			+ "player_effective_damage=%.3f enemy_effective_damage=%.3f dps=%.6f"
		)
		% [
			result.outcome,
			result.duration_seconds,
			result.player_hp_remaining,
			result.enemy_hp_remaining,
			result.player_effective_damage,
			result.enemy_effective_damage,
			result.average_dps,
		]
	)
	print(
		"Counts: player_basic=%d enemy_basic=%d skills=%d crits=%d packets=%d events=%d"
		% [
			result.player_basic_attack_count,
			result.enemy_basic_attack_count,
			result.skill_cast_count,
			result.critical_hit_count,
			result.damage_packet_count,
			result.event_count,
		]
	)
	quit(0)


func _parse_options(arguments: PackedStringArray) -> Dictionary:
	var options := {
		"stage": 1,
		"profession": "warrior",
		"seed": 12345,
	}
	for argument in arguments:
		if argument.begins_with("--stage="):
			options["stage"] = int(argument.trim_prefix("--stage="))
		elif argument.begins_with("--profession="):
			options["profession"] = argument.trim_prefix("--profession=")
		elif argument.begins_with("--seed="):
			options["seed"] = int(argument.trim_prefix("--seed="))
	return options


func _print_timeline(events: Array[Dictionary]) -> void:
	for event in events:
		var event_type := String(event["type"])
		var payload: Dictionary = event["payload"]
		match event_type:
			"skill_cast":
				print(
					"  t=%8.4f SKILL %s"
					% [float(event["sim_time"]), String(payload.get("skill_id", ""))]
				)
			"critical_hit":
				print(
					"  t=%8.4f [CRIT] %s -> %s"
					% [float(event["sim_time"]), event["source_id"], event["target_id"]]
				)
			"damage_dealt":
				print(
					"  t=%8.4f DAMAGE %s -> %s kind=%s attempted=%.3f effective=%.3f target_hp=%.3f"
					% [
						float(event["sim_time"]),
						event["source_id"],
						event["target_id"],
						String(payload.get("attack_kind", "")),
						float(payload.get("attempted_damage", 0.0)),
						float(payload.get("effective_damage", 0.0)),
						float(payload.get("target_hp_after", 0.0)),
					]
				)
			"status_applied":
				print(
					"  t=%8.4f STATUS %s refreshed=%s expires=%.4f"
					% [
						float(event["sim_time"]),
						String(payload.get("status_id", "")),
						str(payload.get("refreshed", false)),
						float(payload.get("expires_at", 0.0)),
					]
				)
			"status_tick":
				print(
					"  t=%8.4f TICK %s #%d"
					% [
						float(event["sim_time"]),
						String(payload.get("status_id", "")),
						int(payload.get("tick_number", 0)),
					]
				)
			"unit_died":
				print("  t=%8.4f DIED %s" % [float(event["sim_time"]), event["target_id"]])
			"battle_ended":
				print(
					"  t=%8.4f END outcome=%s reason=%s"
					% [
						float(event["sim_time"]),
						String(payload.get("outcome", "")),
						String(payload.get("reason", "")),
					]
				)


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
