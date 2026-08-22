extends "res://scripts/reward/resource_wallet.gd"

var fail_add_gold: bool = false


func add_gold(amount: int) -> bool:
	if fail_add_gold and can_add_gold(amount):
		return false
	return super.add_gold(amount)
