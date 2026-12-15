class_name Health
extends Node
## Hit points of one soldier or target (SPEC §4: 100 HP, no regeneration within a
## round). Changed only by the simulation, inside physics ticks.

signal damaged(info: DamageInfo)
signal died(info: DamageInfo)
signal restored

@export var config: CombatConfig

var current: float = 0.0
var alive: bool = true


func _ready() -> void:
	assert(config != null, "Health needs a CombatConfig")
	restore()


## Full health, alive.
func restore() -> void:
	current = config.max_health
	alive = true
	restored.emit()


func fraction() -> float:
	return current / config.max_health if config.max_health > 0.0 else 0.0


## Applies `info.amount`; fills in `health_after` and `killed`. Ignored once dead.
func apply_damage(info: DamageInfo) -> void:
	if not alive:
		return
	info.target = self
	current = maxf(0.0, current - info.amount)
	info.health_after = current
	info.killed = current <= 0.0
	damaged.emit(info)
	if info.killed:
		alive = false
		died.emit(info)
