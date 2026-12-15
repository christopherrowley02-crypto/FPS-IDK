class_name WeaponSlotState
extends RefCounted
## One carried weapon's ammo and firing cycle.

var ammo: int = 0
var reserve: int = 0
## Seconds until the next shot is allowed. Counts down only while the weapon is in
## hand, so a swap cannot skip a bolt cycle. While the trigger is held it may go
## below zero by up to one tick: the remainder carries, so the average fire rate is
## exact even though shots land on ticks.
var cooldown: float = 0.0


func copy() -> WeaponSlotState:
	var c: WeaponSlotState = WeaponSlotState.new()
	c.ammo = ammo
	c.reserve = reserve
	c.cooldown = cooldown
	return c
