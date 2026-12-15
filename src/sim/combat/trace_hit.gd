class_name TraceHit
extends RefCounted
## One thing a bullet met: a surface (hitbox null) or a hit zone.

var position: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.ZERO
## Metres from the shot's origin.
var distance: float = 0.0
var surface: StringName = &""
var hitbox: Hitbox
## Damage fraction left when the bullet got here (after surfaces passed through).
var damage_multiplier: float = 1.0
## Surfaces passed through before reaching here.
var penetrated: int = 0
## True if the bullet went on through this surface.
var passed_through: bool = false
