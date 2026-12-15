class_name StickMath
extends RefCounted
## Pure helpers that shape analog stick input.


## Radial deadzone: magnitude at or below `inner` gives zero, at or above `outer`
## gives one, rescaled linearly in between. Direction is kept.
static func apply_deadzone(v: Vector2, inner: float, outer: float) -> Vector2:
	var m: float = v.length()
	if m <= inner or m <= 0.0:
		return Vector2.ZERO
	var span: float = maxf(outer - inner, 1e-4)
	return v / m * clampf((m - inner) / span, 0.0, 1.0)


## Response curve on the magnitude of an already deadzoned vector.
static func apply_curve(v: Vector2, curve: InputSettings.ResponseCurve) -> Vector2:
	var m: float = v.length()
	if m <= 0.0:
		return v
	return v / m * curve_magnitude(m, curve)


## LINEAR: output = input. STANDARD: squared, finer control near the centre.
## DYNAMIC: smoothstep, fine near the centre and quick through the middle.
static func curve_magnitude(m: float, curve: InputSettings.ResponseCurve) -> float:
	var x: float = clampf(m, 0.0, 1.0)
	match curve:
		InputSettings.ResponseCurve.STANDARD:
			return x * x
		InputSettings.ResponseCurve.DYNAMIC:
			return x * x * (3.0 - 2.0 * x)
	return x
