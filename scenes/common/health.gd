class_name Health
extends Node
## Reusable hit points: add as a child of anything that can take damage
## (player, hostile NPCs) and listen to `changed` / `died`. Knows nothing
## about what dying MEANS -- the owner decides (defeat screen, fade out, ...).

signal changed(hp: int, max_hp: int)
signal died

var max_hp := 100
var hp := 100


## Sets both max and current HP (a fresh start at full health).
func setup(max_value: int) -> void:
	max_hp = max_value
	hp = max_value
	changed.emit(hp, max_hp)


## Sets HP directly (loading a save), clamped to 0..max_hp.
func set_hp(value: int) -> void:
	hp = clampi(value, 0, max_hp)
	changed.emit(hp, max_hp)
	if hp == 0:
		died.emit()


func is_dead() -> bool:
	return hp <= 0


func fraction() -> float:
	return float(hp) / float(max_hp) if max_hp > 0 else 0.0


func take_damage(amount: int) -> void:
	if is_dead() or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	changed.emit(hp, max_hp)
	if hp == 0:
		died.emit()


func heal(amount: int) -> void:
	if is_dead() or amount <= 0:
		return
	hp = mini(max_hp, hp + amount)
	changed.emit(hp, max_hp)
