class_name ShotResult
extends RefCounted
## A traced shot: what presentation needs for tracers, impacts and hit feedback.

var weapon_id: StringName = &""
var origin: Vector3 = Vector3.ZERO
var muzzle: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.FORWARD
## Where the bullet's path ends: its last hit, or max range.
var end_point: Vector3 = Vector3.ZERO
## Surfaces and the hit zone met, nearest first.
var hits: Array[TraceHit] = []
## Damage dealt by this shot (at most one target).
var damage: Array[DamageInfo] = []
## True if cover in front of the muzzle stopped the shot.
var muzzle_blocked: bool = false
var request: ShotRequest
