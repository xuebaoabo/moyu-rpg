extends "res://scripts/equipment/equipment_repository.gd"

var strip_salvage_yield: bool = true


func get_quality(rarity: int) -> Dictionary:
	var quality := super.get_quality(rarity)
	if strip_salvage_yield:
		quality.erase("salvage_essence")
	return quality
