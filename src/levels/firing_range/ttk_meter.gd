class_name TtkMeter
extends RefCounted
## Measures the player's kills in the firing range: from the tick of the first
## damaging hit on a target to the tick of the kill, with the shots fired in between
## and where they hit, and looks up the TTK table rows for that weapon and distance
## so the readout can compare them.

signal measured(reading: Reading)


class Reading:
	var weapon: WeaponConfig
	## Metres to the killing hit.
	var distance: float = 0.0
	var ticks: int = 0
	var ms: float = 0.0
	## Shots fired from the first hit to the kill (misses included) and the hits.
	var shots: int = 0
	var hits: int = 0
	var zone_hits: Dictionary[StringName, int] = {}
	var penetrated: bool = false
	## Table rows for this weapon's bracket at `distance` (one per zone).
	var table: Array[TtkTable.Row] = []

	## The zone every hit landed in, or &"" for a mix.
	func single_zone() -> StringName:
		return zone_hits.keys()[0] if zone_hits.size() == 1 else &""

	## The table row a kill with every hit in `zone` matches.
	func row(zone: StringName) -> TtkTable.Row:
		for r: TtkTable.Row in table:
			if r.zone == zone:
				return r
		return null


class Tracking:
	var first_tick: int = 0
	var shots: int = 0
	var hits: int = 0
	var zone_hits: Dictionary[StringName, int] = {}
	var penetrated: bool = false


var weapons: Array[WeaponConfig] = []
var max_health: float = 0.0
var tick_rate: int = 60
## The latest reading, or null.
var last: Reading

var _tracking: Dictionary[Health, Tracking] = {}


func _init(weapon_list: Array[WeaponConfig], health_points: float, ticks_per_second: int) -> void:
	weapons = weapon_list
	max_health = health_points
	tick_rate = ticks_per_second


func watch(combat: PlayerCombat) -> void:
	combat.shot_fired.connect(_on_shot)
	combat.hit_confirmed.connect(_on_hit)


## Forgets targets hit but not killed (range reset).
func clear() -> void:
	_tracking.clear()


## The table rows for `weapon` in the bracket that covers `distance`.
func table_rows(weapon: WeaponConfig, distance: float) -> Array[TtkTable.Row]:
	var rows: Array[TtkTable.Row] = []
	for r: TtkTable.Row in TtkTable.rows([weapon], max_health, tick_rate):
		if distance >= r.range_from and distance < r.range_to:
			rows.append(r)
	return rows


func _on_shot(_shot: ShotResult) -> void:
	for t: Tracking in _tracking.values():
		t.shots += 1


func _on_hit(info: DamageInfo) -> void:
	var target: Health = info.target
	if target == null:
		return
	var t: Tracking = _tracking.get(target, null) as Tracking
	if t == null:
		t = Tracking.new()
		t.first_tick = info.tick
		t.shots = 1
		_tracking[target] = t
		target.restored.connect(func() -> void: _tracking.erase(target), CONNECT_ONE_SHOT)
	t.hits += 1
	t.zone_hits[info.zone] = t.zone_hits.get(info.zone, 0) + 1
	t.penetrated = t.penetrated or info.penetrated > 0
	if not info.killed:
		return
	_tracking.erase(target)
	var r: Reading = Reading.new()
	for w: WeaponConfig in weapons:
		if w.id == info.weapon_id:
			r.weapon = w
	r.distance = info.distance
	r.ticks = info.tick - t.first_tick
	r.ms = r.ticks * 1000.0 / tick_rate
	r.shots = t.shots
	r.hits = t.hits
	r.zone_hits = t.zone_hits
	r.penetrated = t.penetrated
	if r.weapon != null:
		r.table = table_rows(r.weapon, r.distance)
	last = r
	measured.emit(r)
