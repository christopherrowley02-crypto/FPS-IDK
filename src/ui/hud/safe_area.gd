class_name SafeArea
extends RefCounted
## The screen's safe area (notches, rounded corners) in a Control's coordinates.


## The part of `control`'s rect that is inside the display's safe area. On desktop
## platforms this is the whole rect.
static func rect(control: Control) -> Rect2:
	return _clip(Rect2(Vector2.ZERO, control.size), control.get_viewport())


## The viewport's visible rect (canvas coordinates) clipped to the safe area.
static func viewport_rect(viewport: Viewport) -> Rect2:
	return _clip(viewport.get_visible_rect(), viewport)


static func _clip(full: Rect2, viewport: Viewport) -> Rect2:
	if not InputDeviceTracker.is_touch_platform():
		return full
	var window_safe: Rect2i = DisplayServer.get_display_safe_area()
	var to_canvas: Transform2D = viewport.get_final_transform().affine_inverse()
	var screen_origin: Vector2i = DisplayServer.window_get_position()
	var safe: Rect2 = to_canvas * Rect2(Vector2(window_safe.position - screen_origin), Vector2(window_safe.size))
	return full.intersection(safe) if full.intersects(safe) else full
