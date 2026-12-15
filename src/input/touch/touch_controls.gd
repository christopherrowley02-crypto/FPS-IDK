class_name TouchControls
extends Control
## The touch HUD (SPEC §8): a floating left stick with push-up sprint lock, a look
## area on the right and round buttons. Every finger is tracked separately, so
## moving, looking, firing and sliding work together. A finger on a fire button also
## aims: dragging it turns the view like the look area. Gadget and plant/defuse
## buttons arrive with the features they drive.
##
## Fire modes (InputSettings.touch_fire_mode): manual; ADS-on-fire (holding fire also
## aims down sights); auto-fire (fires while auto_fire_probe reports an enemy under
## the crosshair; the fire buttons still work). The left fire button is optional.
##
## Sprint lock: push the stick up past the lock marker to sprint hands-free; flick
## into the marker again while sprinting for a tactical sprint; pull the stick down
## to release the lock. Engaging it turns ADS off.

signal sprint_lock_changed(locked: bool)

const BUTTON_BITS: Dictionary[StringName, int] = {
	&"jump": PlayerInput.JUMP,
	&"crouch": PlayerInput.CROUCH,
	&"ads": PlayerInput.ADS,
	&"fire": PlayerInput.FIRE,
	&"fire_left": PlayerInput.FIRE,
	&"reload": PlayerInput.RELOAD,
	&"swap": PlayerInput.SWAP,
}
## Buttons that toggle instead of acting while held.
const TOGGLES: Array[StringName] = [&"ads"]
const FIRE_BUTTONS: Array[StringName] = [&"fire", &"fire_left"]
## Optional button, shown when InputSettings.touch_left_fire is on.
const LEFT_FIRE: StringName = &"fire_left"
## Text for a button with no icon.
const LABELS: Dictionary[StringName, String] = {&"jump": "JUMP", &"crouch": "CROUCH", &"ads": "ADS",
		&"fire": "FIRE", &"fire_left": "FIRE", &"reload": "RELOAD", &"swap": "SWAP"}
const STICK: StringName = &"_stick"
const LOOK: StringName = &"_look"
## Icon key for the sprint-lock marker above the stick.
const SPRINT_LOCK_ICON: StringName = &"_sprint_lock"

@export var touch_layout: TouchLayout
## Action (or SPRINT_LOCK_ICON) -> icon drawn on the button. Placeholder art.
@export var icons: Dictionary[StringName, Texture2D] = {}
## Preview mode (HUD editor): always drawn, never takes input.
@export var preview: bool = false

var collector: LocalInputCollector
## Settings to use without a collector (the HUD editor's preview).
var settings_source: InputSettings
## Returns true while an enemy is under the crosshair (auto-fire). Set by the player rig.
var auto_fire_probe: Callable
var source: InputSource = InputSource.new()
var auto_firing: bool = false
var sprint_locked: bool = false
## Finger index -> role (an action, STICK or LOOK).
var _fingers: Dictionary[int, StringName] = {}
## Look-finger speed per touch index, safe-area heights per second, measured over
## short windows (see LookTuning.touch_speed_window), and the window in progress:
## [start time, distance so far in heights].
var _finger_speed: Dictionary[int, float] = {}
var _speed_window: Dictionary[int, Vector2] = {}
var _stick_base: Vector2 = Vector2.ZERO
var _stick_offset: Vector2 = Vector2.ZERO
var _in_lock_zone: bool = false
var _toggled: Dictionary[StringName, bool] = {}
var _touch_in_use: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if collector != null:
		set_collector(collector)
	var tracker: InputDeviceTracker = get_node_or_null(^"/root/ActiveInput") as InputDeviceTracker
	if tracker != null and not preview:
		tracker.device_changed.connect(_on_device_changed)
		_touch_in_use = tracker.kind == InputDeviceTracker.Kind.TOUCH
	visibility_changed.connect(_on_visibility_changed)
	_refresh_visibility()


## Sends this HUD's input to `c`. Can be called after _ready.
func set_collector(c: LocalInputCollector) -> void:
	collector = c
	collector.attach_touch(source)
	if not collector.suspended_changed.is_connected(_on_suspended_changed):
		collector.suspended_changed.connect(_on_suspended_changed)
	_refresh_visibility()


## Uses `layout` from now on (a saved slot, or the HUD editor's working copy).
func set_touch_layout(layout: TouchLayout) -> void:
	touch_layout = layout
	release_all()


