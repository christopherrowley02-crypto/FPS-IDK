class_name SurfaceConfig
extends Resource
## How bullets treat one surface material (SPEC §4: thin wood and sheet metal can be
## shot through at reduced damage). Values live in res://data/combat/surfaces/.
## A collider names its surface with the metadata key Hitscan.SURFACE_META.

@export var id: StringName = &""
@export var penetrable: bool = false
## Thickest piece a bullet passes through, metres.
@export var max_thickness: float = 0.0
## Fraction of the damage a bullet keeps after passing through.
@export_range(0.0, 1.0) var damage_multiplier: float = 0.0
