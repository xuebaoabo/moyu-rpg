extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const SkillRepositoryScript = preload("res://scripts/combat/skill_repository.gd")


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	var skills = SkillRepositoryScript.new(balance.get_config("skills"))
	_assert_primary(skills, "warrior", "warrior_heavy_slash", 4.0, 1.8, 1)
	_assert_primary(skills, "ranger", "ranger_rapid_shot", 4.5, 0.7, 3)
	_assert_primary(skills, "mage", "mage_fireball", 5.5, 2.2, 1)
	_assert_secondary(skills, "warrior", "warrior_war_cry", 12.0, 10)
	_assert_secondary(skills, "ranger", "ranger_weakness_mark", 10.0, 10)
	_assert_secondary(skills, "mage", "mage_arcane_amplification", 14.0, 10)
	for profession_id in ["warrior", "ranger", "mage"]:
		var active: Array[Dictionary] = skills.get_skills_for_profession(profession_id)
		assert_equal(active.size(), 2, "%s repository owns both formal skills" % profession_id)
		assert_equal(String(active[0]["slot_id"]), "primary", "%s primary is first" % profession_id)
		assert_equal(String(active[1]["slot_id"]), "secondary", "%s secondary is second" % profession_id)
		active[1]["id"] = "mutated"
		assert_false(String(skills.get_secondary_skill(profession_id)["id"]) == "mutated", "%s skill arrays are detached" % profession_id)
	var fireball := skills.get_primary_skill("mage")
	var burn: Dictionary = fireball.get("status_on_hit", {})
	assert_equal(burn.get("id"), "burn", "fireball resolves its burn status")
	assert_approx(float(burn.get("duration_seconds", 0.0)), 4.0, "burn lasts four seconds")
	assert_approx(float(burn.get("tick_interval_seconds", 0.0)), 1.0, "burn ticks every second")
	assert_approx(float(burn.get("damage_coefficient", 0.0)), 0.25, "burn uses 25 percent ATK")
	assert_false(bool(burn.get("can_crit", true)), "burn cannot critically hit")
	assert_false(bool(burn.get("refresh_resets_next_tick", true)), "burn refresh keeps tick cadence")
	fireball["damage_coefficient"] = 999.0
	burn["duration_seconds"] = 999.0
	var fresh_fireball := skills.get_primary_skill("mage")
	assert_approx(float(fresh_fireball["damage_coefficient"]), 2.2, "skill queries return deep copies")
	assert_approx(
		float((fresh_fireball["status_on_hit"] as Dictionary)["duration_seconds"]),
		4.0,
		"resolved statuses are deep copied"
	)
	assert_true(skills.get_primary_skill("unknown").is_empty(), "unknown profession has no primary skill")
	assert_true(skills.get_secondary_skill("unknown").is_empty(), "unknown profession has no secondary skill")
	assert_true(skills.get_skills_for_profession("unknown").is_empty(), "unknown profession has no skill set")
	assert_true(skills.get_skill("unknown").is_empty(), "unknown skill returns empty")


func _assert_primary(
	repository,
	profession_id: String,
	skill_id: String,
	cooldown: float,
	coefficient: float,
	hit_count: int
) -> void:
	var skill: Dictionary = repository.get_primary_skill(profession_id)
	assert_equal(skill.get("id"), skill_id, "%s primary skill ID" % profession_id)
	assert_equal(skill.get("profession_id"), profession_id, "%s skill profession" % profession_id)
	assert_equal(skill.get("slot_id"), "primary", "%s skill occupies primary slot" % profession_id)
	assert_approx(float(skill.get("cooldown_seconds", 0.0)), cooldown, "%s skill cooldown" % profession_id)
	assert_approx(float(skill.get("damage_coefficient", 0.0)), coefficient, "%s skill coefficient" % profession_id)
	assert_equal(int(skill.get("hit_count", 0)), hit_count, "%s skill hit count" % profession_id)
	assert_true(bool(skill.get("can_crit", false)), "%s skill can critically hit" % profession_id)


func _assert_secondary(
	repository,
	profession_id: String,
	skill_id: String,
	cooldown: float,
	cast_priority: int
) -> void:
	var skill: Dictionary = repository.get_secondary_skill(profession_id)
	assert_equal(skill.get("id"), skill_id, "%s secondary skill ID" % profession_id)
	assert_equal(skill.get("profession_id"), profession_id, "%s secondary profession" % profession_id)
	assert_equal(skill.get("slot_id"), "secondary", "%s skill occupies secondary slot" % profession_id)
	assert_approx(float(skill.get("cooldown_seconds", 0.0)), cooldown, "%s secondary cooldown" % profession_id)
	assert_equal(int(skill.get("cast_priority", -1)), cast_priority, "%s secondary cast priority" % profession_id)
	assert_equal(String(skill.get("stacking_rule", "")), "refresh", "%s secondary refreshes" % profession_id)
