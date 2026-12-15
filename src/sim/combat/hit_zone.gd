class_name HitZone
extends RefCounted
## Hit zone names (SPEC §4). Damage multipliers per zone live in each WeaponConfig.

const HEAD: StringName = &"head"
const TORSO: StringName = &"torso"
const LIMB: StringName = &"limb"
const ALL: Array[StringName] = [HEAD, TORSO, LIMB]
