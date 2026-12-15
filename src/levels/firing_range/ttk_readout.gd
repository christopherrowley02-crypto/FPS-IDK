class_name TtkReadout
extends PanelContainer
## The firing range's TTK readout, top centre: the last kill measured (weapon,
## distance, time from first hit to kill in ms and ticks, shots and hits per zone)
## against the TTK table for that weapon and distance, and the table for the weapon
## in hand. Top centre; while the debug overlay is shown it sits beside it, or under
## it where the screen is too narrow, and it keeps clear of the `keep_clear` panels.

const MARGIN: float = 12.0

var meter: TtkMeter
var combat: PlayerCombat
## HUD panels the readout must not cover (e.g. the controls help, top right).
var keep_clear: Array[Control] = []
var _label: Label
var _weapon_id: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.08, 0.72)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	add_theme_stylebox_override(&"panel", style)
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 14)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	set_anchors_preset(Control.PRESET_TOP_LEFT)


func attach(ttk_meter: TtkMeter, player_combat: PlayerCombat) -> void:
	meter = ttk_meter
	combat = player_combat
	meter.measured.connect(func(_r: TtkMeter.Reading) -> void: refresh())
	refresh()


func _process(_delta: float) -> void:
	var w: WeaponConfig = combat.weapon() if combat != null else null
	var id: StringName = w.id if w != null else &""
	if id != _weapon_id:
		refresh()
	place()


## Top centre of the safe area. With the debug overlay shown: beside it if there is
## room before the first `keep_clear` panel at that height, otherwise under it.
func place() -> void:
	var safe: Rect2 = SafeArea.viewport_rect(get_viewport())
	var top: float = safe.position.y + MARGIN
	var centred: float = safe.get_center().x - size.x * 0.5
	var overlay: Rect2 = DebugOverlay.panel_rect()
	if not overlay.has_area():
		position = Vector2(maxf(safe.position.x + MARGIN, centred), top)
		return
	var x: float = maxf(overlay.end.x + MARGIN, centred)
	var right: float = safe.end.x - MARGIN
	for c: Control in keep_clear:
		var r: Rect2 = c.get_global_rect()
		if c.is_visible_in_tree() and r.position.y < top + size.y and r.end.y > top:
			right = minf(right, r.position.x - MARGIN)
	if x + size.x <= right:
		position = Vector2(x, top)
	else:
		position = Vector2(overlay.position.x, overlay.end.y + MARGIN)


## The text shown.
func text() -> String:
	return _label.text


func refresh() -> void:
	var lines: PackedStringArray = []
	var r: TtkMeter.Reading = meter.last if meter != null else null
	if r == null or r.weapon == null:
		lines.append("Kill a target to measure time to kill")
	else:
		lines.append("%s · %.1f m · %d ms (%d ticks)" % [r.weapon.display_name, r.distance, roundi(r.ms), r.ticks])
		var zones: PackedStringArray = []
		for zone: StringName in HitZone.ALL:
			if r.zone_hits.has(zone):
				zones.append("%d %s" % [r.zone_hits[zone], zone])
		lines.append("%d shots, %d hits: %s%s" % [r.shots, r.hits, ", ".join(zones),
				" · through cover" if r.penetrated else ""])
		var zone: StringName = r.single_zone()
		var row: TtkTable.Row = r.row(zone) if zone != &"" else null
		if row != null and r.shots == r.hits and not r.penetrated:
			var verdict: String = "matches the table"
			if r.ticks == row.ticks - 1:
				verdict = "within one tick: the first hit came mid-burst"
			elif r.ticks != row.ticks:
				verdict = "off by %d ticks" % (r.ticks - row.ticks)
			lines.append("Table, all %s: %d shots, %d ticks (%d ms) · %s" % [zone, row.shots, row.ticks,
					roundi(row.tick_ms), verdict])
		else:
			lines.append("Misses, mixed zones or cover: compare with the table")
	var w: WeaponConfig = combat.weapon() if combat != null else null
	_weapon_id = w.id if w != null else &""
	if w != null and meter != null:
		lines.append_array(_table_lines(w))
	_label.text = "\n".join(lines)
	reset_size()


## Shots to kill and time per zone for each of `w`'s damage brackets.
func _table_lines(w: WeaponConfig) -> PackedStringArray:
	var lines: PackedStringArray = ["%s: shots to kill (ms)" % w.display_name]
	for b: int in w.range_starts.size():
		var rows: Array[TtkTable.Row] = meter.table_rows(w, w.range_starts[b])
		var span: String = "%d+ m" % roundi(w.range_starts[b]) if b + 1 == w.range_starts.size() \
				else "%d-%d m" % [roundi(w.range_starts[b]), roundi(w.range_starts[b + 1])]
		var cells: PackedStringArray = []
		for r: TtkTable.Row in rows:
			cells.append("%s %d (%d)" % [r.zone, r.shots, roundi(r.tick_ms)])
		lines.append("%s   %s" % [span, " · ".join(cells)])
	return lines
