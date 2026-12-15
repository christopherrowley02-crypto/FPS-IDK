class_name MovementState
extends RefCounted
## Everything MovementSim needs between ticks, besides the body's transform and
## velocity. Plain values only, so it can be copied for rewind and replay.

enum Mode { GROUND, AIR, SLIDE, MANTLE }
enum Stance { STAND, CROUCH }
enum Sprint { NONE, SPRINT, TACTICAL }

## Events raised during the last step (bit flags from MovementSim.Event).
var events: int = 0
var mode: Mode = Mode.GROUND
var stance: Stance = Stance.STAND
var sprint: Sprint = Sprint.NONE
## Set by a crouch press while sprint is held; sprint stays off until it is released.
var sprint_blocked: bool = false
var weapon_class: StringName = &"ar"
var yaw: float = 0.0
var pitch: float = 0.0
var prev_buttons: int = 0

# Input buffers: seconds since the press, or -1 when there is no pending press.
var jump_age: float = -1.0
var crouch_age: float = -1.0
var tactical_age: float = -1.0

var tactical_left: float = 0.0
var tactical_recharge_left: float = 0.0

var slide_elapsed: float = 0.0
var slide_launch: float = 0.0
var slide_dir: Vector3 = Vector3.FORWARD
var slide_chain: int = 0
var time_since_slide: float = 1000.0
var slide_cooldown_left: float = 0.0

var air_time: float = 0.0
var grounded_time: float = 1000.0
var jumped_since_ground: bool = false
var jump_chain: int = 0
var ground_y: float = 0.0
var land_speed: float = 0.0
## Height followed down a step this tick (camera smoothing).
var step_down_height: float = 0.0
var step_up_height: float = 0.0

var mantle_from: Vector3 = Vector3.ZERO
var mantle_to: Vector3 = Vector3.ZERO
var mantle_elapsed: float = 0.0
var mantle_duration: float = 0.0
var mantle_height: float = 0.0


func copy() -> MovementState:
	var c: MovementState = MovementState.new()
	for prop: Dictionary in get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			c.set(prop["name"], get(prop["name"]))
	return c
