class_name Battler
extends RefCounted
## Shared HP/attack/defense for anything that fights inside a MINIGAME's own
## combat loop -- distinct from Health (scenes/common/health.gd), which is
## the OVERWORLD's hit-point node for the player/NPCs and knows nothing about
## attack/defense math. Phase 5's tower-defense enemies are the first user;
## Phases 7/8's card battler and Clash-Royale-like reuse it for units on
## both sides of a fight.

var max_hp: int
var hp: int
var attack: int
var defense: int


func setup(p_max_hp: int, p_attack: int, p_defense: int) -> void:
	max_hp = p_max_hp
	hp = p_max_hp
	attack = p_attack
	defense = p_defense


func is_dead() -> bool:
	return hp <= 0


## Applies `amount` reduced by this battler's own defense -- always at least
## 1 damage gets through, so stacking defense alone can never make something
## unkillable. Returns how much actually landed (0 if already dead).
func take_damage(amount: int) -> int:
	if is_dead():
		return 0
	var dealt := maxi(1, amount - defense)
	hp = maxi(0, hp - dealt)
	return dealt


## Restores up to `amount` HP, never past max_hp -- a no-op on an already-dead
## battler (this project has no revive-by-healing case yet). Returns how much
## actually landed, same shape as take_damage(). First user: Phase 7's healer
## card unit (see ArcadeCardBattlerBoard._apply_heal()).
func heal(amount: int) -> int:
	if is_dead():
		return 0
	var healed := mini(amount, max_hp - hp)
	hp += healed
	return healed
