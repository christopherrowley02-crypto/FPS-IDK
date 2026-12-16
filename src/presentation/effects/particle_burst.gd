class_name ParticleBurst
extends Resource
## One kind of pooled one-shot particle burst (impact dust, chips, sparks, body hits).
## Drawn with StandardMaterial3D so it looks the same on the Mobile and Compatibility
## renderers; one draw call per burst while it plays. Values in
## res://data/presentation/effects.tres.

## Emitters kept (the oldest is reused) and particles per burst.
@export var pool: int = 0
@export var amount: int = 0
## Seconds each particle lives, and how much that varies (0..1).
@export var lifetime: float = 0.0
@export_range(0.0, 1.0) var lifetime_randomness: float = 0.0
## Particle size at birth (metres) and its multiplier by the end of its life.
@export var size: float = 0.0
@export var end_scale: float = 0.0
## Launch speed range (m/s) and cone around the burst direction (degrees).
@export var speed: Vector2 = Vector2.ZERO
@export var spread_deg: float = 0.0
## Downward pull (m/s²) and air drag (m/s²).
@export var gravity: float = 0.0
@export var damping: float = 0.0
## Colour when the surface gives none (sparks, body hits). Alpha is the start opacity;
## particles fade to clear.
@export var color: Color = Color(0, 0, 0, 0)
## Glow (additive blending) instead of normal transparency: sparks.
@export var additive: bool = false


## A stopped one-shot emitter for this burst, firing along its local +Z.
func build(node_name: String) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = node_name
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(amount, 1)
	p.lifetime = maxf(lifetime, 0.01)
	p.lifetime_randomness = lifetime_randomness
	p.mesh = _quad()
	p.direction = Vector3(0, 0, 1)
	p.spread = spread_deg
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -gravity, 0)
	p.damping_min = damping
	p.damping_max = damping
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	var growth: Curve = Curve.new()
	growth.max_value = maxf(end_scale, 1.0)
	growth.add_point(Vector2(0.0, 1.0), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	growth.add_point(Vector2(1.0, end_scale), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	p.scale_amount_curve = growth
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _quad() -> QuadMesh:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	if additive:
		gradient.add_point(0.35, Color(1, 1, 1, 1))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 32
	texture.height = 32
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	return quad
