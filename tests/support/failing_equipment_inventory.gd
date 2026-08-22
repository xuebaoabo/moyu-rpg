extends "res://scripts/equipment/equipment_inventory.gd"

var fail_next_add: bool = false


func add_item(item) -> bool:
	if fail_next_add:
		fail_next_add = false
		last_error = "Injected Inventory add failure"
		return false
	return super.add_item(item)
