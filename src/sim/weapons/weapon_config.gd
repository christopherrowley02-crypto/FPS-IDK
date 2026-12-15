class_name WeaponConfig
extends Resource
## One weapon's stats (SPEC §4). Values live in res://data/weapons/*.tres; script
## defaults are zero so a missing value is obvious. Angles are degrees, times seconds,
## distances metres. Presentation (model, sounds) lives in WeaponVisuals.

enum FireMode { AUTO, SEMI, BOLT }

@export var id: StringName = &""
@export var display_name: String = ""
## Movement class for ADS speed (MovementConfig.ads_speed_by_weapon_class).
@export var weapon_class: StringName = &""
@export var fire_mode: FireMode = FireMode.AUTO
## Rounds per minute. For a bolt action this sets the bolt cycle.
@export var rpm: float = 0.0

@export_group("Damage")
## Damage brackets: bracket i applies from range_starts[i] metres up to the next start.
@export var range_starts: PackedFloat32Array = []
## Torso damage per bracket.
@export var range_damage: PackedFloat32Array = []
## Hit zone -> damage multiplier (HitZone names).
@export var zone_multipliers: Dictionary[StringName, float] = {}
## Bullets stop after this distance.
@export var max_range: float = 0.0

@export_group("Ammo")
@export var mag_size: int = 0
## Spare rounds carried at spawn.
@export var reserve_ammo: int = 0

@export_group("Reload")
## Reload with rounds left in the magazine: total time, and when the new magazine is
## in (ammo counts from then, and the reload can be cancelled).
@export var tactical_reload_time: float = 0.0
@export var tactical_mag_in_time: float = 0.0
## Reload from empty.
@export var empty_reload_time: float = 0.0
@export var empty_mag_in_time: float = 0.0

@export_group("Handling")
@export var ads_time: float = 0.0
## Optic magnification while aiming: the view's field of view is divided by this.
@export var ads_zoom: float = 0.0
## Swapping: putting this weapon away, and bringing it up.
@export var lower_time: float = 0.0
@export var raise_time: float = 0.0
## Delay before the first shot after sprint, tactical sprint or starting a slide ends.
@export var sprint_to_fire_time: float = 0.0
@export var tactical_sprint_to_fire_time: float = 0.0
@export var slide_to_fire_time: float = 0.0

@export_group("Accuracy")
## Hip-fire cone (half angle). ADS fire has no spread: it goes where the sight points.
@export var hip_spread: float = 0.0
## Added at CombatConfig.spread_full_move_speed or faster.
@export var hip_spread_moving: float = 0.0
## Added while airborne.
@export var hip_spread_airborne: float = 0.0
## Sight sway amplitude while aiming: on the ground, and airborne.
@export var ads_sway: float = 0.0
@export var ads_sway_airborne: float = 0.0
## How fast the sway amplitude moves between those values, degrees per second.
@export var sway_change_rate: float = 0.0

@export_group("Recoil")
## View kick per shot of a burst (x = right, y = up). The last entry repeats.
@export var recoil_pattern: PackedVector2Array = []
## Random extra kick per shot, up to ± this.
@export var recoil_random: Vector2 = Vector2.ZERO
## Kick multiplier for hip fire (ADS is 1).
@export var hip_recoil_multiplier: float = 0.0
## After the last shot, the view starts returning after this delay, at this rate.
@export var recoil_recovery_delay: float = 0.0
@export var recoil_recovery_rate: float = 0.0

@export_group("Muzzle")
## Muzzle position relative to the eye (x right, y up, -z forward): hip and aimed.
@export var muzzle_offset_hip: Vector3 = Vector3.ZERO
@export var muzzle_offset_ads: Vector3 = Vector3.ZERO


## Seconds between shots.
func fire_interval() -> float:
	return 60.0 / rpm if rpm > 0.0 else 0.0


## Torso damage at `distance` metres.
func damage_at(distance: float) -> float:
	var damage: float = 0.0
	for i: int in range_starts.size():
		if distance + 1e-4 >= range_starts[i]:
			damage = range_damage[i]
	return damage


## Index of the bracket that covers `distance`.
func bracket_at(distance: float) -> int:
	var index: int = 0
	for i: int in range_starts.size():
		if distance + 1e-4 >= range_starts[i]:
			index = i
	return index


func zone_multiplier(zone: StringName) -> float:
	return zone_multipliers.get(zone, 1.0)


## Hits on `zone` at `distance` needed to take `health` hit points.
func shots_to_kill(distance: float, zone: StringName, health: float) -> int:
	var per_hit: float = damage_at(distance) * zone_multiplier(zone)
	if per_hit <= 0.0:
		return 0
	return ceili(health / per_hit - 1e-6)


## SPEC §4 ideal time to kill: (shots - 1) * 60000 / RPM, in milliseconds.
func ideal_ttk_ms(shots: int) -> float:
	return maxf(0.0, shots - 1) * fire_interval() * 1000.0
