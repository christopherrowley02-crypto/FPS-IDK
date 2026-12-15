extends TestCase
## Gyro aiming: off, ADS-only and always modes, own sensitivity, axis mapping.

var _settings: InputSettings
var _tuning: LookTuning


func before_each() -> void:
	_settings = (load("res://data/input/input_settings.tres") as InputSettings).duplicate() as InputSettings
	_tuning = load("res://data/input/look_tuning.tres") as LookTuning


func test_off_by_default_in_data() -> void:
	var gyro: GyroInput = GyroInput.new()
	gyro.poll(Vector3(1, 1, 0), 1.0, _settings, _tuning, false, 1.0)
	assert_eq(gyro.look, Vector2.ZERO)


func test_always_mode_maps_screen_axes_to_yaw_and_pitch() -> void:
	_settings.gyro_mode = InputSettings.GyroMode.ALWAYS
	var gyro: GyroInput = GyroInput.new()
	gyro.poll(Vector3(0.0, 0.5, 0.0), 0.1, _settings, _tuning, false, 1.0)
	assert_near(gyro.look.x, 0.05 * _tuning.gyro_multiplier, 1e-6, "turning the phone left turns left")
	assert_near(gyro.look.y, 0.0, 1e-6)
	gyro.look = Vector2.ZERO
	gyro.poll(Vector3(0.5, 0.0, 0.3), 0.1, _settings, _tuning, false, 1.0)
	assert_near(gyro.look.y, 0.05 * _tuning.gyro_multiplier, 1e-6, "tilting the top back looks up")
	assert_near(gyro.look.x, 0.0, 1e-6, "roll about the screen normal is ignored")


func test_ads_only_mode() -> void:
	_settings.gyro_mode = InputSettings.GyroMode.ADS_ONLY
	var gyro: GyroInput = GyroInput.new()
	var ads: float = _settings.gyro_ads / 100.0
	gyro.poll(Vector3(0.0, 1.0, 0.0), 0.1, _settings, _tuning, false, 1.0)
	assert_eq(gyro.look, Vector2.ZERO, "not while hip-firing")
	gyro.poll(Vector3(0.0, 1.0, 0.0), 0.1, _settings, _tuning, true, ads)
	assert_near(gyro.look.x, 0.1 * _tuning.gyro_multiplier * ads, 1e-6, "while aiming")


func test_horizontal_and_vertical_sensitivity() -> void:
	_settings.gyro_mode = InputSettings.GyroMode.ALWAYS
	_settings.gyro_sens_h = 75
	_settings.gyro_sens_v = 25
	var gyro: GyroInput = GyroInput.new()
	gyro.poll(Vector3(1.0, 1.0, 0.0), 0.1, _settings, _tuning, false, 1.0)
	assert_near(gyro.look.x, 0.1 * _tuning.gyro_multiplier * 2.0, 1e-6, "75: twice the base")
	assert_near(gyro.look.y, 0.1 * _tuning.gyro_multiplier * 0.5, 1e-6, "25: half the base")
