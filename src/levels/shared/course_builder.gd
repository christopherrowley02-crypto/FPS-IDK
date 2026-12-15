class_name CourseBuilder
extends RefCounted
## Builds grey-box geometry from boxes: one mesh per material (a few draw calls for the
## whole course) and one static body holding a box shape per solid. Materials use a
## world-space 1 m grid so speeds and distances can be judged by eye; they are plain
## StandardMaterial3D, which the Mobile and Compatibility renderers both draw.
## Placeholder art (docs/ASSETS_NEEDED.md).

enum Mat { FLOOR, BLOCK, WALL, MARK, WOOD, METAL, CONCRETE }

const COLORS: Dictionary[Mat, Color] = {
	Mat.FLOOR: Color(0.62, 0.62, 0.6),
	Mat.BLOCK: Color(0.85, 0.52, 0.25),
	Mat.WALL: Color(0.42, 0.5, 0.6),
	Mat.MARK: Color(0.95, 0.8, 0.2),
	Mat.WOOD: Color(0.58, 0.4, 0.22),
	Mat.METAL: Color(0.6, 0.63, 0.66),
	Mat.CONCRETE: Color(0.5, 0.5, 0.48),
}
## Metres covered by one repeat of the grid texture (lines every metre inside it).
const GRID_TILE_METERS: float = 4.0

var root: Node3D
var collision: StaticBody3D
var _tools: Dictionary[Mat, SurfaceTool] = {}
var labels: int = 0


func _init(parent: Node3D) -> void:
	root = parent
	collision = StaticBody3D.new()
	collision.name = "Collision"
	collision.collision_layer = 1
	collision.collision_mask = 0
	root.add_child(collision)


## A box centred at `center`. `solid` boxes collide; `basis` rotates it (ramps).
func box(center: Vector3, size: Vector3, mat: Mat, solid: bool = true, basis: Basis = Basis.IDENTITY) -> void:
	var xf: Transform3D = Transform3D(basis, center)
	_add_box_mesh(xf, size, mat)
	if solid:
		var shape: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = size
		shape.shape = b
		shape.transform = xf
		collision.add_child(shape)


## A solid box of a bullet surface (SurfaceConfig id, see Hitscan.SURFACE_META) with
## its own static body. Boxes added with box() are the default surface (concrete).
func surface_box(center: Vector3, size: Vector3, surface: StringName, mat: Mat) -> StaticBody3D:
	var xf: Transform3D = Transform3D(Basis.IDENTITY, center)
	_add_box_mesh(xf, size, mat)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Surface_%s" % surface
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.set_meta(Hitscan.SURFACE_META, surface)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	root.add_child(body)
	return body


## A box standing on the floor: footprint centred at (x, z), `height` tall.
func block(x: float, z: float, footprint: Vector2, height: float, mat: Mat = Mat.BLOCK) -> void:
	box(Vector3(x, height * 0.5, z), Vector3(footprint.x, height, footprint.y), mat)


## A flat painted strip on the floor (no collision).
func strip(center_xz: Vector2, size_xz: Vector2) -> void:
	box(Vector3(center_xz.x, 0.005, center_xz.y), Vector3(size_xz.x, 0.01, size_xz.y), Mat.MARK, false)


func label(pos: Vector3, text: String, font_size: int = 48) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = font_size
	l.outline_size = 12
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0, 0, 0, 0.85)
	root.add_child(l)
	labels += 1
	return l


## Stairs climbing towards -Z: first riser at `front_z`, centred on `x`.
func stairs(x: float, front_z: float, step_height: float, steps: int, step_depth: float, width: float,
		landing_depth: float) -> float:
	var far_z: float = front_z - step_depth * steps - landing_depth
	for i: int in steps:
		var top: float = step_height * (i + 1)
		var z0: float = front_z - step_depth * i
		var depth: float = z0 - far_z
		box(Vector3(x, top * 0.5, z0 - depth * 0.5), Vector3(width, top, depth), Mat.BLOCK)
	return step_height * steps


## A ramp rising towards -Z from (x, 0, front_z) at `angle_deg` up to `height`,
## ending on a platform `landing_depth` deep.
func ramp(x: float, front_z: float, angle_deg: float, height: float, width: float, landing_depth: float) -> void:
	var a: float = deg_to_rad(angle_deg)
	var length: float = height / sin(a)
	var thickness: float = 0.4
	var basis: Basis = Basis(Vector3.RIGHT, a)
	var top_mid: Vector3 = Vector3(x, height * 0.5, front_z - length * cos(a) * 0.5)
	box(top_mid - basis.y * thickness * 0.5, Vector3(width, thickness, length), Mat.BLOCK, true, basis)
	var top_z: float = front_z - length * cos(a)
	box(Vector3(x, height * 0.5, top_z - landing_depth * 0.5), Vector3(width, height, landing_depth), Mat.BLOCK)


## Commits the meshes. Call once after adding everything.
func finish() -> void:
	var grid: Texture2D = grid_texture()
	for mat: Mat in _tools:
		var mesh: ArrayMesh = _tools[mat].commit()
		mesh.surface_set_material(0, material(mat, grid))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Mesh_%s" % Mat.keys()[mat]
		mi.mesh = mesh
		if mat == Mat.MARK:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


static func material(mat: Mat, grid: Texture2D) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = COLORS[mat]
	m.roughness = 0.9
	if mat != Mat.MARK:
		m.albedo_texture = grid
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / GRID_TILE_METERS
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## A 4 m tile: thin lines every metre, a heavier line on the tile edge.
static func grid_texture() -> ImageTexture:
	var px: int = 256
	var per_meter: int = int(px / GRID_TILE_METERS)
	var img: Image = Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.9, 0.9))
	for m: int in int(GRID_TILE_METERS):
		var at: int = m * per_meter
		var width: int = 3 if m == 0 else 1
		var shade: Color = Color(0.45, 0.45, 0.45) if m == 0 else Color(0.65, 0.65, 0.65)
		img.fill_rect(Rect2i(at, 0, width, px), shade)
		img.fill_rect(Rect2i(0, at, px, width), shade)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _add_box_mesh(xf: Transform3D, size: Vector3, mat: Mat) -> void:
	if not _tools.has(mat):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = st
	var st2: SurfaceTool = _tools[mat]
	var h: Vector3 = size * 0.5
	for axis: int in 3:
		for sgn: float in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[axis] = sgn
			var u: Vector3 = Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v: Vector3 = n.cross(u)
			var c: Vector3 = n * h[axis]
			var hu: float = h[(axis + 1) % 3]
			var hv: float = absf(v.dot(h))
			var corners: Array[Vector3] = [c - u * hu - v * hv, c + u * hu - v * hv, c + u * hu + v * hv,
					c - u * hu + v * hv]
			_quad(st2, xf, corners, n)


## Two triangles, wound clockwise seen from the front (Godot's front face).
func _quad(st: SurfaceTool, xf: Transform3D, corners: Array[Vector3], n: Vector3) -> void:
	var p: Array[Vector3] = []
	for corner: Vector3 in corners:
		p.append(xf * corner)
	var world_n: Vector3 = (xf.basis * n).normalized()
	var tris: Array[Array] = [[p[0], p[1], p[2]], [p[0], p[2], p[3]]]
	for tri: Array in tris:
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		if (b - a).cross(c - a).dot(world_n) > 0.0:
			var swap: Vector3 = b
			b = c
			c = swap
		for vtx: Vector3 in [a, b, c]:
			st.set_normal(world_n)
			st.add_vertex(vtx)
