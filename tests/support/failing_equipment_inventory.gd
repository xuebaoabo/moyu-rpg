extends "res://scripts/equipment/equipment_inventory.gd"

var fail_next_add: bool = false
var fail_take_on_call: int = 0
var return_without_take_on_call: int = 0
var leave_stale_lookup_on_take_call: int = 0
var fail_restore: bool = false
var take_call_count: int = 0
var restore_call_count: int = 0


func add_item(item) -> bool:
	return add_items([item])


func add_items(items: Array) -> bool:
	if fail_next_add:
		fail_next_add = false
		last_error = "Injected Inventory add failure"
		return false
	return super.add_items(items)


func _take_item_for_transfer(instance_id: String):
	take_call_count += 1
	if take_call_count == fail_take_on_call:
		last_error = "Injected Inventory transfer failure"
		return null
	if take_call_count == return_without_take_on_call:
		last_error = "Injected Inventory commit validation failure"
		return get_item(instance_id)
	var item = super._take_item_for_transfer(instance_id)
	if take_call_count == leave_stale_lookup_on_take_call and item != null:
		_items_by_id[instance_id] = item
		last_error = "Injected stale Inventory id lookup"
	return item


func _restore_items(items: Array) -> bool:
	restore_call_count += 1
	if fail_restore:
		last_error = "Injected Inventory rollback failure"
		return false
	return super._restore_items(items)
