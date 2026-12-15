class_name WeaponStatus
extends Control
## The weapon in hand, top right inside the safe area (left of the menu button):
## rounds in the magazine (red when low), spare rounds and the weapon's name.

@export var config: HudConfig

var combat: PlayerCombat
var _shown: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func attach(target: PlayerCombat) -> void:
	combat = target


## "ammo / reserve" as drawn.
func ammo_text() -> String:
	var slot: WeaponSlotState = combat.slot() if combat != null else null
	return "%d / %d" % [slot.ammo, slot.reserve] if slot != null else ""


func weapon_name() -> String:
	var w: WeaponConfig = combat.weapon() if combat != null else null
	return w.display_name if w != null else ""


func is_low() -> bool:
	var w: WeaponConfig = combat.weapon() if combat != null else null
	var slot: WeaponSlotState = combat.slot() if combat != null else null
	return w != null and slot != null and slot.ammo <= ceili(w.mag_size * config.ammo_low_fraction)


func _process(_delta: float) -> void:
	var now: String = "%s|%s|%s" % [weapon_name(), ammo_text(), is_low()]
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	var slot: WeaponSlotState = combat.slot() if combat != null else null
	if slot == null:
		return
	var safe: Rect2 = SafeArea.rect(self)
	var h: float = safe.size.y
	var m: float = config.margin * h
	var font: Font = get_theme_default_font()
	var big: int = maxi(roundi(config.ammo_font * h), 10)
	var small: int = maxi(roundi(config.small_font * h), 8)
	var right: float = safe.end.x - m - config.menu_corner * h
	var top: float = safe.position.y + m
	var reserve: String = " / %d" % slot.reserve
	var reserve_w: float = font.get_string_size(reserve, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	var ammo_color: Color = config.ammo_low_color if is_low() else config.ammo_color
	var shadow: Color = Color(0, 0, 0, 0.7)
	var ammo_pos: Vector2 = Vector2(right - reserve_w, top + big)
	_text(font, ammo_pos, str(slot.ammo), HORIZONTAL_ALIGNMENT_RIGHT, big, ammo_color, shadow)
	_text(font, Vector2(right - reserve_w, top + big), reserve, HORIZONTAL_ALIGNMENT_LEFT, small, config.ammo_color, shadow)
	_text(font, Vector2(right, top + big + small * 1.3), weapon_name(), HORIZONTAL_ALIGNMENT_RIGHT, small,
			config.ammo_color, shadow)


## Text anchored at `pos`: its left end (LEFT) or right end (RIGHT) on the baseline.
func _text(font: Font, pos: Vector2, s: String, align: HorizontalAlignment, font_size: int, color: Color,
		shadow: Color) -> void:
	var p: Vector2 = pos
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, shadow)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
