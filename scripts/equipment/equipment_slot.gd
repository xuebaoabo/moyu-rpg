class_name EquipmentSlot
extends RefCounted

enum {
	WEAPON,
	HELMET,
	CHEST,
	GLOVES,
	BOOTS,
	NECKLACE,
	RING,
	TALISMAN,
}

const INVALID := -1

const _ID_BY_VALUE := {
	WEAPON: "weapon",
	HELMET: "helmet",
	CHEST: "chest",
	GLOVES: "gloves",
	BOOTS: "boots",
	NECKLACE: "necklace",
	RING: "ring",
	TALISMAN: "talisman",
}

const _VALUE_BY_ID := {
	"weapon": WEAPON,
	"helmet": HELMET,
	"chest": CHEST,
	"gloves": GLOVES,
	"boots": BOOTS,
	"necklace": NECKLACE,
	"ring": RING,
	"talisman": TALISMAN,
}


static func all_values() -> Array[int]:
	var values: Array[int] = [
		WEAPON,
		HELMET,
		CHEST,
		GLOVES,
		BOOTS,
		NECKLACE,
		RING,
		TALISMAN,
	]
	return values


static func is_valid(value: int) -> bool:
	return _ID_BY_VALUE.has(value)


static func to_id(value: int) -> String:
	return String(_ID_BY_VALUE.get(value, ""))


static func from_id(slot_id: String) -> int:
	return int(_VALUE_BY_ID.get(slot_id, INVALID))
