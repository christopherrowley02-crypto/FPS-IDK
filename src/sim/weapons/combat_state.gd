class_name CombatState
extends RefCounted
## Everything WeaponSim needs between ticks. Plain values (plus slot copies), so it
## can be copied for rewind and replay.

enum Reload { NONE, TACTICAL, EMPTY }
enum Swap { NONE, LOWERING, RAISING }

## Events raised during the last step (bit flags from WeaponSim.Event).
var events: int = 0
## Shots fired during the last step.
var shots: Array[ShotRequest] = []
var slots: Array[WeaponSlotState] = []
## Slot in hand (while lowering: the one being put away).
var active: int = 0
## 0 = hip, 1 = fully aimed.
var aim: float = 0.0
var prev_buttons: int = 0
## Buffered presses: seconds since the press, or -1 when none is pending.
var reload_age: float = -1.0
var fire_age: float = -1.0

var swap: Swap = Swap.NONE
var swap_target: int = 0
var swap_left: float = 0.0

var reload: Reload = Reload.NONE
var reload_elapsed: float = 0.0
var mag_inserted: bool = false

## Time before the weapon can fire after sprinting or starting a slide.
var ready_delay: float = 0.0
var prev_sprint: MovementState.Sprint = MovementState.Sprint.NONE
var prev_mode: MovementState.Mode = MovementState.Mode.GROUND

## View kick from recoil, degrees (x = right, y = up), and shots in the current burst.
var recoil: Vector2 = Vector2.ZERO
var burst_shots: int = 0
var since_shot: float = 1000.0
## ADS sway: current amplitude (degrees) and its clock.
var sway_amplitude: float = 0.0
var sway_time: float = 0.0
## Shots fired so far and the shooter's seed: together they seed each shot's randomness,
## so the server and a predicting client draw the same numbers.
var shot_count: int = 0
var seed: int = 0


func copy() -> CombatState:
	var c: CombatState = CombatState.new()
	for prop: Dictionary in get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			c.set(prop["name"], get(prop["name"]))
	c.shots = shots.duplicate()
	c.slots = []
	for slot: WeaponSlotState in slots:
		c.slots.append(slot.copy())
	return c


func is_swapping() -> bool:
	return swap != Swap.NONE


func is_reloading() -> bool:
	return reload != Reload.NONE
