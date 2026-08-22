extends RefCounted

var _items_by_slot: Dictionary = {}


func _init(items_by_slot: Dictionary = {}) -> void:
	_items_by_slot = items_by_slot.duplicate()


func get_items_by_slot() -> Dictionary:
	return _items_by_slot.duplicate()
