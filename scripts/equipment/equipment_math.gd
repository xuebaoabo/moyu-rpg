class_name EquipmentMath
extends RefCounted


static func calculate_main_stats(
	base_stats: Dictionary,
	item_level: int,
	minimum_item_level: int,
	main_stat_growth: float,
	quality_multiplier: float
) -> Dictionary:
	if item_level < minimum_item_level or main_stat_growth <= 0.0 or quality_multiplier < 0.0:
		return {}
	var level_multiplier := pow(main_stat_growth, float(item_level - 1))
	var main_stats: Dictionary = {}
	for stat_id_value in base_stats:
		var stat_value: Variant = base_stats[stat_id_value]
		if typeof(stat_value) != TYPE_INT and typeof(stat_value) != TYPE_FLOAT:
			return {}
		main_stats[String(stat_id_value)] = (
			float(stat_value) * level_multiplier * quality_multiplier
		)
	return main_stats
