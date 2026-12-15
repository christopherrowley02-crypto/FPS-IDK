extends TestCase
## The movement data matches SPEC §3, and the script holds no balance numbers.

const DATA_PATH: String = "res://data/movement/movement.tres"

var _cfg: MovementConfig


func before_all() -> void:
	_cfg = load(DATA_PATH) as MovementConfig


func test_data_file_loads() -> void:
	assert_not_null(_cfg, DATA_PATH)


func test_spec_speeds() -> void:
	assert_near(_cfg.walk_speed, 4.8, 1e-6, "walk")
	assert_near(_cfg.sprint_speed, 6.4, 1e-6, "sprint")
	assert_near(_cfg.tactical_sprint_speed, 7.4, 1e-6, "tactical sprint")
	assert_near(_cfg.tactical_sprint_duration, 2.0, 1e-6, "tactical sprint duration")
	assert_near(_cfg.tactical_sprint_recharge, 4.0, 1e-6, "tactical sprint recharge")
	for weapon_class: StringName in [&"ar", &"smg", &"lmg", &"marksman", &"sniper", &"shotgun", &"pistol"]:
		assert_true(_cfg.ads_speed_by_weapon_class.has(weapon_class), "ADS speed for %s" % weapon_class)
		assert_between(_cfg.ads_speed(weapon_class), 2.8, 3.9, "ADS strafe speed for %s" % weapon_class)


func test_spec_slide() -> void:
	assert_near(_cfg.slide_launch_speed, 8.5, 1e-6, "launch")
	assert_near(_cfg.slide_duration, 0.55, 1e-6, "duration")
	assert_near(_cfg.slide_cancel_window, 0.22, 1e-6, "cancel window")
	assert_near(_cfg.slide_cooldown, 0.6, 1e-6, "cooldown")
	assert_eq(_cfg.slide_chain_factors, PackedFloat32Array([1.0, 0.85, 0.7]), "chain 100/85/70 %")
	assert_near(_cfg.slide_chain_reset_time, 1.5, 1e-6, "chain recovery")
	assert_true(_cfg.slide_decay_exponent > 1.0, "decay is eased, not linear")
	assert_between(_cfg.slide_steer_rate_deg, 1.0, 90.0, "slight steering")
	assert_between(_cfg.slide_cancel_speed_keep, 0.5, 0.99, "cancel keeps part of the speed")


func test_spec_jump_and_forgiveness() -> void:
	assert_near(_cfg.jump_apex_height, 1.0, 1e-6, "jump apex")
	var factors: PackedFloat32Array = _cfg.jump_chain_height_factors
	assert_near(factors[0], 1.0, 1e-6, "first jump at full height")
	for i: int in range(1, factors.size()):
		assert_true(factors[i] < factors[i - 1], "repeated jumps lose height")
	assert_near(_cfg.input_buffer_time, 0.1, 1e-6, "input buffer")
	assert_near(_cfg.coyote_time, 0.08, 1e-6, "coyote time")
	assert_near(_cfg.max_step_height, 0.35, 1e-6, "smooth stairs")
	assert_near(_cfg.mantle_max_height, 1.4, 1e-6, "automatic mantle")


func test_body_dimensions_are_consistent() -> void:
	assert_true(_cfg.slide_height < _cfg.crouch_height and _cfg.crouch_height < _cfg.stand_height,
			"slide < crouch < stand")
	assert_true(_cfg.slide_eye_height < _cfg.slide_height, "slide eye inside the body")
	assert_true(_cfg.crouch_eye_height < _cfg.crouch_height, "crouch eye inside the body")
	assert_true(_cfg.stand_eye_height < _cfg.stand_height, "stand eye inside the body")
	assert_near(_cfg.slide_end_speed, _cfg.crouch_speed, 1e-6, "a slide flows into crouch speed")


func test_script_defaults_are_neutral() -> void:
	var blank: MovementConfig = MovementConfig.new()
	for prop: Dictionary in blank.get_property_list():
		if not (prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var value: Variant = blank.get(prop["name"])
		match typeof(value):
			TYPE_FLOAT, TYPE_INT:
				assert_eq(float(value), 0.0, "%s defaults to 0" % prop["name"])
			TYPE_PACKED_FLOAT32_ARRAY:
				assert_eq((value as PackedFloat32Array).size(), 0, "%s defaults to empty" % prop["name"])
			TYPE_DICTIONARY:
				assert_true((value as Dictionary).is_empty(), "%s defaults to empty" % prop["name"])
			_:
				fail("unexpected exported type for %s" % prop["name"])
