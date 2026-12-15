extends SceneTree
## Builds the placeholder first-person gun models (grey-box, made here, CC0; see
## docs/ASSETS.md and docs/ASSETS_NEEDED.md).
## Run: godot --headless --path . -s res://tools/gen_placeholder_guns.gd
## Each part list is merged into one mesh per material: a few draw calls per gun.
## Scene interface: root Node3D (-Z forward), "Sight" and "Muzzle" Marker3Ds and a
## "Magazine" Node3D, which the viewmodel animates.

var mats: Dictionary[StringName, StandardMaterial3D] = {}


func _mat(id: StringName, color: Color, rough: float, metal: float) -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.resource_name = String(id)
	mats[id] = m


func _box(size: Vector3, pos: Vector3, rot_x_deg: float = 0.0) -> Array:
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	return [b, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(rot_x_deg)), pos)]


func _tube(radius: float, length: float, pos: Vector3) -> Array:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = length
	c.radial_segments = 12
	c.rings = 1
	return [c, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos)]


func _merge(parts: Array, mat: StandardMaterial3D, node_name: String) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in parts:
		st.append_from(p[0] as Mesh, 0, p[1] as Transform3D)
	st.set_material(mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _gun(gun_name: String, groups: Dictionary, mag_parts: Array, mag_mat: StringName, sight: Vector3,
		muzzle: Vector3, path: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = gun_name
	for mat_id: StringName in groups:
		var mi: MeshInstance3D = _merge(groups[mat_id], mats[mat_id], String(mat_id).capitalize().replace(" ", ""))
		root.add_child(mi)
		mi.owner = root
	var mag: Node3D = Node3D.new()
	mag.name = "Magazine"
	root.add_child(mag)
	mag.owner = root
	var mag_mesh: MeshInstance3D = _merge(mag_parts, mats[mag_mat], "MagazineMesh")
	mag.add_child(mag_mesh)
	mag_mesh.owner = root
	for marker: Array in [["Sight", sight], ["Muzzle", muzzle]]:
		var m: Marker3D = Marker3D.new()
		m.name = marker[0]
		m.position = marker[1]
		root.add_child(m)
		m.owner = root
	var packed: PackedScene = PackedScene.new()
	packed.pack(root)
	print(path, ": ", error_string(ResourceSaver.save(packed, path)))
	root.free()


func _initialize() -> void:
	_mat(&"metal", Color(0.11, 0.115, 0.12), 0.45, 0.6)
	_mat(&"polymer", Color(0.06, 0.06, 0.065), 0.8, 0.0)
	_mat(&"tan", Color(0.52, 0.45, 0.34), 0.8, 0.0)
	_mat(&"wood", Color(0.4, 0.24, 0.12), 0.6, 0.0)
	# MK4: a carbine with iron sights; the sight line runs at y = 0.085.
	_gun("Mk4", {
		&"metal": [
			_box(Vector3(0.05, 0.05, 0.26), Vector3(0, 0.025, -0.02)),
			_box(Vector3(0.045, 0.045, 0.2), Vector3(0, -0.02, 0.0)),
			_tube(0.009, 0.17, Vector3(0, 0.025, -0.475)),
			_tube(0.012, 0.045, Vector3(0, 0.025, -0.57)),
			_box(Vector3(0.008, 0.05, 0.01), Vector3(0, 0.06, -0.36)),
			# Rear sight: a base and two ears; the sight line passes between the ears.
			_box(Vector3(0.03, 0.012, 0.02), Vector3(0, 0.069, 0.08)),
			_box(Vector3(0.008, 0.022, 0.02), Vector3(0.011, 0.084, 0.08)),
			_box(Vector3(0.008, 0.022, 0.02), Vector3(-0.011, 0.084, 0.08)),
			_box(Vector3(0.02, 0.012, 0.4), Vector3(0, 0.056, -0.12)),
			_box(Vector3(0.03, 0.03, 0.12), Vector3(0, 0.01, 0.17))],
		&"tan": [
			_box(Vector3(0.058, 0.058, 0.25), Vector3(0, 0.02, -0.27)),
			_box(Vector3(0.045, 0.09, 0.12), Vector3(0, -0.01, 0.28)),
			_box(Vector3(0.032, 0.09, 0.042), Vector3(0, -0.075, 0.06), 20.0)]},
		[_box(Vector3(0.026, 0.15, 0.07), Vector3(0, -0.1, -0.07), -10.0)], &"polymer",
		Vector3(0, 0.085, 0.08), Vector3(0, 0.025, -0.6), "res://assets/weapons/placeholder/mk4.tscn")
	# H-5: a compact SMG with a curved magazine and an eared rear sight; sight line y = 0.09.
	_gun("H5", {
		&"metal": [
			_box(Vector3(0.05, 0.06, 0.3), Vector3(0, 0.02, -0.08)),
			_tube(0.008, 0.1, Vector3(0, 0.03, -0.28)),
			_box(Vector3(0.01, 0.04, 0.012), Vector3(0, 0.07, -0.24)),
			_box(Vector3(0.026, 0.024, 0.02), Vector3(0, 0.062, 0.05)),
			_box(Vector3(0.007, 0.026, 0.02), Vector3(0.01, 0.087, 0.05)),
			_box(Vector3(0.007, 0.026, 0.02), Vector3(-0.01, 0.087, 0.05)),
			_box(Vector3(0.008, 0.008, 0.2), Vector3(0.016, 0.02, 0.17)),
			_box(Vector3(0.008, 0.008, 0.2), Vector3(-0.016, 0.02, 0.17)),
			_box(Vector3(0.05, 0.08, 0.015), Vector3(0, 0.0, 0.27))],
		&"polymer": [
			_box(Vector3(0.062, 0.05, 0.14), Vector3(0, 0.0, -0.2)),
			_box(Vector3(0.032, 0.09, 0.04), Vector3(0, -0.07, 0.04), 18.0)]},
		[_box(Vector3(0.022, 0.09, 0.05), Vector3(0, -0.06, -0.115), -8.0),
			_box(Vector3(0.022, 0.08, 0.05), Vector3(0, -0.135, -0.135), -24.0)], &"metal",
		Vector3(0, 0.09, 0.05), Vector3(0, 0.03, -0.34), "res://assets/weapons/placeholder/h5.tscn")
	# R700: a bolt-action rifle with a wooden stock and a scope; the scope's axis is y = 0.1.
	_gun("R700", {
		&"wood": [
			_box(Vector3(0.05, 0.05, 0.36), Vector3(0, 0.0, -0.22)),
			_box(Vector3(0.045, 0.08, 0.1), Vector3(0, -0.035, 0.07), 15.0),
			_box(Vector3(0.045, 0.12, 0.26), Vector3(0, -0.04, 0.27))],
		&"metal": [
			_tube(0.02, 0.22, Vector3(0, 0.035, -0.02)),
			_tube(0.01, 0.5, Vector3(0, 0.035, -0.5)),
			_tube(0.015, 0.32, Vector3(0, 0.1, -0.03)),
			_tube(0.024, 0.07, Vector3(0, 0.1, -0.22)),
			_tube(0.02, 0.06, Vector3(0, 0.1, 0.15)),
			_box(Vector3(0.02, 0.05, 0.02), Vector3(0, 0.065, -0.1)),
			_box(Vector3(0.02, 0.05, 0.02), Vector3(0, 0.065, 0.06)),
			_box(Vector3(0.06, 0.012, 0.012), Vector3(0.04, 0.03, 0.05))]},
		[_box(Vector3(0.024, 0.05, 0.08), Vector3(0, -0.04, -0.02))], &"metal",
		Vector3(0, 0.1, 0.18), Vector3(0, 0.035, -0.76), "res://assets/weapons/placeholder/r700.tscn")
	quit()
