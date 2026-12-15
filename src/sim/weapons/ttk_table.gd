class_name TtkTable
extends RefCounted
## SPEC §4 time-to-kill table for every weapon, build, damage bracket and hit zone.
## TTK is (shots - 1) * 60000 / RPM. Shots land on 60 Hz ticks, so the tick column
## is what the simulation can actually achieve: the ideal rounded up to whole ticks.
## Run tools/ttk_table.sh after every balance change.

## Builds the table can compare. Attachments arrive with the gunsmith (Milestone 4);
## until then every weapon has its base build only.
const BASE_BUILD: StringName = &"base"


class Row:
	var weapon: WeaponConfig
	var build: StringName = BASE_BUILD
	var bracket: int = 0
	var range_from: float = 0.0
	## INF for the last bracket.
	var range_to: float = INF
	var zone: StringName = &""
	var damage: float = 0.0
	var shots: int = 0
	var ideal_ms: float = 0.0
	var ticks: int = 0
	var tick_ms: float = 0.0


static func rows(weapons: Array[WeaponConfig], health: float, tick_rate: int) -> Array[Row]:
	var out: Array[Row] = []
	for w: WeaponConfig in weapons:
		for b: int in w.range_starts.size():
			for zone: StringName in HitZone.ALL:
				var row: Row = Row.new()
				row.weapon = w
				row.bracket = b
				row.range_from = w.range_starts[b]
				row.range_to = w.range_starts[b + 1] if b + 1 < w.range_starts.size() else INF
				row.zone = zone
				row.damage = w.range_damage[b] * w.zone_multiplier(zone)
				row.shots = w.shots_to_kill(row.range_from, zone, health)
				row.ideal_ms = w.ideal_ttk_ms(row.shots)
				row.ticks = ceili(row.ideal_ms / 1000.0 * tick_rate - 1e-6)
				row.tick_ms = row.ticks * 1000.0 / tick_rate
				out.append(row)
	return out


static func format(table: Array[Row]) -> String:
	var lines: PackedStringArray = []
	lines.append("%-12s %-6s %-11s %-6s %7s %6s %9s %6s %9s" % ["weapon", "build", "range (m)", "zone",
			"damage", "shots", "ideal ms", "ticks", "tick ms"])
	for r: Row in table:
		var span: String = "%d+" % roundi(r.range_from) if is_inf(r.range_to) \
				else "%d-%d" % [roundi(r.range_from), roundi(r.range_to)]
		lines.append("%-12s %-6s %-11s %-6s %7.1f %6d %9.1f %6d %9.1f" % [r.weapon.display_name, r.build, span,
				r.zone, r.damage, r.shots, r.ideal_ms, r.ticks, r.tick_ms])
	return "\n".join(lines)
