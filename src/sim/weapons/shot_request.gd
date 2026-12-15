class_name ShotRequest
extends RefCounted
## A shot WeaponSim decided to fire this tick: where it goes relative to the view.

## Offset from the view direction, degrees (x = right, y = up): recoil + sway + spread.
var offset: Vector2 = Vector2.ZERO
## The spread part of `offset` alone.
var spread_offset: Vector2 = Vector2.ZERO
## How far the sight was raised (0 = hip, 1 = aimed), for the muzzle position.
var aim: float = 0.0
## Index of this shot in the shooter's life (seeds its randomness).
var index: int = 0
