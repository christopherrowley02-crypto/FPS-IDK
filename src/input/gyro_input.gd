class_name GyroInput
extends InputSource
## Gyro aiming. Godot's Android layer rotates sensor axes to the screen, so in
## landscape the rate is X = screen right, Y = screen up, Z = out of the screen,
## counter-clockwise positive (checked in GodotInputHandler.java, 4.8).
## Turning the phone left (+Y) turns the view left (+yaw); tilting its top edge
## back (+X) looks up (+pitch).


## `rate` is Input.get_gyroscope() in rad/s.
func poll(rate: Vector3, delta: float, settings: InputSettings, ads: bool) -> void:
	match settings.gyro_mode:
		InputSettings.GyroMode.OFF:
			return
		InputSettings.GyroMode.ADS_ONLY:
			if not ads:
				return
	var scale: float = settings.gyro_sensitivity * (settings.gyro_ads_multiplier if ads else 1.0)
	look += Vector2(rate.y, rate.x) * delta * scale
