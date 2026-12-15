class_name HumanoidHitboxes
extends Node3D
## Builds a soldier's hit zones from a HitboxLayout: head, torso, two arms, two legs.
## Its origin is at the feet. set_height_scale() squashes the zones for crouch and slide.
## The zones stop catching bullets while their Health is dead, and catch them again
## when it is restored.

@export var layout: HitboxLayout
@export var health: Health

var boxes: Array[Hitbox] = []
var _base_y: Array[float] = []
var _height_scale: float = 1.0


func _ready() -> void:
	assert(layout != null and health != null, "HumanoidHitboxes needs a layout and a Health")
	var l: HitboxLayout = layout
	var head: SphereShape3D = SphereShape3D.new()
	head.radius = l.head_radius
	_add(&"Head", HitZone.HEAD, head, Vector3(0, l.head_center_y, 0))
	var torso: BoxShape3D = BoxShape3D.new()
	torso.size = Vector3(l.torso_size.x, l.torso_top_y - l.torso_bottom_y, l.torso_size.y)
	_add(&"Torso", HitZone.TORSO, torso, Vector3(0, (l.torso_bottom_y + l.torso_top_y) * 0.5, 0))
	for side: float in [-1.0, 1.0]:
		var arm: CapsuleShape3D = CapsuleShape3D.new()
		arm.radius = l.arm_radius
		arm.height = l.arm_top_y - l.arm_bottom_y
		_add(&"ArmL" if side < 0.0 else &"ArmR", HitZone.LIMB, arm,
				Vector3(side * l.arm_offset_x, (l.arm_bottom_y + l.arm_top_y) * 0.5, 0))
		var leg: CapsuleShape3D = CapsuleShape3D.new()
		leg.radius = l.leg_radius
		leg.height = l.leg_top_y
		_add(&"LegL" if side < 0.0 else &"LegR", HitZone.LIMB, leg, Vector3(side * l.leg_offset_x, l.leg_top_y * 0.5, 0))
	health.died.connect(func(_info: DamageInfo) -> void: _set_active(false))
	health.restored.connect(func() -> void: _set_active(true))
	_set_active(health.alive)


func _add(node_name: StringName, zone: StringName, shape: Shape3D, pos: Vector3) -> void:
	var box: Hitbox = Hitbox.new()
	box.name = node_name
	box.zone = zone
	box.health = health
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	box.add_child(collider)
	box.position = pos
	add_child(box)
	boxes.append(box)
	_base_y.append(pos.y)


## Scales zone heights by `value` (collision height / standing height). The shapes
## keep their size; only their heights above the feet change.
func set_height_scale(value: float) -> void:
	if is_equal_approx(value, _height_scale):
		return
	_height_scale = value
	for i: int in boxes.size():
		boxes[i].position.y = _base_y[i] * value


## True while the zones catch bullets (their Health is alive).
func is_active() -> bool:
	return not boxes.is_empty() and boxes[0].collision_layer != 0


func _set_active(on: bool) -> void:
	for box: Hitbox in boxes:
		box.collision_layer = PhysicsLayers.HITBOXES if on else 0


## Physics RIDs of every zone, to keep a shooter's own bullets out of them.
func rids() -> Array[RID]:
	var list: Array[RID] = []
	for box: Hitbox in boxes:
		list.append(box.get_rid())
	return list
