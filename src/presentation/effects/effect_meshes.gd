class_name EffectMeshes
extends RefCounted
## Meshes for pooled effects, built in code from StandardMaterial3D so they draw the
## same on the Mobile and Compatibility renderers.


## A camera-facing additive quad with a hot centre: muzzle flashes.
static func flash_quad() -> QuadMesh:
	var mat: StandardMaterial3D = _unshaded(_radial(Color(1.0, 0.95, 0.75, 1.0), Color(1.0, 0.55, 0.1, 0.0)))
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	return _quad(mat)


## A 1 m quad facing +Z with a soft round edge, tinted by instance colour: bullet holes.
static func hole_quad() -> QuadMesh:
	var mat: StandardMaterial3D = _unshaded(_radial(Color(1, 1, 1, 1), Color(1, 1, 1, 0), 0.55))
	mat.vertex_color_use_as_albedo = true
	return _quad(mat)


## A 1 m cube along -Z, glowing in the instance colour: tracers (stretched per shot).
static func tracer_box() -> BoxMesh:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	box.material = mat
	return box


## A particle quad that faces the camera, tinted by the particle colour: dust puffs.
static func puff_quad(size: float) -> QuadMesh:
	var mat: StandardMaterial3D = _unshaded(_radial(Color(1, 1, 1, 1), Color(1, 1, 1, 0)))
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad: QuadMesh = _quad(mat)
	quad.size = Vector2(size, size)
	return quad


static func _radial(inner: Color, outer: Color, inner_share: float = 0.0) -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, inner)
	gradient.set_color(1, outer)
	if inner_share > 0.0:
		gradient.add_point(inner_share, inner)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	return texture


static func _unshaded(texture: Texture2D) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	return mat


static func _quad(mat: StandardMaterial3D) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	return quad