func _on_device_changed(kind: InputDeviceTracker.Kind) -> void:
	_touch_in_use = kind == InputDeviceTracker.Kind.TOUCH
	_refresh_visibility()


func _on_suspended_changed(_suspended: bool) -> void:
	_refresh_visibility()


## Shown while touch is the device in use and no menu holds input; always in preview.
func _refresh_visibility() -> void:
	visible = preview or (_touch_in_use and not _is_suspended())


func _is_suspended() -> bool:
	return collector != null and collector.suspended


func _on_visibility_changed() -> void:
	if not visible:
		release_all()


## Forgets every finger, the sprint lock and toggles.
func release_all() -> void:
	_fingers.clear()
	_toggled.clear()
	auto_firing = false
	_stick_offset = Vector2.ZERO
	_set_sprint_lock(false)
	source.reset()
	queue_redraw()


# --- Geometry --------------------------------------------------------------------

## The safe area in this control's coordinates.
func safe_rect() -> Rect2:
	return SafeArea.rect(self)


## Size unit: the safe area's height, in pixels.
func unit() -> float:
	return safe_rect().size.y


## Safe-area fraction (0..1) to pixels in this control.
func to_px(normalized: Vector2) -> Vector2:
	var r: Rect2 = safe_rect()
	return r.position + normalized * r.size


## Pixels in this control to a safe-area fraction (0..1).
func to_normalized(px: Vector2) -> Vector2:
	var r: Rect2 = safe_rect()
	return (px - r.position) / r.size


func button_center(action: StringName) -> Vector2:
	var b: Vector3 = touch_layout.buttons[action]
	return to_px(Vector2(b.x, b.y))


func button_radius(action: StringName) -> float:
	return touch_layout.buttons[action].z * unit()


func stick_radius_px() -> float:
	return touch_layout.stick_radius * unit()


func settings() -> InputSettings:
	return collector.settings if collector != null else settings_source


## Buttons shown and pressable (the layout minus switched-off optional buttons).
func active_buttons() -> Array[StringName]:
	var list: Array[StringName] = []
	var s: InputSettings = settings()
	for action: StringName in touch_layout.buttons:
		if action == LEFT_FIRE and s != null and not s.touch_left_fire:
			continue
		list.append(action)
	return list


func _button_at(pos: Vector2) -> StringName:
	for action: StringName in active_buttons():
		var reach: float = button_radius(action) + touch_layout.button_hit_slop * unit()
		if pos.distance_to(button_center(action)) <= reach:
			return action
	return &""


func _in_stick_zone(pos: Vector2) -> bool:
	var r: Rect2 = safe_rect()
	var zone: Rect2 = Rect2(r.position + touch_layout.stick_zone.position * r.size,
			touch_layout.stick_zone.size * r.size)
	return zone.has_point(pos)


## True if `pos` is on a visible control in the "touch_blockers" group (menus).
func _blocked(pos: Vector2) -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"touch_blockers"):
		var c: Control = node as Control
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


# --- Input -----------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if preview or _is_suspended():
		return
	if not visible:
		# This node sees the event before the ActiveInput autoload switches to touch.
		_touch_in_use = true
		_refresh_visibility()
	var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
	if touch_event != null:
		if touch_event.pressed:
			_touch_down(touch_event.index, touch_event.position)
		else:
			_touch_up(touch_event.index)
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		_touch_drag(drag.index, drag.position, drag.relative)


func _touch_down(index: int, pos: Vector2) -> void:
	if _fingers.has(index) or _blocked(pos):
		return
	var action: StringName = _button_at(pos)
	if action != &"":
		_fingers[index] = action
		_press_button(action)
	elif _in_stick_zone(pos) and not _fingers.values().has(STICK):
		_fingers[index] = STICK
		_stick_base = pos
		_stick_offset = Vector2.ZERO
		_in_lock_zone = false
		_update_stick()
	elif pos.x >= safe_rect().position.x + touch_layout.look_zone_min_x * safe_rect().size.x \
			and not _fingers.values().has(LOOK):
		_fingers[index] = LOOK
	queue_redraw()


func _touch_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	var role: StringName = _fingers.get(index, &"")
	if role == STICK:
		_stick_offset = pos - _stick_base
		_update_stick()
		queue_redraw()
	elif (role == LOOK or FIRE_BUTTONS.has(role)) and collector != null:
		var settings: InputSettings = collector.settings
		var tuning: LookTuning = collector.tuning
		var per_px: Vector2 = tuning.scales(settings.touch_sens_h, settings.touch_sens_v) \
				* deg_to_rad(tuning.touch_degrees_per_screen_height) / unit() * collector.ads_scale(settings.touch_ads)
		per_px *= 1.0 + acceleration_boost(_measure_speed(index, relative.length() / unit()))
		var invert: float = -1.0 if settings.invert_y else 1.0
		source.look += Vector2(-relative.x * per_px.x, -relative.y * invert * per_px.y)


