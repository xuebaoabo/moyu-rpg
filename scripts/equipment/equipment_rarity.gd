class_name EquipmentRarity
extends RefCounted

enum {
	COMMON,
	RARE,
	EPIC,
	LEGENDARY,
}

const INVALID := -1

const _ID_BY_VALUE := {
	COMMON: "common",
	RARE: "rare",
	EPIC: "epic",
	LEGENDARY: "legendary",
}

const _VALUE_BY_ID := {
	"common": COMMON,
	"rare": RARE,
	"epic": EPIC,
	"legendary": LEGENDARY,
}


static func all_values() -> Array[int]:
	var values: Array[int] = [COMMON, RARE, EPIC, LEGENDARY]
	return values


static func is_valid(value: int) -> bool:
	return _ID_BY_VALUE.has(value)


static func to_id(value: int) -> String:
	return String(_ID_BY_VALUE.get(value, ""))


static func from_id(rarity_id: String) -> int:
	return int(_VALUE_BY_ID.get(rarity_id, INVALID))
