class_name HumanoidProxy
extends Node3D
## Placeholder body for a soldier or range target, built from the same HitboxLayout
## as its hit zones, so what you see is exactly what you can hit (head in a lighter
## shade). One mesh, one draw call. It flashes and flinches away from each hit and
## topples away from the shooter when killed (HitReaction). Presentation only.
## Placeholder art (docs/ASSETS_NEEDED.md).

var config: EffectsConfig
var hitboxes: HumanoidHitboxes
var reaction: HitReaction
## True while showing a kill (fallen).
var fallen: bool:
	get:
		return reaction != null and reaction.fallen

var _mesh: MeshInstance3D
var _flash: StandardMaterial3D
var _flash_left: float = 0.0


func setup(boxes: HumanoidHitboxes, effects: EffectsConfig) -> void:
	hitboxes = boxes
	config = effects
	_mesh = MeshInstance3D.new()
	_mesh.name = "Body"
	_mesh.mesh = _build(boxes.layout, effects)
	add_child(_mesh)
	_flash = StandardMaterial3D.new()
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.albedo_color = effects.hit_flash_color
	reaction = HitReaction.new(effects)
	boxes.health.damaged.connect(_on_damaged)
	boxes.health.restored.connect(reaction.revive)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if _mesh == null:
		return
	_flash_left -= delta
	_mesh.material_override = _flash if _flash_left > 0.0 else null
	reaction.advance(delta)
	var height: float = hitboxes.boxes[0].position.y / hitboxes.layout.head_center_y
	var crouch: Transform3D = Transform3D(Basis.from_scale(Vector3(1.0, height, 1.0)), Vector3.ZERO)
	_mesh.transform = reaction.pose(Vector3.ZERO) * crouch


## The way `info`'s bullet was travelling, in this body's space.
func shot_direction(info: DamageInfo) -> Vector3:
	return global_basis.inverse() * (info.hit_position - info.source_position)


func _on_damaged(info: DamageInfo) -> void:
	_flash_left = config.hit_flash_time
	var direction: Vector3 = shot_direction(info)
	if info.killed:
		reaction.kill(direction)
	else:
		reaction.hit(direction, info.amount, info.zone == HitZone.HEAD)


static func _build(l: HitboxLayout, effects: EffectsConfig) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head: SphereMesh = SphereMesh.new()
	head.radius = l.head_radius
	head.height = l.head_radius * 2.0
	head.radial_segments = 12
	head.rings = 6
	_append(st, head, Vector3(0, l.head_center_y, 0), effects.head_color)
	var torso: BoxMesh = BoxMesh.new()
	torso.size = Vector3(l.torso_size.x, l.torso_top_y - l.torso_bottom_y, l.torso_size.y)
	_append(st, torso, Vector3(0, (l.torso_bottom_y + l.torso_top_y) * 0.5, 0), effects.body_color)
	for side: float in [-1.0, 1.0]:
		var arm: CapsuleMesh = CapsuleMesh.new()
		arm.radius = l.arm_radius
		arm.height = l.arm_top_y - l.arm_bottom_y
		arm.radial_segments = 8
		arm.rings = 2
		_append(st, arm, Vector3(side * l.arm_offset_x, (l.arm_bottom_y + l.arm_top_y) * 0.5, 0), effects.body_color)
		var leg: CapsuleMesh = CapsuleMesh.new()
		leg.radius = l.leg_radius
		leg.height = l.leg_top_y
		leg.radial_segments = 8
		leg.rings = 2
		_append(st, leg, Vector3(side * l.leg_offset_x, l.leg_top_y * 0.5, 0), effects.body_color)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	st.set_material(mat)
	return st.commit()


static func _append(st: SurfaceTool, mesh: PrimitiveMesh, pos: Vector3, color: Color) -> void:
	var arrays: Array = mesh.get_mesh_arrays()
	var colors: PackedColorArray = PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var colored: ArrayMesh = ArrayMesh.new()
	colored.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.append_from(colored, 0, Transform3D(Basis.IDENTITY, pos))