## Extra turn (0 = none) for a look finger moving at `speed` safe-area heights per
## second: nothing for slow, precise drags, up to the full boost for swipes at
## LookTuning.touch_accel_full_speed.
func acceleration_boost(speed: float) -> float:
	var settings: InputSettings = collector.settings
	var tuning: LookTuning = collector.tuning
	if settings.touch_acceleration <= 0:
		return 0.0
	return settings.touch_acceleration / 100.0 * tuning.touch_accel_max_boost \
			* smoothstep(0.0, tuning.touch_accel_full_speed, speed)


## Adds a drag of `distance` safe-area heights to finger `index` and returns its speed.
## Speed is distance over time across windows of at least touch_speed_window seconds,
## so drags delivered together in one frame count as one movement. (InputEventScreenDrag's
## own velocity is averaged over 0.1 s, too slow to catch the start of a flick.)
func _measure_speed(index: int, distance: float) -> float:
	var now: float = collector.clock.call()
	var window: Vector2 = _speed_window.get(index, Vector2(now, 0.0))
	window.y += distance
	var elapsed: float = now - window.x
	if elapsed >= collector.tuning.touch_speed_window:
		_finger_speed[index] = window.y / elapsed
		window = Vector2(now, 0.0)
	_speed_window[index] = window
	return _finger_speed.get(index, 0.0)


func _touch_up(index: int) -> void:
	var role: StringName = _fingers.get(index, &"")
	_fingers.erase(index)
	_finger_speed.erase(index)
	_speed_window.erase(index)
	if role == STICK:
		_stick_offset = Vector2.ZERO
		_in_lock_zone = false
		_update_stick()
	elif FIRE_BUTTONS.has(role):
		_sync_fire()
	elif BUTTON_BITS.has(role) and not TOGGLES.has(role):
		source.release(BUTTON_BITS[role])
	queue_redraw()


func _press_button(action: StringName) -> void:
	var bit: int = BUTTON_BITS[action]
	if FIRE_BUTTONS.has(action):
		source.press(PlayerInput.FIRE)
		_sync_fire()
	elif TOGGLES.has(action):
		var on: bool = not _toggled.get(action, false)
		_toggled[action] = on
		if on:
			source.press(bit)
		else:
			source.release(bit)
	else:
		source.press(bit)


func is_toggled(action: StringName) -> bool:
	return _toggled.get(action, false)


func _fire_finger_down() -> bool:
	for role: StringName in _fingers.values():
		if FIRE_BUTTONS.has(role):
			return true
	return false


## FIRE is held while a finger is on a fire button or auto-fire has a target; in
## ADS-on-fire mode a fire finger holds ADS too (on top of the ADS toggle).
func _sync_fire() -> void:
	var finger: bool = _fire_finger_down()
	if finger or auto_firing:
		source.held |= PlayerInput.FIRE
	else:
		source.release(PlayerInput.FIRE)
	var s: InputSettings = settings()
	var ads_on_fire: bool = s != null and s.touch_fire_mode == InputSettings.TouchFireMode.ADS_ON_FIRE
	if (ads_on_fire and finger) or is_toggled(&"ads"):
		if source.held & PlayerInput.ADS == 0:
			source.press(PlayerInput.ADS)
	else:
		source.release(PlayerInput.ADS)


func _process(_delta: float) -> void:
	var s: InputSettings = settings()
	var want: bool = false
	if s != null and s.touch_fire_mode == InputSettings.TouchFireMode.AUTO and visible and not preview \
			and not _is_suspended() and auto_fire_probe.is_valid():
		want = auto_fire_probe.call()
	if want != auto_firing:
		auto_firing = want
		if want:
			source.press(PlayerInput.FIRE)
		_sync_fire()


func _update_stick() -> void:
	var radius: float = stick_radius_px()
	var held: bool = _fingers.values().has(STICK)
	var deflection: Vector2 = (_stick_offset / radius).limit_length(1.0) if held else Vector2.ZERO
	var stick: Vector2 = Vector2(deflection.x, -deflection.y)
	var in_zone: bool = held and -_stick_offset.y >= touch_layout.sprint_lock_distance * radius
	if in_zone and not _in_lock_zone:
		_enter_lock_zone()
	_in_lock_zone = in_zone
	if sprint_locked and held and stick.y <= -touch_layout.sprint_unlock_pull:
		_set_sprint_lock(false)
	if sprint_locked:
		source.move = Vector2(stick.x, 1.0).limit_length(1.0)
	else:
		source.move = stick


