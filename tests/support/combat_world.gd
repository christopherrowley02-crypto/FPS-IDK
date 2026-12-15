class_name CombatWorld
extends MovementWorld
## Test fixture for weapons: MovementWorld's floor plus a Soldier (PlayerBody with
## Health, hit zones and PlayerCombat), target dummies and surface panels, and a
## perfect-aim helper that cancels recoil and sway the way a flawless player would.

const SOLDIER_SCENE: PackedScene = preload("res://src/sim/player/soldier.tscn")
const COMBAT_CONFIG: CombatConfig = preload("res://data/combat/combat.tres")
const LAYOUT: HitboxLayout = preload("res://data/combat/hitboxes.tres")
const MK4: WeaponConfig = preload("res://data/weapons/mk4.tres")
const H5: WeaponConfig = preload("res://data/weapons/h5.tres")
const R700: WeaponConfig = preload("res://data/weapons/r700.tres")

var combat: PlayerCombat


func spawn_soldier(weapons: Array[WeaponConfig], pos: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> PlayerBody:
	body = SOLDIER_SCENE.instantiate() as PlayerBody
	body.auto_simulate = false
	add_child(body)
	body.teleport(pos, yaw)
	combat = body.combat
	combat.equip_now(weapons)
	return body


## Removes the soldier, targets and panels; keeps the floor.
func reset_world() -> void:
	for child: Node in get_children().slice(1):
		remove_child(child)
		child.free()
	body = null
	combat = null


## A standing target with full health, feet at `pos`.
func add_dummy(pos: Vector3) -> Health:
	var root: Node3D = Node3D.new()
	root.name = "Dummy"
	root.position = pos
	add_child(root)
	var health: Health = Health.new()
	health.name = "Health"
	health.config = COMBAT_CONFIG
	root.add_child(health)
	var boxes: HumanoidHitboxes = HumanoidHitboxes.new()
	boxes.name = "Hitboxes"
	boxes.layout = LAYOUT
	boxes.health = health
	root.add_child(boxes)
	return health


## A thin panel of `surface` (Hitscan.SURFACE_META), centred at `center`.
func add_panel(center: Vector3, size: Vector3, surface: StringName) -> StaticBody3D:
	var panel: StaticBody3D = add_box(center, size)
	panel.set_meta(Hitscan.SURFACE_META, surface)
	return panel


## Centre of a zone on a target whose feet are at `feet` (limb = the right leg).
static func zone_point(feet: Vector3, zone: StringName) -> Vector3:
	match zone:
		HitZone.HEAD:
			return feet + Vector3(0, LAYOUT.head_center_y, 0)
		HitZone.LIMB:
			return feet + Vector3(LAYOUT.leg_offset_x, LAYOUT.leg_top_y * 0.5, 0)
	return feet + Vector3(0, (LAYOUT.torso_bottom_y + LAYOUT.torso_top_y) * 0.5, 0)


## Input that puts the next shot's sight exactly on `point`: the view angles to it,
## minus the recoil and sway the next shot will carry.
func aim_input(point: Vector3, buttons: int, move: Vector2 = Vector2.ZERO) -> PlayerInput:
	var d: Vector3 = (point - combat.eye_position()).normalized()
	var off: Vector2 = WeaponSim.aim_offset(combat.state, combat.config)
	var cmd: PlayerInput = PlayerInput.new()
	cmd.move = move
	cmd.yaw = atan2(-d.x, -d.z) + deg_to_rad(off.x)
	cmd.pitch = asin(d.y) - deg_to_rad(off.y)
	cmd.buttons = buttons
	return cmd


## Holds ADS (looking at `point`) until the sight is fully up.
func raise_sights(point: Vector3) -> void:
	var limit: int = 240
	while combat.state.aim < 1.0 and limit > 0:
		body.simulate(aim_input(point, PlayerInput.ADS))
		limit -= 1


## Aims down sights at `zone` of `target` (feet at `feet`) and fires until it dies:
## held trigger for automatic weapons, a fresh press each other tick otherwise.
## Returns the ticks from the first damaging hit to the kill, or -1.
func measure_ttk(target: Health, feet: Vector3, zone: StringName, limit: int = 600) -> int:
	var point: Vector3 = zone_point(feet, zone)
	raise_sights(point)
	var ticks: Array[int] = []
	var on_hit: Callable = func(info: DamageInfo) -> void: ticks.append(info.tick)
	target.damaged.connect(on_hit)
	var auto: bool = combat.weapon().fire_mode == WeaponConfig.FireMode.AUTO
	for i: int in limit:
		var trigger: int = PlayerInput.FIRE if auto or i % 2 == 0 else 0
		body.simulate(aim_input(point, PlayerInput.ADS | trigger))
		if not target.alive:
			break
	target.damaged.disconnect(on_hit)
	if target.alive or ticks.is_empty():
		return -1
	return ticks[-1] - ticks[0]
