extends SceneTree
## Prints the SPEC §4 TTK table for every weapon in res://data/weapons/.
## Run: tools/ttk_table.sh (after every balance change).

const WEAPON_DIR: String = "res://data/weapons/"
const COMBAT: String = "res://data/combat/combat.tres"


func _initialize() -> void:
	var weapons: Array[WeaponConfig] = []
	for file: String in ResourceLoader.list_directory(WEAPON_DIR):
		var w: WeaponConfig = load(WEAPON_DIR + file) as WeaponConfig
		if w != null:
			weapons.append(w)
	var health: float = (load(COMBAT) as CombatConfig).max_health
	var tick_rate: int = ProjectSettings.get_setting("physics/common/physics_ticks_per_second")
	print("TTK against %d HP, %d Hz ticks, %d weapons\n" % [health, tick_rate, weapons.size()])
	print(TtkTable.format(TtkTable.rows(weapons, health, tick_rate)))
	quit()
