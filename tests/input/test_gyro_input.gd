extends TestCase
## Gyro aiming: off, ADS-only and always modes, own sensitivity, axis mapping.

var _settings: InputSettings


func before_each() -> void:
	_settings = (load("res://data/input/input_settings.tres") as InputSettings).duplicate() as InputSettings


func test_off_by_default_in_data() -> void:
	var gyro: GyroInput = GyroInput.new()
	gyro.poll(Vector3(1, 1, 0), 1.0, _settings, false)
	assert_eq(gyro.look, Vector2.ZERO)


func test_always_mode_maps_screen_axes_to_yaw_and_pitch() -> void:
	_settings.gyro_mode = InputSettings.GyroMode.ALWAYS
	var gyro: GyroInput = GyroInput.new()
	gyro.poll(Vector3(0.0, 0.5, 0.0), 0.1, _settings, false)
	assert_near(gyro.look.x, 0.05 * _settings.gyro_sensitivity, 1e-6, "turning the phone left turns left")
	assert_near(gyro.look.y, 0.0, 1e-6)
	gyro.look = Vector2.ZERO
	gyro.poll(Vector3(0.5, 0.0, 0.3), 0.1, _settings, false)
	assert_near(gyro.look.y, 0.05 * _settings.gyro_sensitivity, 1e-6, "tilting the top back looks up")
	assert_near(gyro.look.x, 0.0, 1e-6, "roll about the screen normal is ignored")


func test_ads_only_mode() -> void:
	_settings.gyro_mode = InputSettings.GyroMode.ADS_ONLY
	var gyro: GyroInput = GyroInput.new()
	gyro.poll(Vector3(0.0, 1.0, 0.0), 0.1, _settings, false)
	assert_eq(gyro.look, Vector2.ZERO, "not while hip-firing")
	gyro.poll(Vector3(0.0, 1.0, 0.0), 0.1, _settings, true)
	assert_near(gyro.look.x, 0.1 * _settings.gyro_sensitivity * _settings.gyro_ads_multiplier, 1e-6, "while aiming")
