class_name DamageInfo
extends RefCounted
## One bullet's damage to one target, filled by the shooter and completed by Health.

var amount: float = 0.0
var zone: StringName = &""
var weapon_id: StringName = &""
## The shooter's eye when the shot was fired (directional damage indicator).
var source_position: Vector3 = Vector3.ZERO
var hit_position: Vector3 = Vector3.ZERO
var distance: float = 0.0
## Surfaces the bullet passed through before the hit.
var penetrated: int = 0
## Physics tick of the hit.
var tick: int = 0
## Set by Health: health left after the hit, and whether it killed.
var health_after: float = 0.0
var killed: bool = false
var target: Health
