class_name HudConfig
extends Resource
## Combat HUD look: reticle, hit markers, damage indicator, health, ammo and scope.
## Sizes are fractions of the screen height unless noted. Values in
## res://data/presentation/hud.tres.

@export_group("Reticle")
@export var reticle_color: Color = Color.WHITE
@export var outline_color: Color = Color.BLACK
@export var dot_radius: float = 0.0
@export var line_length: float = 0.0
@export var line_width: float = 0.0
## Smallest gap between the lines and the centre, so the dot stays readable.
@export var min_gap: float = 0.0
## How fast the lines follow the spread, and fade with aim and sprint (1/s).
@export var reticle_rate: float = 0.0
## Aim at which the hip reticle has faded out completely.
@export_range(0.0, 1.0) var reticle_hide_aim: float = 1.0

@export_group("Hit markers")
@export var hit_time: float = 0.0
@export var hit_size: float = 0.0
@export var hit_gap: float = 0.0
@export var hit_width: float = 0.0
@export var hit_color: Color = Color.WHITE
@export var head_color: Color = Color.WHITE
@export var kill_color: Color = Color.WHITE
## Kill markers are this much larger.
@export var kill_scale: float = 1.0
## Each hit punches the marker in from this much larger, settling over hit_pop_time
## seconds; a kill also spins in from kill_spin_deg.
@export var hit_pop_scale: float = 0.0
@export var hit_pop_time: float = 0.0
@export var kill_spin_deg: float = 0.0

@export_group("Damage indicator")
@export var damage_time: float = 0.0
@export var damage_radius: float = 0.0
@export var damage_arc_deg: float = 0.0
@export var damage_width: float = 0.0
@export var damage_color: Color = Color.WHITE
## Edge vignette strength at the moment of a hit.
@export var damage_flash_alpha: float = 0.0

@export_group("Health and ammo")
@export var health_color: Color = Color.WHITE
@export var health_low_color: Color = Color.WHITE
@export_range(0.0, 1.0) var health_low_fraction: float = 0.0
@export var health_bar_size: Vector2 = Vector2.ZERO
@export var ammo_color: Color = Color.WHITE
@export var ammo_low_color: Color = Color.WHITE
## The magazine counts as low below this share of a full one.
@export_range(0.0, 1.0) var ammo_low_fraction: float = 0.0
## Font sizes (fraction of screen height).
@export var ammo_font: float = 0.0
@export var small_font: float = 0.0
## Distance from the safe-area edge.
@export var margin: float = 0.0
## Room kept free in the top-right corner for the menu button, left of the ammo.
@export var menu_corner: float = 0.0

@export_group("Scope")
## Scope circle radius and the colour outside it.
@export var scope_radius: float = 0.0
@export var scope_mask_color: Color = Color.BLACK
@export var scope_line_color: Color = Color.BLACK
@export var scope_line_width: float = 0.0
## Scoping in: the screen dims to scope_blink_alpha as the rifle meets the eye and
## clears by scope_blink_share of the way in; the lens opens from scope_open_scale of
## its size, fully open by scope_open_share of the way in.
@export var scope_blink_alpha: float = 0.0
@export_range(0.0, 1.0) var scope_blink_share: float = 0.0
@export var scope_open_scale: float = 0.0
@export_range(0.0, 1.0) var scope_open_share: float = 0.0
## Shadow inside the lens rim: its width (share of the lens radius) and darkness.
@export var scope_edge_width: float = 0.0
@export var scope_edge_alpha: float = 0.0
