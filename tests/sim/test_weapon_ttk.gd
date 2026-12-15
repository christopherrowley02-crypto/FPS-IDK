extends TestCase
## Milestone 2 gate (SPEC §11): measured TTK matches the SPEC §4 table within one
## tick, for every weapon, damage bracket and hit zone, with the real simulation
## (fire-rate timing, hitscan, hit zones, health) and flawless aim.

const MS_PER_TICK: float = 1000.0 / 60.0

var _w: CombatWorld


func before_each() -> void:
	_w = CombatWorld.new()
	add_child(_w)


func after_each() -> void:
	_w.free()


func _weapons() -> Array[WeaponConfig]:
	return [CombatWorld.MK4, CombatWorld.H5, CombatWorld.R700]


func test_spec_table_values() -> void:
	await wait_physics_ticks(1)
	assert_eq(CombatWorld.COMBAT_CONFIG.max_health, 100.0, "100 HP")
	var mk4: WeaponConfig = CombatWorld.MK4
	assert_eq(mk4.display_name, "MK4 Carbine")
	assert_eq(mk4.weapon_class, &"ar")
	assert_eq(mk4.rpm, 800.0)
	assert_eq(mk4.damage_at(0.0), 28.0, "MK4 torso damage close")
	assert_eq(mk4.shots_to_kill(0.0, HitZone.TORSO, 100.0), 4)
	assert_near(mk4.ideal_ttk_ms(4), 225.0, 1e-3)
	var h5: WeaponConfig = CombatWorld.H5
	assert_eq(h5.display_name, "H-5")
	assert_eq(h5.weapon_class, &"smg")
	assert_eq(h5.rpm, 800.0)
	assert_eq(h5.damage_at(0.0), 26.0, "H-5 torso damage close")
	assert_eq(h5.shots_to_kill(0.0, HitZone.TORSO, 100.0), 4)
	assert_near(h5.ideal_ttk_ms(4), 225.0, 1e-3, "H-5 close")
	var far: float = h5.range_starts[-1]
	assert_near(h5.ideal_ttk_ms(h5.shots_to_kill(far, HitZone.TORSO, 100.0)), 300.0, 1e-3, "H-5 at range")
	var r700: WeaponConfig = CombatWorld.R700
	assert_eq(r700.display_name, "R700 Long")
	assert_eq(r700.weapon_class, &"sniper")
	assert_eq(r700.fire_mode, WeaponConfig.FireMode.BOLT)
	assert_eq(r700.damage_at(0.0), 120.0)
	for d: float in [5.0, 50.0, 150.0, r700.max_range - 1.0]:
		assert_eq(r700.shots_to_kill(d, HitZone.TORSO, 100.0), 1, "R700 one shot to the torso at %d m" % d)
		assert_eq(r700.shots_to_kill(d, HitZone.HEAD, 100.0), 1, "R700 one shot to the head at %d m" % d)
	assert_eq(r700.shots_to_kill(5.0, HitZone.LIMB, 100.0), 2, "R700 limbs are not a one-shot (D-035)")


func test_zone_multipliers() -> void:
	await wait_physics_ticks(1)
	for w: WeaponConfig in [CombatWorld.MK4, CombatWorld.H5]:
		assert_eq(w.zone_multiplier(HitZone.TORSO), 1.0, "%s torso" % w.id)
		assert_eq(w.zone_multiplier(HitZone.LIMB), 0.9, "%s limbs" % w.id)
		assert_eq(w.zone_multiplier(HitZone.HEAD), 1.5, "%s head" % w.id)
	assert_eq(CombatWorld.R700.zone_multiplier(HitZone.TORSO), 1.0)
	assert_eq(CombatWorld.R700.zone_multiplier(HitZone.HEAD), 1.5)


func test_table_lists_every_weapon_bracket_and_zone() -> void:
	await wait_physics_ticks(1)
	var table: Array[TtkTable.Row] = TtkTable.rows(_weapons(), 100.0, 60)
	var expected: int = 0
	for w: WeaponConfig in _weapons():
		expected += w.range_starts.size() * HitZone.ALL.size()
	assert_eq(table.size(), expected)
	var text: String = TtkTable.format(table)
	for w: WeaponConfig in _weapons():
		assert_true(text.contains(w.display_name), w.display_name)


func test_measured_ttk_matches_table_within_one_tick() -> void:
	await wait_physics_ticks(1)
	for row: TtkTable.Row in TtkTable.rows(_weapons(), 100.0, 60):
		var span: float = 10.0 if is_inf(row.range_to) else row.range_to - row.range_from
		var distance: float = row.range_from + minf(5.0, span * 0.5)
		_w.reset_world()
		_w.spawn_soldier([row.weapon])
		var feet: Vector3 = Vector3(0, 0, -distance)
		var target: Health = _w.add_dummy(feet)
		var ticks: int = _w.measure_ttk(target, feet, row.zone)
		var label: String = "%s %s at %.0f m" % [row.weapon.display_name, row.zone, distance]
		assert_true(ticks >= 0, "%s: target killed" % label)
		var measured_ms: float = ticks * MS_PER_TICK
		assert_true(absf(measured_ms - row.ideal_ms) <= MS_PER_TICK + 1e-3,
				"%s: measured %.1f ms vs table %.1f ms" % [label, measured_ms, row.ideal_ms])
		assert_eq(ticks, row.ticks, "%s: tick count" % label)


func test_ttk_holds_at_long_range() -> void:
	await wait_physics_ticks(1)
	for case: Array in [[CombatWorld.MK4, 120.0, 14], [CombatWorld.H5, 80.0, 18], [CombatWorld.R700, 200.0, 0]]:
		var w: WeaponConfig = case[0]
		_w.reset_world()
		_w.spawn_soldier([w])
		var feet: Vector3 = Vector3(0, 0, -float(case[1]))
		var target: Health = _w.add_dummy(feet)
		assert_eq(_w.measure_ttk(target, feet, HitZone.TORSO), int(case[2]), "%s at %d m" % [w.id, case[1]])
