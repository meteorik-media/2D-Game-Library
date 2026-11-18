extends Node
## The player's money: one number, shown top-right by GoldHud. Earn it with
## add(), pay with spend() (which refuses when you can't afford it -- a vendor
## checks can_afford() first). Saved by SaveStore.

signal changed(new_value: int)

var value := 0


func add(amount: int) -> void:
	set_value(value + amount)


## Pays `amount` if there is enough. Returns whether it was paid.
func spend(amount: int) -> bool:
	if amount < 0 or not can_afford(amount):
		return false
	set_value(value - amount)
	return true


func can_afford(amount: int) -> bool:
	return value >= amount


func set_value(new_value: int) -> void:
	new_value = maxi(0, new_value)
	if new_value == value:
		return
	value = new_value
	changed.emit(value)


func get_state() -> Dictionary:
	return {"value": value}


func set_state(state: Dictionary) -> void:
	value = maxi(0, int(state.get("value", 0)))
	changed.emit(value)
