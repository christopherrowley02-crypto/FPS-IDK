class_name InputSource
extends RefCounted
## One device's contribution to the next PlayerInput. LocalInputCollector merges
## every source once per physics tick.

## PlayerInput button bits currently held down.
var held: int = 0
## Bits pressed since the last command: a tap shorter than a tick still reaches the sim.
var latched: int = 0
## Move vector (x = right, y = forward), length at most 1.
var move: Vector2 = Vector2.ZERO
## Look change not yet applied, radians (x = yaw, positive turns left; y = pitch, positive looks up).
var look: Vector2 = Vector2.ZERO
## Set when the player engages sprint again while SPRINT may still be held; the
## collector then sends one tick without SPRINT so the sim sees a fresh press.
var sprint_restart: bool = false


func press(bits: int) -> void:
	held |= bits
	latched |= bits


func release(bits: int) -> void:
	held &= ~bits


## A one-tick request (e.g. tactical sprint) that is never held.
func request(bits: int) -> void:
	latched |= bits


func reset() -> void:
	held = 0
	latched = 0
	move = Vector2.ZERO
	look = Vector2.ZERO
	sprint_restart = false
