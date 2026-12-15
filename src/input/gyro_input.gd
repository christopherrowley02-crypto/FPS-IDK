class_name GyroInput
extends InputSource
## Gyro aiming. Godot's Android layer rotates sensor axes to the screen, so in
## landscape the rate is X = screen right, Y = screen up, Z = out of the screen,
## counter-clockwise positive (checked in GodotInputHandler.java, 4.8).
## Turning the phone left (+Y) turns the view left (+yaw); tilting its top edge
## back (+X) looks up (+pitch).


## `rate` is Input.get_gyroscope() in rad/s. Gain comes from the horizontal and
## vertical sensitivities on `tuning`'s scale, times `look_scale` (ADS).
func poll(rate: Vector3, delta: float, settings: InputSettings, tuning: LookTuning, ads: bool,
		look_scale: float) -> void:
	match settings.gyro_mode:
		InputSettings.GyroMode.OFF:
			return
		InputSettings.GyroMode.ADS_ONLY:
			if not ads:
				return
	var gain: Vector2 = tuning.scales(settings.gyro_sens_h, settings.gyro_sens_v) * tuning.gyro_multiplier \
			* look_scale
	look += Vector2(rate.y * gain.x, rate.x * gain.y) * delta