func _enter_lock_zone() -> void:
	if not sprint_locked:
		_set_sprint_lock(true)
		source.sprint_restart = true
		if is_toggled(&"ads"):
			_toggled[&"ads"] = false
			source.release(PlayerInput.ADS)
			source.latched &= ~PlayerInput.ADS  # cancelled by the HUD, not tapped
	elif collector != null and collector.is_body_sprinting():
		source.request(PlayerInput.TACTICAL_SPRINT)


func _set_sprint_lock(locked: bool) -> void:
	if locked == sprint_locked:
		return
	sprint_locked = locked
	if locked:
		source.press(PlayerInput.SPRINT)
	else:
		source.release(PlayerInput.SPRINT)
		if not _fingers.values().has(STICK):
			source.move = Vector2.ZERO
	sprint_lock_changed.emit(locked)


# --- Drawing (placeholder art, see docs/ASSETS_NEEDED.md) ---------------------------

func _draw() -> void:
	var alpha: float = touch_layout.opacity
	for action: StringName in active_buttons():
		var lit: bool = _fingers.values().has(action) or is_toggled(action)
		draw_button(action, button_center(action), button_radius(action), alpha, lit)
	var held: bool = _fingers.values().has(STICK)
	var base: Vector2 = _stick_base if held else stick_idle_center()
	draw_stick(base, _stick_offset, stick_radius_px(), alpha, held)


## Where the stick is drawn while no thumb is on it.
func stick_idle_center() -> Vector2:
	return to_px(touch_layout.stick_zone.get_center())


## A round button with its icon (or its name if it has none).
func draw_button(action: StringName, center: Vector2, radius: float, alpha: float, lit: bool) -> void:
	draw_circle(center, radius, Color(1, 1, 1, alpha * (0.45 if lit else 0.18)))
	draw_arc(center, radius, 0.0, TAU, 48, Color(1, 1, 1, alpha), 2.0, true)
	var icon: Texture2D = icons.get(action, null)
	if icon != null:
		var side: float = radius * 1.25
		draw_texture_rect(icon, Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)), false,
				Color(1, 1, 1, alpha))
		return
	var font: Font = ThemeDB.fallback_font
	var font_size: int = maxi(12, roundi(unit() * 0.03))
	var label: String = LABELS.get(action, String(action).to_upper())
	var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	draw_string(font, center + Vector2(-text_size.x * 0.5, font_size * 0.35), label,
			HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color(1, 1, 1, alpha))


## The move stick at `base`, its knob pushed by `offset`, and the sprint-lock marker.
func draw_stick(base: Vector2, offset: Vector2, radius_px: float, alpha: float, held: bool) -> void:
	draw_circle(base, radius_px, Color(1, 1, 1, alpha * (0.15 if held else 0.07)))
	draw_arc(base, radius_px, 0.0, TAU, 48, Color(1, 1, 1, alpha * (1.0 if held else 0.4)), 2.0, true)
	var knob: Vector2 = base + offset.limit_length(radius_px)
	draw_circle(knob, radius_px * 0.42, Color(1, 1, 1, alpha * (0.6 if held else 0.25)))
	var lock_pos: Vector2 = base + Vector2(0.0, -touch_layout.sprint_lock_distance * radius_px)
	var lock_color: Color = Color(1.0, 0.8, 0.2, alpha) if sprint_locked else Color(1, 1, 1, alpha * 0.5)
	draw_arc(lock_pos, radius_px * 0.3, 0.0, TAU, 32, lock_color, 2.0, true)
	var icon: Texture2D = icons.get(SPRINT_LOCK_ICON, null)
	if icon != null:
		var side: float = radius_px * 0.42
		draw_texture_rect(icon, Rect2(lock_pos - Vector2(side, side) * 0.5, Vector2(side, side)), false, lock_color)
	else:
		draw_colored_polygon(PackedVector2Array([lock_pos + Vector2(0, -radius_px * 0.16),
				lock_pos + Vector2(radius_px * 0.14, radius_px * 0.08),
				lock_pos + Vector2(-radius_px * 0.14, radius_px * 0.08)]), lock_color)
