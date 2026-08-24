class_name CombatMath
extends RefCounted

var _combat_rules: Dictionary


func _init(core_stats_config: Dictionary) -> void:
	_combat_rules = (core_stats_config.get("combat", {}) as Dictionary).duplicate(true)


func effective_defense(target_defense: float, penetration: float) -> float:
	return maxf(0.0, target_defense - penetration)


func damage_reduction(target_defense: float, penetration: float = 0.0) -> float:
	var defense := effective_defense(target_defense, penetration)
	var defense_constant := float(_combat_rules.get("defense_constant", 0.0))
	if defense <= 0.0 or defense_constant <= 0.0:
		return 0.0
	var uncapped_reduction := defense / (defense + defense_constant)
	return minf(uncapped_reduction, _cap("damage_reduction"))


func basic_attack_damage(
	attack: float, target_defense: float, penetration: float = 0.0
) -> float:
	var coefficient := float(_combat_rules.get("normal_attack_coefficient", 0.0))
	return _final_non_critical_damage(attack * coefficient, target_defense, penetration)


func skill_damage(
	attack: float, skill_coefficient: float, target_defense: float, penetration: float = 0.0
) -> float:
	return _final_non_critical_damage(
		attack * skill_coefficient, target_defense, penetration
	)


func is_critical(crit_rate: float, random_roll: float) -> bool:
	if random_roll < 0.0 or random_roll >= 1.0:
		return false
	var capped_rate := capped_crit_rate(crit_rate)
	return random_roll < capped_rate


func critical_damage(non_critical_damage: float, crit_damage_multiplier: float) -> float:
	return maxf(0.0, non_critical_damage) * maxf(0.0, crit_damage_multiplier)


func real_cooldown(base_cooldown: float, haste: float) -> float:
	if base_cooldown <= 0.0:
		return 0.0
	var capped_haste := clampf(haste, 0.0, _cap("haste"))
	return base_cooldown / (1.0 + capped_haste)


func capped_crit_rate(crit_rate: float) -> float:
	return clampf(crit_rate, 0.0, _cap("crit_rate"))


func capped_attacks_per_second(attacks_per_second: float) -> float:
	return clampf(attacks_per_second, 0.0, _cap("aps"))


func expected_dps(
	attack: float, attacks_per_second: float, crit_rate: float, crit_damage_multiplier: float
) -> float:
	var capped_aps := capped_attacks_per_second(attacks_per_second)
	var capped_crit_rate_value := capped_crit_rate(crit_rate)
	return (
		maxf(0.0, attack)
		* capped_aps
		* (1.0 + capped_crit_rate_value * (crit_damage_multiplier - 1.0))
	)


func offense_score(
	attack: float,
	attacks_per_second: float,
	crit_rate: float,
	crit_damage_multiplier: float,
	penetration: float
) -> float:
	return (
		expected_dps(attack, attacks_per_second, crit_rate, crit_damage_multiplier)
		* penetration_factor(penetration)
	)


func penetration_factor(penetration: float) -> float:
	var battle_power_rules: Dictionary = _combat_rules.get("battle_power", {})
	var penetration_scale := float(battle_power_rules.get("penetration_scale", 0.0))
	if penetration_scale <= 0.0:
		return 1.0
	return 1.0 + maxf(0.0, penetration) / penetration_scale


func effective_hp(hit_points: float, defense: float) -> float:
	var remaining_damage_multiplier := 1.0 - damage_reduction(defense)
	if remaining_damage_multiplier <= 0.0:
		return maxf(0.0, hit_points)
	return maxf(0.0, hit_points) / remaining_damage_multiplier


func battle_power(stats: Dictionary) -> int:
	var battle_power_rules: Dictionary = _combat_rules.get("battle_power", {})
	var offense := offense_score(
		float(stats.get("atk", 0.0)),
		float(stats.get("aps", 0.0)),
		float(stats.get("crit_rate", 0.0)),
		float(stats.get("crit_damage_multiplier", 0.0)),
		float(stats.get("penetration", 0.0))
	)
	var survivability := effective_hp(
		float(stats.get("hp", 0.0)), float(stats.get("def", 0.0))
	)
	return floori(
		offense * float(battle_power_rules.get("offense_weight", 0.0))
		+ survivability * float(battle_power_rules.get("ehp_weight", 0.0))
	)


func _final_non_critical_damage(
	raw_damage: float, target_defense: float, penetration: float
) -> float:
	return maxf(0.0, raw_damage) * (1.0 - damage_reduction(target_defense, penetration))


func _cap(cap_id: String) -> float:
	var caps: Dictionary = _combat_rules.get("caps", {})
	return float(caps.get(cap_id, 0.0))
