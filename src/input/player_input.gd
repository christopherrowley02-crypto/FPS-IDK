class_name PlayerInput
extends RefCounted
## One simulation tick of player intent. Every device, bot and the network produce
## these; it is the only thing a client sends the server for movement and weapons
## (SPEC §2).

## Button bits. Devices latch presses, so a tap shorter than a tick is never lost.
const JUMP: int = 1 << 0
const CROUCH: int = 1 << 1
## Held state: the player wants to sprint (device handles toggles and sprint lock).
const SPRINT: int = 1 << 2
## One-tick request for a tactical sprint (double-tap / click while sprinting).
const TACTICAL_SPRINT: int = 1 << 3
const ADS: int = 1 << 4
const FIRE: int = 1 << 5
## Reload and swap act on the press (the sims detect edges; taps are latched).
const RELOAD: int = 1 << 6
const SWAP: int = 1 << 7

var tick: int = 0
## x = strafe right, y = forward. Length is at most 1 (analog sticks give less).
var move: Vector2 = Vector2.ZERO
## Absolute view angles in radians. Yaw 0 looks along -Z; positive pitch looks up.
var yaw: float = 0.0
var pitch: float = 0.0
var buttons: int = 0


func has(button: int) -> bool:
	return buttons & button != 0


func copy() -> PlayerInput:
	var c: PlayerInput = PlayerInput.new()
	c.tick = tick
	c.move = move
	c.yaw = yaw
	c.pitch = pitch
	c.buttons = buttons
	return c


static func make(move_vec: Vector2, view_yaw: float = 0.0, button_bits: int = 0) -> PlayerInput:
	var c: PlayerInput = PlayerInput.new()
	c.move = move_vec.limit_length(1.0)
	c.yaw = view_yaw
	c.buttons = button_bits
	return c
